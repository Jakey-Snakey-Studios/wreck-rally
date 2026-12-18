extends Node2D
# A race: track, six cars, AI, collisions, laps, camera. demo = attract mode behind the title.

signal finished(res)

const AI_POOL = ["Gnat", "Brick", "Soccer Mom", "Mule", "Switchblade", "Cabbie", "Hearse", "Dune Bug", "Scoop", "Warhorse", "Phantom", "Comet", "Stretch"]
const NAMES = ["Rex", "Dutch", "Moxie", "Lugnut", "Sal", "Vera", "Knox", "Tank", "Rosa", "Diesel", "Pike", "Jinx"]

var G
var demo = false
var track
var fx
var skids_node
var cars = []
var me = null
var cam: Camera2D
var cam_shake = 0.0
var state = "count"   # count, race, done
var t = 0.0
var count_t = 3.6
var laps = 3
var fin_order = []
var hud = null
var engine: AudioStreamPlayer
var skid_player: AudioStreamPlayer
var done_t = 0.0

func setup(main, tdef, pcar, is_demo):
	G = main; demo = is_demo
	laps = int(tdef.laps)
	track = preload("res://src/Track.gd").new()
	add_child(track)
	track.build(G, tdef)
	skids_node = preload("res://src/Skids.gd").new()
	add_child(skids_node)
	var car_layer = Node2D.new()
	add_child(car_layer)
	fx = preload("res://src/Fx.gd").new()
	add_child(fx)
	fx.setup(G, self)
	fx.skid_layer = skids_node
	skids_node.fx = fx
	# Grid: two columns behind the line; the player starts fifth of six.
	var pool = AI_POOL.duplicate()
	pool.shuffle()
	var names = NAMES.duplicate()
	names.shuffle()
	var n = 6
	for k in n:
		var is_p = (not demo) and k == 4
		var d = pcar if is_p else G.cars_by_name[pool[k]]
		var c = preload("res://src/Car.gd").new()
		car_layer.add_child(c)
		c.setup(G, self, d, is_p)
		var i = (track.N - 4 - int(k / 2) * 5) % track.N
		c.position = track.P[i] + track.Nrm[i] * (track.hw * (0.38 if k % 2 == 0 else -0.38))
		c.a = track.tangent(i).angle()
		c.rotation = c.a
		c.seg = i
		c.ai_lane = rand_range(-0.5, 0.5)
		c.ai_aim = rand_range(0.55, 0.85)
		if not is_p:
			c.cname = names[k]
			# web game aiScale(): opponents a little quicker than their base car on the first tier
			c.spd = max(c.spd, pcar.spd * rand_range(0.9, 0.98)) if pcar else c.spd * rand_range(0.95, 1.05)
			c.acc = max(c.acc, (pcar.acc if pcar else c.acc) * 0.9)
		else:
			me = c
		cars.append(c)
	cam = Camera2D.new()
	cam.current = true
	cam.zoom = Vector2(1.0, 1.0)
	add_child(cam)
	cam.position = (me if me else cars[0]).position
	if demo:
		state = "race"
		for c in cars: c.started = false
	else:
		engine = AudioStreamPlayer.new()
		var es = G.stream("engine"); es.loop = true
		engine.stream = es; engine.bus = "SFX"; engine.volume_db = -14.0
		add_child(engine)
		engine.play()
		skid_player = AudioStreamPlayer.new()
		var ss = G.stream("skid"); ss.loop = true
		skid_player.stream = ss; skid_player.bus = "SFX"; skid_player.volume_db = -80.0
		add_child(skid_player)
		skid_player.play()

func shake(v): cam_shake = max(cam_shake, v)

func near_cam(p, d = 700.0): return p.distance_squared_to(cam.position) < d * d

func popup(text, col):
	if hud and not demo: hud.message(text, col)

func on_lap(c):
	var now = t
	if c.lap > 0:
		var lt = now - c.lap_t0
		if c.best_lap == 0.0 or lt < c.best_lap: c.best_lap = lt
	c.lap_t0 = now
	if c.lap >= laps and c.fin < 0:
		c.fin = now
		fin_order.append(c)
		if c.player: _player_done()
		return
	if c.player and not demo:
		if c.lap == laps - 1:
			popup("Final Lap", Color("#ffc21a"))
			G.sfx("sting", -4.0)
		else:
			popup("Lap %d" % (c.lap + 1), Color(1, 1, 1))
			G.sfx("tick", -4.0)

func _player_done():
	state = "done"
	done_t = 3.0
	var pos = position_of(me)
	popup("Finished %s" % ordinal(pos), Color("#ffc21a") if pos == 1 else Color(1, 1, 1))
	G.sfx("rank" if pos <= 3 else "horn", -2.0)

func ordinal(n):
	var suf = ["th", "st", "nd", "rd"]
	return str(n) + (suf[n] if n < 4 else "th")

func standings():
	var arr = cars.duplicate()
	arr.sort_custom(self, "_by_prog")
	return arr

func _by_prog(x, y): return x.progress() > y.progress()

func position_of(c): return standings().find(c) + 1

func _process(delta):
	var dt = min(delta, 0.05)
	if get_tree().paused: return
	t += dt
	if state == "count":
		var before = ceil(count_t)
		count_t -= dt
		if ceil(count_t) != before and count_t > 0 and count_t < 3.01:
			G.sfx("tick", -2.0)
			if hud: hud.big(str(int(ceil(count_t))), Color(1, 1, 1))
		if count_t <= 0:
			state = "race"
			t = 0.0
			for c in cars: c.lap_t0 = 0.0
			G.sfx("go", 0.0)
			if hud: hud.big("Go", Color("#ffc21a"))
	for c in cars:
		if c.player: _player_input(c)
		else: _ai(c, dt)
		if state == "count":
			c.thr = 0
			c.steer = 0
		if c.want_fire and state != "count": c.try_fire()
		c.step(dt)
		if c.skid and near_cam(c.position, 800):
			var ca = cos(c.a); var sa = sin(c.a)
			var rx = c.position - Vector2(ca, sa) * c.l * 0.3
			var wv = Vector2(-sa, ca) * c.w * 0.42
			if c.has_meta("sk"):
				var o = c.get_meta("sk")
				fx.skid_mark(o[0], rx - wv); fx.skid_mark(o[1], rx + wv)
			c.set_meta("sk", [rx - wv, rx + wv])
		elif c.has_meta("sk"): c.remove_meta("sk")
		if not c.alive:
			c.dead_t -= dt
			if c.dead_t <= 0: c.respawn()
	_collide()
	fx.step(dt)
	_camera(dt)
	_audio()
	if state == "done":
		done_t -= dt
		if done_t <= 0 and hud: emit_signal("finished", results())
	if demo:
		for c in cars:
			if c.lap >= 2:
				c.lap = 0

func _audio():
	if demo or me == null: return
	var sp = me.vel.length()
	engine.pitch_scale = clamp(0.55 + sp / me.spd * 1.0, 0.5, 2.2)
	engine.volume_db = -16.0 + min(6.0, sp / 80.0) if me.alive else -40.0
	skid_player.volume_db = -14.0 if me.skid and sp > 90 else -80.0

func _player_input(c):
	if G.autopilot:
		_ai(c, 0.016)
		c.want_drift = false; c.want_turbo = c.turbo > 0 and randf() < 0.02
		return
	if state == "done":
		c.thr = 0.3; c.steer = 0; c.want_fire = false; c.want_turbo = false; c.want_drift = false
		_ai(c, 0.016)
		return
	c.steer = Input.get_action_strength("right") - Input.get_action_strength("left")
	c.thr = 0.0
	if Input.is_action_pressed("gas") or Input.is_action_pressed("up"): c.thr = 1.0
	if Input.is_action_pressed("brake") or Input.is_action_pressed("down"): c.thr = -1.0
	c.want_turbo = Input.is_action_pressed("turbo")
	c.want_drift = Input.is_action_pressed("drift")
	c.want_fire = Input.is_action_pressed("fire")
	if not c.want_fire and G.settings.autofire: c.want_fire = _target_ahead(c, 380.0, 0.22) != null

func _target_ahead(c, rng, cone):
	var dir = Vector2(cos(c.a), sin(c.a))
	for o in cars:
		if o == c or not o.alive or o.ghost > 0: continue
		var d = o.position - c.position
		var dl = d.length()
		if dl < rng and dl > 10 and dir.dot(d / dl) > cos(cone): return o
	return null

func _ai(c, dt):
	var T = track
	# rubber band (web game ai()): catch up when behind the player, ease off a touch when ahead
	if me and me.alive and state == "race" and not demo:
		var gap = me.progress() - c.progress()
		var f = clamp(gap / (T.N * 0.2), -1, 1)
		var tg = 1.0 + 0.17 * f if f > 0 else 1.0 + 0.04 * f
		c.rb += (tg - c.rb) * min(1.0, dt * 0.8)
	var sp = c.vel.length()
	var look = 5 + int(sp / 55.0)
	var i = (c.seg + look) % T.N
	var target = T.P[i] + T.Nrm[i] * (c.ai_lane * T.hw)
	var to = target - c.position
	var diff = wrapf(to.angle() - c.a, -PI, PI)
	c.steer = clamp(diff * 2.4, -1, 1)
	# corner ahead: compare the track direction now and further along
	var j = (c.seg + look + 10) % T.N
	var bend = abs(wrapf(T.tangent(j).angle() - T.tangent(c.seg).angle(), -PI, PI))
	c.thr = 1.0
	if bend > 0.9 and sp > c.spd * 0.72: c.thr = -0.4
	elif abs(diff) > 0.8 and sp > 220: c.thr = 0.2
	c.want_turbo = state == "race" and c.turbo > 0 and bend < 0.25 and randf() < 0.01
	c.ai_think -= dt
	if c.ai_think <= 0:
		c.ai_think = rand_range(0.4, 1.2)
		c.ai_lane = clamp(c.ai_lane + rand_range(-0.25, 0.25), -0.6, 0.6)
	var tgt = _target_ahead(c, 430.0, 0.18)
	c.want_fire = tgt != null and randf() < c.ai_aim

func _collide():
	for x in cars.size():
		var A = cars[x]
		for y in range(x + 1, cars.size()):
			var B = cars[y]
			if A.ghost > 0 or B.ghost > 0: continue
			var d = B.position - A.position
			var rr = A.r + B.r
			var dl2 = d.length_squared()
			if dl2 >= rr * rr or dl2 < 0.01: continue
			var dl = sqrt(dl2)
			var n = d / dl
			var ma = A.max_hp; var mb = B.max_hp
			var push = (rr - dl)
			A.position -= n * push * mb / (ma + mb)
			B.position += n * push * ma / (ma + mb)
			var rel = (A.vel - B.vel).dot(n)
			if rel <= 0: continue
			var j = rel * 1.35 / (1.0 / ma + 1.0 / mb)
			A.vel -= n * j / ma
			B.vel += n * j / mb
			A.av += rand_range(-1.5, 1.5) * rel / 200.0
			B.av += rand_range(-1.5, 1.5) * rel / 200.0
			if rel > 70:
				# rammer (the faster one along the hit) deals more
				var a_fast = A.vel.length() > B.vel.length()
				B.damage(rel * (0.07 if a_fast else 0.035) * (ma / 150.0), A)
				A.damage(rel * (0.035 if a_fast else 0.07) * (mb / 150.0), B)
				fx.sparks(A.position + n * A.r, 5)
				if near_cam(A.position, 600):
					var loud = A.player or B.player
					G.sfx("crash%d" % (1 + randi() % (4 if rel > 220 else 2)), -2.0 if loud else -12.0, rand_range(0.92, 1.08), 0.1)
				if A.player or B.player: shake(min(8.0, rel / 40.0))

func _camera(dt):
	var f = me if me else _leader()
	var look = f.vel * 0.32
	var goal = f.position + look
	cam.position = cam.position.linear_interpolate(goal, min(1.0, dt * 6.0))
	var z = 1.0 + 0.16 * clamp(f.vel.length() / 500.0, 0, 1)
	cam.zoom = cam.zoom.linear_interpolate(Vector2(z, z), min(1.0, dt * 2.0))
	if cam_shake > 0.05:
		cam.offset = Vector2(rand_range(-1, 1), rand_range(-1, 1)) * cam_shake
		cam_shake *= exp(-8.0 * dt)
	else:
		cam.offset = Vector2()

var demo_follow = 0
var demo_t = 8.0
func _leader():
	demo_t -= 0.016
	if demo_t <= 0:
		demo_t = 8.0
		demo_follow = (demo_follow + 1) % cars.size()
	return cars[demo_follow]

func results():
	var arr = []
	var st = standings()
	for k in st.size():
		var c = st[k]
		arr.append({"name": c.cname, "car": c.data.name, "player": c.player, "time": c.fin if c.fin >= 0 else -1.0,
			"best": c.best_lap, "kills": c.kills, "wrecks": c.wrecks})
	return {"track": track.def.name, "list": arr, "pos": position_of(me)}
