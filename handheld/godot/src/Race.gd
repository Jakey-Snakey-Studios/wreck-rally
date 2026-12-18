extends Node2D
# A race, ported from the web game's startRace() and update(): the R object. Function names follow the web code.
# o (the offer) = {tier, world, track, rivals, bounty, bountyCash, quick, demo}

signal finished
const TAU2 = PI * 2
var G; var o = {}; var demo = false
var T                      # Track
var cars = []; var me = null
var props = []; var bul = []; var rkt = []; var mines = []; var pk = []; var oil = []; var rings = []; var pops = []
var fires = []; var blw = []; var resp = []; var hl = []
var flash = 0.0; var stop = 0.0; var slow = 0.0; var t = 0.0; var count = 3.4; var over = 0.0; var endKind = ""; var done = false
var kc = 0.0; var kx = 0; var cash = 0.0; var kills = 0; var bountyHit = 0; var fin = []; var dead = []; var wrongT = 0.0
var gunT = -9.0; var fired = 0; var gr = []; var laps = 3; var stunts = 0; var td = null; var train = null; var secK = 1.0
var chR = -9.0; var chRN = 0; var chT = -99.0; var chN = 0; var rev = null; var revT = -9.0; var hitS = -9.0; var pT = 0.0; var lp = 0
var flashL = null; var stopT = -9.0; var slowT = -9.0; var dist = 0.0; var mi = 0.0
var cam_x = 0.0; var cam_y = 0.0; var cam_z = 0.9; var cam_shk = 0.0; var cam_lx = null; var cam_ly = null
var fxl; var world; var lights; var carl
var input = {}; var ai_drive = false; var scrap = 0   # filled by RaceScreen each frame: st, gas, brk, tb, fire, mine, rk, sp, aoe, hb
var msg = ""; var msg_t = 0.0; var msg_p = 0; var msg_cls = ""
var eng: AudioStreamPlayer; var skp: AudioStreamPlayer
# Scrap City (web R.heat, R.heatT, R.pedK, R.zone, R.gain, R.bank, R.sm, R.farm, R.jumpR)
var city = false; var cr = null; var peds = null; var nav = null; var cdraw = null
var heat = 0; var heatT = 0.0; var cvk = 0; var pedK = 0; var zone = null; var gain = {}; var gainK = []; var bank = 0.0; var sm = 0.0; var farm = {}; var jumpR = null; var capSaid = false
var pact = []; var pgr = {}; var pactT = 0.0; var gh = {}

func rnd(a = 1.0, b = null):
	if b == null: return randf() * a
	return a + randf() * (b - a)
func pick(arr): return arr[randi() % arr.size()]
func angN(v):
	v = fmod(v, TAU2)
	if v > PI: return v - TAU2
	if v < -PI: return v + TAU2
	return v
func fmt(n):
	n = int(round(n)); var s = str(abs(n)); var out = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out; s = s.substr(0, s.length() - 3)
	return "$" + ("-" if n < 0 else "") + s + out

# ------------------------------------------------------------------ startRace()
func setup(main, offer):
	G = main; o = offer; demo = o.get("demo", false); city = o.get("city", false)
	if city:
		T = preload("res://src/City.gd").new(); add_child(T); T.build(G, self)
	else:
		T = preload("res://src/Track.gd").new(); add_child(T); T.build(G, o.track)
	world = preload("res://src/World.gd").new(); world.R = self; add_child(world)        # ground decals, props, pickups, mines
	if city:
		nav = preload("res://src/CityNav.gd").new(); add_child(nav); nav.setup(self, T.C)        # route arrows (routeDraw)
		cr = preload("res://src/CityRun.gd").new(); add_child(cr); cr.setup(self)        # traffic lights (lightsDraw)
	carl = Node2D.new(); add_child(carl)
	fxl = preload("res://src/Fx.gd").new(); fxl.R = self; add_child(fxl)                 # bullets, particles, explosions, rings, pops
	if city:
		peds = preload("res://src/Peds.gd").new(); add_child(peds); peds.setup(self, T.C)
	lights = preload("res://src/Lights.gd").new(); lights.R = self; add_child(lights)
	if city:   # drawCity() comes after the light pass in the web render(); the HUD sits above it in its own layer
		cdraw = preload("res://src/CityDraw.gd").new(); add_child(cdraw); cdraw.setup(self, T.C)
	laps = 99 if demo else (int(1e9) if city else max(1, int(T.def.get("laps", 3)) - 1))    # raceLaps()
	count = 0.0 if demo else 3.4
	for di in o.rivals: cars.append(mkAI(di, o.tier))
	if city: cr.start_cars()
	me = mkPlayer(); cars.append(me)
	if not demo:
		var t0 = G.carSp(G.save_car())
		me.spT = t0; me.spN = 1e9; me.spCD = 0; me.spMax = G.R.SPCD[t0]
	if city:
		for c in cars: cr.place(c)
	else: _place_grid()
	if not demo and not city: _market()
	for c in cars:
		carl.add_child(c); c.sync()
	if city: _city_props()
	else: _track_props()
	var f = me
	cam_x = f.x; cam_y = f.y; cam_z = 0.9
	if not demo:
		say(T.def.name, 1.6)
		eng = AudioStreamPlayer.new(); var es = G.stream("engine"); es.loop = true; eng.stream = es; eng.bus = "SFX"; eng.volume_db = -14.0; add_child(eng); eng.play()
		skp = AudioStreamPlayer.new(); var ss = G.stream("skid"); ss.loop = true; skp.stream = ss; skp.bus = "SFX"; skp.volume_db = -80.0; add_child(skp); skp.play()

func _place_grid():
	for k in cars.size():
		var c = cars[k]
		var i = T.N - 3 - k * 2
		i = (i % T.N + T.N) % T.N
		var lat = (1 if k % 2 else -1) * T.hw * 0.4
		var p = T.lat_pt(i, lat)
		c.x = p.x; c.y = p.y; c.a = T.ang(i); c.seg = i; c.locate(false)

func _market():   # the pre-race market (web startRace)
	if true:
		var mk = o.get("mk", {})
		if mk.get("fuel", 0):
			me.spd *= 1.12; me.acc *= 1.12
		if mk.get("mines", 0): me.mines += 4
		if mk.get("ram", 0): me.spk += 3
		if mk.get("sab", 0):
			for c in cars:
				if c.drv == o.fav and not c.player:
					c.hp = c.maxHp * 0.5; c.dent = [0.5, 0.3, 0.4, 0.3]; break

# the arena half of startRace() for the city: props, oil and pickups at roadPt()
func _city_props():
	var kinds = ["tire", "cone", "crate", "barrel", "barrel", "tire", "crate", "barrel"]
	for k in 11:
		var ty = pick(kinds); var n = 4 if ty == "cone" else 3 + randi() % 3; var c = cr.roadPt()
		for j in n: props.append(mkProp(ty, c.x + rnd(-24, 24), c.y + rnd(-24, 24)))
	for k in 4:
		var c = cr.roadPt(); var rr = rnd(26, 38); oil.append({"x": c.x, "y": c.y, "r": rr}); world.add_oil(c.x, c.y, rr)
	var pt = ["cash", "box", "cash", "box", "fix", "fix", "ammo", "ammo", "nitro", "box"]
	for k in pt.size():
		var c = cr.roadPt()
		pk.append({"x": c.x, "y": c.y, "ty": pt[k], "rt": 0.0, "v": 100 * (o.tier + 1) * pick([1, 1, 2, 3])})

func _track_props():
	for f in T.fences: props.append(mkProp("fence", f[0].x, f[0].y, f[1]))
	var kinds = ["barrel", "barrel", "barrel", "crate", "tire"] if T.def.get("barrels", 0) else ["tire", "cone", "crate", "barrel", "barrel", "tire", "crate", "barrel"]
	for k in 15:
		var ty = pick(kinds); var n = 4 if ty == "cone" else 3 + randi() % 3
		var i = 8 + int(randf() * (T.N - 36)); var lat = pick([-1, 1]) * rnd(T.hw * 0.6, T.lim - 22)
		var c = _at(i, lat)
		for j in n: props.append(mkProp(ty, c.x + rnd(-24, 24), c.y + rnd(-24, 24)))
	for k in 5:
		var c = _at(8 + int(randf() * (T.N - 36)), rnd(-0.6, 0.6) * T.hw)
		var rr = rnd(26, 38); oil.append({"x": c.x, "y": c.y, "r": rr}); world.add_oil(c.x, c.y, rr)
	var pt = ["cash", "box", "cash", "box", "fix", "fix", "ammo", "ammo", "nitro", "box"]
	for k in pt.size():
		var c = _at(int(floor((k + 0.5) / pt.size() * T.N)) % T.N, rnd(-0.6, 0.6) * T.hw)
		pk.append({"x": c.x, "y": c.y, "ty": pt[k], "rt": 0.0, "v": 100 * (o.tier + 1) * pick([1, 1, 2, 3])})
	if not demo:   # scrapSpawn(): blueprint parts
		for k in 4:
			var c = _at(int(floor(((k + 0.5) / 4.0 + rnd(-0.08, 0.08)) * T.N + T.N)) % T.N, rnd(-0.7, 0.7) * T.hw)
			pk.append({"x": c.x, "y": c.y, "ty": "part", "rt": 0.0, "once": 1, "v": 0})

func add_car(c):
	cars.append(c); carl.add_child(c); c.sync()
func drop_car(c):
	dead.erase(c); fin.erase(c)
	if c.get_parent(): c.queue_free()
	if c == td_car(): td = null
func td_car(): return td.c if td != null else null

# web dimin(): diminishing returns per visit
func dimin(k):
	if not city: return 1.0
	farm[k] = farm.get(k, 0) + 1
	return max(0.2, 1.0 / (1 + 0.12 * (farm[k] - 1)))
func cityCap(): return 8000 * (1 + G.S.get("wd", {}).get("cur", 0)) if typeof(G.S.get("wd")) == TYPE_DICTIONARY else 8000
# web cg(): the per-visit earnings table (banked money is paid straight into the save and counted in bank)
func cg(k, v, b = false):
	if not city or not v: return
	if not capSaid and cash + kc > cityCap():
		capSaid = true; say("City Payout Cap Hit: Extra Cash Pays 25%", 2.2, "", 1)
	if not gain.has(k): gainK.append(k)
	gain[k] = gain.get(k, 0) + v
	if b: bank += v
func grng(): return 1.5 if city else 1.2

func _at(i, lat): return T.lat_pt(i, lat)

func mkCar(d):
	var c = preload("res://src/Car.gd").new()
	c.setup(self, d)
	return c

func mkBrain(): return {"lane": 0.0, "lc": 0.0, "lt": 0.0, "st": 0.0, "rev": 0.0, "tb": 0.0, "rt": 0.0, "tg": null, "care": rnd(0.8, 1.1), "peace": 3 + rnd(2), "block": 0, "ram": 0, "snipe": 0, "hate": 0, "kite": 0}

# mkAI0 + aiScale + aiWorld + mkAI
func mkAI(di, ti):
	var A = G.R.AIT[ti]; var d = G.R.DRV[di]; var spi = int(pick(A.car)); var sp = G.R.CARS[spi]
	var c = {"cname": d[0], "col": d[2], "drv": di, "slug": G.slug(sp.name), "l": sp.l, "w": sp.w, "spd": rnd(A.spd[0], A.spd[1]), "acc": A.acc,
		"grip": sp.grip * 1.1, "turn": 3.0, "maxHp": sp.hp * A.hp * 1.6, "ammo": float(A.ammo), "gd": A.gun, "mines": int(A.get("mines", 0)),
		"rk": int(A.get("rk", 0)), "tmax": 2.0, "turbo": 2.0, "ai": mkBrain()}
	if not demo and ti >= 1:
		var ps = G.pStats(G.save_car())
		if ti == 1:
			c.spd = max(c.spd, ps.spd * rnd(0.9, 0.96)); c.acc = max(c.acc, ps.acc * 0.9)
		elif ti == 2:
			c.spd = max(c.spd, ps.spd * rnd(0.94, 1.01)); c.acc = max(c.acc, ps.acc * 0.95)
		else:
			c.spd = max(c.spd, ps.spd * rnd(0.97, 1.05)); c.acc = max(c.acc, ps.acc * rnd(0.98, 1.04)); c.grip *= 1.05
			c.up = {"e": 3, "t": 3, "a": 3, "x": 2, "s": 2, "g": 3, "gk": "mini"}
	var wf = G.R.WS[o.get("world", 0)]
	if wf > 1:
		c.spd *= wf; c.acc *= wf; c.maxHp *= 1 + (wf - 1) * 3; c.gd *= 1 + (wf - 1) * 3
	var s = G.R.DX[di].st
	c.sty = s
	if s == "tank":
		c.maxHp *= 1.4; c.spd *= 0.95
	elif s == "speed":
		c.spd *= 1.05; c.maxHp *= 0.85
	elif s == "gun":
		c.ammo = float(int(c.ammo * 1.6)); c.gd *= 1.25
		if ti > 0:
			c.spT = "shot"; c.spN = 4
	elif s == "mine":
		c.mines += 3
		if ti > 0:
			c.spT = "oil"; c.spN = 3
	elif s == "ram":
		c.spk = 2; c.ai.ram = 1
	elif s == "block":
		c.ai.block = 1; c.maxHp *= 1.15
	elif s == "snipe":
		c.ai.snipe = 1; c.gd *= 1.35; c.ammo = float(int(c.ammo * 2))
	else:
		c.spT = "flame"; c.spN = 4
	c.hp = c.maxHp
	return mkCar(c)

func mkPlayer():
	var ci = G.save_car(); var sp = G.R.CARS[ci]; var s = G.pStats(ci)
	var c = {"player": true, "trait": "" if demo else sp.tr, "cname": G.player_name(), "col": sp.col, "slug": G.slug(sp.name), "l": sp.l, "w": sp.w,
		"spd": s.spd, "acc": s.acc, "grip": s.grip, "turn": s.turn, "maxHp": s.hp * 1.5, "hp": s.hp * 1.5, "ammo": INF, "gd": 2.4,
		"mines": 0, "rk": 2, "tmax": 1.5, "turbo": 1.5, "spk": 0, "ai": mkBrain()}
	return mkCar(c)

func mkProp(ty, px, py, ang = null):
	var d = {"hyd": [6, 0.8], "bin": [9, 0.12], "bench": [13, 0.35], "fence": [12, 0.1], "cone": [8, 0.04], "tire": [10, 0.12], "crate": [14, 0.25], "barrel": [11, 0.5], "pump": [12, 9]}[ty]
	return {"ty": ty, "x": px, "y": py, "vx": 0.0, "vy": 0.0, "r": d[0], "m": d[1], "a": rnd(TAU2) if ang == null else ang, "av": 0.0, "fuse": -1.0,
		"hp": 1 if ty == "barrel" else 2, "dead": false, "src": null, "ox": null, "oy": null}

# ------------------------------------------------------------------ frame: two half steps, hit stop and slow motion (web frame())
func frame(dt):
	if done: return
	if stop > 0: stop -= dt
	else:
		var ts = 1.0
		if slow > 0:
			slow -= dt; ts *= 0.35
		var h = dt * ts / 2
		tick(h)
		if not done: tick(h)
	flash -= dt
	if msg_t > 0:
		msg_t -= dt
		if msg_t <= 0:
			msg = ""; msg_p = 0
	for c in cars:
		if c.parked and c.synced and c.resting(): continue   # an untouched parked car looks the same as last frame
		c.sync(); c.synced = true
	if city:
		T.tiles_step(); T.update()
		cr.refresh(); peds.refresh(); nav.refresh()
		cdraw.refresh()
	world.refresh()
	fxl.refresh()
	lights.refresh()

func tick(dt):
	t += dt
	if count > 0:
		var b = ceil(count); count -= dt; var a2 = ceil(count)
		if a2 != b:
			if a2 > 0:
				say(str(a2), 0.9, "", 4); sfx("tick", 0.75, 1, 0.2)
			else:
				say("GO!", 0.9, "good", 4); sfx("go", 0.85, 1, 0.3)
	var go = count <= 0
	if city: _car_grid()
	for c in cars:
		if c.parked and c.resting(): continue
		if c.alive:
			if not go:
				c.thr = 0; c.steer = 0; c.tb = 0
			elif c.stall > 0:
				c.stall -= dt; c.thr = 0; c.tb = 0; c.steer *= 0.9
				if randf() < dt * 14: part(0, c.x + rnd(-12, 12), c.y + rnd(-12, 12), rnd(-60, 60), rnd(-60, 60), 0.25, 2, "#7fd0ff")
			elif c.player and not demo and not ai_drive: human(c, dt)
			else:
				ai(c, dt)
		c.step(dt)
		if c.parked and c.alive and abs(c.vx) < 0.5 and abs(c.vy) < 0.5 and abs(c.av) < 0.02:   # settled (as props settle)
			c.vx = 0.0; c.vy = 0.0; c.av = 0.0
	if city: _collide_grid()
	else:
		for i in cars.size():
			for j in range(i + 1, cars.size()): collide(cars[i], cars[j])
	if resp.size():
		var keep = []
		for q in resp:
			var clear = true
			for c in (near_cars(q.p.x, q.p.y) if city else cars):
				if c.alive and pow(c.x - q.p.x, 2) + pow(c.y - q.p.y, 2) < 110 * 110: clear = false
			if t >= q.t and clear:
				props.append(q.p)
				if vol(q.p.x, q.p.y) > 0.2: sparks(q.p.x, q.p.y, 6)
			else: keep.append(q)
		resp = keep
	if city: _prop_act(dt)
	pmov = 0
	for p in (pact if city else props):
		if p.dead: continue
		if p.ox == null:
			p.ox = p.x; p.oy = p.y
		if p.fuse < 0 and not p.vx and not p.vy and not p.av: continue
		pmov += 1
		p.x += p.vx * dt; p.y += p.vy * dt; var f = exp(-2.6 * dt); p.vx *= f; p.vy *= f; p.a += p.av * dt; p.av *= f
		if abs(p.vx) < 0.5 and abs(p.vy) < 0.5 and abs(p.av) < 0.02:
			p.vx = 0.0; p.vy = 0.0; p.av = 0.0
		if p.fuse >= 0 and not p.dead:
			p.fuse -= dt
			if p.fuse < 0:
				p.dead = true
				if not demo:
					var q = p.duplicate(); q.x = p.ox; q.y = p.oy; q.vx = 0.0; q.vy = 0.0; q.av = 0.0; q.fuse = -1.0; q.hp = 1 if p.ty == "barrel" else 2; q.dead = false; q.src = null
					resp.append({"p": q, "t": t + rnd(14, 20)})
				boom(p.x, p.y, 1.8 if p.ty == "pump" else 1.3, p.src, true)
	if city: _prop_grid()
	for c in cars:
		if city and pmov == 0 and c.resting(): continue   # nothing can touch a still car while every prop is still
		carProps(c)
	var live = []
	for p in props:
		if not p.dead: live.append(p)
	props = live
	if city:
		live = []
		for p in pact:
			if not p.dead: live.append(p)
		pact = live
	chainUpdate(dt)
	_bullets(dt)
	# rockets
	for rr in rkt:
		rr.l -= dt; var bt = null; var ba = 0.7
		for c in cars:
			if c == rr.own or not c.alive: continue
			var dx = c.x - rr.x; var dy = c.y - rr.y
			if dx * dx + dy * dy > 650 * 650: continue
			var an = angN(atan2(dy, dx) - rr.a)
			if abs(an) < abs(ba):
				ba = an; bt = c
		if bt: rr.a += clamp(ba, -2.6 * dt, 2.6 * dt)
		rr.x += cos(rr.a) * rr.sp * dt; rr.y += sin(rr.a) * rr.sp * dt; smoke(rr.x, rr.y, false)
		for c in cars:
			if c == rr.own: continue
			if pow(c.x - rr.x, 2) + pow(c.y - rr.y, 2) < pow(c.l * 0.5 + 5, 2):
				rr.dead = true; break
		if rr.l <= 0 or (city and T.inBlock(rr.x, rr.y)): rr.dead = true
		if rr.dead:
			secK = 0.6 if rr.own and rr.own.player else 1.0; boom(rr.x, rr.y, 1, rr.own); secK = 1.0
	rkt = _alive(rkt)
	for mn in mines:
		mn.arm -= dt; mn.ot -= dt
		if mn.arm > 0: continue
		for c in cars:
			if not c.alive or (c == mn.own and mn.ot > 0): continue
			if pow(c.x - mn.x, 2) + pow(c.y - mn.y, 2) < pow(c.l * 0.5 + 14, 2):
				mn.dead = true; secK = 0.6 if mn.own and mn.own.player else 1.0; boom(mn.x, mn.y, 1.05, mn.own); secK = 1.0; break
	mines = _alive(mines)
	dist += Vector2(me.vx, me.vy).length() * dt
	if td: td.t -= dt
	for fi in fires:
		fi.t -= dt
		if randf() < dt * 14: flame(fi.x + rnd(-8, 8), fi.y + rnd(-8, 8))
		for c in cars:
			if c != fi.own and c.alive and pow(c.x - fi.x, 2) + pow(c.y - fi.y, 2) < 26 * 26: hurt(c, 16 * dt, fi.own, -1)
	var fk = []
	for fi in fires:
		if fi.t > 0: fk.append(fi)
	fires = fk
	if not demo and me.alive and go:
		var m = me; var ca = cos(m.a); var sa = sin(m.a); var ms = Vector2(m.vx, m.vy).length(); var sl = false
		for c in cars:
			if c == m or not c.alive: continue
			var dx = c.x - m.x; var dy = c.y - m.y; var d = Vector2(dx, dy).length()
			if d > 45 and d < 200 and ms > 150 and abs(angN(atan2(dy, dx) - m.a)) < 0.24 and c.vx * ca + c.vy * sa > 100: sl = true
			if d > 34 and d < 60 and m.pop < 0.1 and t > c.nm and Vector2(c.vx - m.vx, c.vy - m.vy).length() > 170:
				c.nm = t + 3; m.turbo = min(m.tmax, m.turbo + 0.35); pop(m.x, m.y - 34, "NEAR MISS", "#ffd84a", true)
		if sl:
			if m.slip <= 0.4 and m.slip + dt > 0.4: pop(m.x, m.y - 34, "SLIPSTREAM", "#fff", true)
			m.slip = min(1.5, m.slip + dt)
			if m.slip > 0.4:
				m.turbo = min(m.tmax, m.turbo + dt * 0.25); part(0, m.x + rnd(-14, 14), m.y + rnd(-14, 14), -m.vx * 0.5, -m.vy * 0.5, 0.25, 2, "#ffffff")
		else: m.slip = max(0, m.slip - dt * 2)
	for p in pk:
		if p.rt > 0:
			p.rt -= dt; continue
		for c in cars:
			if c.alive and (p.ty != "part" or c.player) and pow(c.x - p.x, 2) + pow(c.y - p.y, 2) < pow(48 if p.ty == "part" else 40, 2):
				take(c, p); break
	for c in cars:
		if c.bw != null: blastTick(c, dt)
	fxl.step(dt)
	for rg in rings: rg.t -= dt
	rings = _pos_t(rings)
	for p in pops:
		p.t -= dt; p.y -= 22 * dt
	pops = _pos_t(pops)
	if not demo:
		dmgNums()
		if go and T.rail != null: trainUpdate(dt)
	if demo:
		if t > 75 or _alive_n() < 2:
			emit_signal("finished"); return
	elif not over:
		var left = 0
		for c in cars:
			if c.alive and not c.player: left += 1
		if city:
			if go and not demo: cr.step(dt)
		if not me.alive: end("wreck", 2.4, "Wrecked")
		elif city: pass
		elif left == 0: end("sweep", 2, "Clean Sweep")
		elif me.fin: end("fin", 1.6, "Finish")
		if go and me.alive and not T.arena:
			var h = T.TN[me.seg]
			if me.vx * h.x + me.vy * h.y < -60:
				wrongT += dt
				if wrongT > 1.2 and msg_t <= 0: say("Wrong Way", 0.8, "bad", 1)
			else: wrongT = 0
		var pp = prog(me)
		for c in cars:
			if not c.player and not T.arena: c.rb = clamp(1 - (prog(c) - pp) / T.N * 0.5, 0.95, 1.08)
	else:
		over -= dt
		if over <= 0:
			done = true; emit_signal("finished"); return
	_camera(dt)

# The city holds about 5,000 props (pumps, block props, street furniture). The web checks them through a 200 px grid
# (propGrid/nearProps); here the grid is built each tick from the props within 2,600 of the player, a list refreshed
# twice a second (cars farther out than that are despawned or parked).
func _prop_act(dt):
	pactT -= dt
	if pactT > 0: return
	pactT = 0.5; pact = []
	for p in props:
		if not p.dead and abs(p.x - me.x) < 2600 and abs(p.y - me.y) < 2600: pact.append(p)
func _prop_grid():
	pgr = {}
	for p in pact:
		if p.dead: continue
		var k = Vector2(floor(p.x / 200), floor(p.y / 200))
		if pgr.has(k): pgr[k].append(p)
		else: pgr[k] = [p]
func near_props(c):
	if not city: return props
	var ix = floor(c.x / 200); var iy = floor(c.y / 200); var o2 = []
	for gx in range(ix - 1, ix + 2):
		for gy in range(iy - 1, iy + 2):
			var a = pgr.get(Vector2(gx, gy))
			if a: o2 += a
	return o2

# collide() only acts on cars closer than A.l + B.l (at most 164 px for two buses), so in the city each car is
# checked against the cars in its own and the neighbouring 200 px cells, not against all of them
# per tick: the cars by 200 px cell, and the ones that can move (all but untouched parked cars)
var cgr = {}; var moving = []; var pmov = 0
func _car_grid():
	cgr = {}; moving = []
	for c in cars:
		var k = Vector2(floor(c.x / 200), floor(c.y / 200))
		if cgr.has(k): cgr[k].append(c)
		else: cgr[k] = [c]
		if c.alive and not c.resting(): moving.append(c)
# cars within 200 px of (x, y), in the cars' order within each cell (the web's loops find the first match in R.cars order;
# this keeps it within a cell, which is what matters for the 95 px follow check)
func near_cars(x, y):
	var o2 = []; var kx = floor(x / 200); var ky = floor(y / 200)
	for gx in range(kx - 1, kx + 2):
		for gy in range(ky - 1, ky + 2):
			var a = cgr.get(Vector2(gx, gy))
			if a: o2 += a
	return o2

func _collide_grid():
	var g = {}
	for i in cars.size():
		var c = cars[i]; var k = Vector2(floor(c.x / 200), floor(c.y / 200))
		if g.has(k): g[k].append(i)
		else: g[k] = [i]
	for i in cars.size():
		var A = cars[i]; var ra = A.resting(); var kx = floor(A.x / 200); var ky = floor(A.y / 200)
		for gx in range(kx - 1, kx + 2):
			for gy in range(ky - 1, ky + 2):
				var cell = g.get(Vector2(gx, gy))
				if cell == null: continue
				for j in cell:
					if j <= i: continue
					var B = cars[j]
					if ra and B.resting(): continue   # two untouched parked cars never move into each other
					collide(A, B)

func _alive(arr):
	var k = []
	for e in arr:
		if not e.dead: k.append(e)
	return k
func _pos_t(arr):
	var k = []
	for e in arr:
		if e.t > 0: k.append(e)
	return k
func _alive_n():
	var n = 0
	for c in cars:
		if c.alive: n += 1
	return n

func _camera(dt):
	var f = me
	if demo:
		f = cars[0]
		for c in cars:
			if c.alive:
				f = c; break
	if not demo:
		var near = false
		for c in cars:
			if c.alive and not c.player and pow(c.x - me.x, 2) + pow(c.y - me.y, 2) < 340 * 340: near = true
		mi += ((((1.0 if t - gunT < 0.5 else 0.7) if near else 0.0) + (0.3 if me.tbOn or me.dboost > 0 else 0.0)) - mi) * min(1, dt * 1.5)
	var sp = Vector2(f.vx, f.vy).length(); var k = min(1, dt * 3.6)
	var tdc = td.c if td != null and td.t > 0 else null
	var la = 0.38 if city else 0.31; var fw = f.vx * cos(f.a) + f.vy * sin(f.a); var hx = cos(f.a) * fw; var hy = sin(f.a) * fw
	var lx = (f.vx * 0.35 + hx * 0.65) * la; var ly = (f.vy * 0.35 + hy * 0.65) * la
	if cam_lx == null:
		cam_lx = lx; cam_ly = ly
	cam_lx += (lx - cam_lx) * min(1, dt * 2.2); cam_ly += (ly - cam_ly) * min(1, dt * 2.2)
	cam_x += (((f.x + tdc.x) / 2 if tdc else f.x + cam_lx) - cam_x) * k
	cam_y += (((f.y + tdc.y) / 2 if tdc else f.y + cam_ly) - cam_y) * k
	var zt = clamp(sqrt(640 * 480) / 430.0, 0.8, 1.7) * (1 - 0.24 * clamp((sp - 120) / 480.0, 0, 1)) * (0.85 if T.arena else 1.0) * (1.4 if tdc else 1.0) * (0.88 if f.tbOn else (0.95 if f.dboost > 0 else 1.0))
	cam_z += (zt - cam_z) * min(1, dt * (9 if tdc else (2.6 if f.tbOn else 1.5)))
	cam_shk *= exp(-7 * dt)
	if not demo: _engine()

func _engine():
	var sp = Vector2(me.vx, me.vy).length()
	if eng:
		var gears = [0, 95, 180, 275, 380, 1e9]; var gi = 0
		while sp > gears[gi + 1]: gi += 1
		var lo = gears[gi]; var hi = gears[gi + 1] if gi < 4 else lo + 260
		var rr = clamp((sp - lo) / (hi - lo), 0, 1)
		eng.pitch_scale = clamp(0.55 + (0.12 + 0.85 * rr if gi == 0 else 0.4 + 0.6 * rr) * 0.9 + gi * 0.04, 0.4, 2.2)
		eng.volume_db = -14.0 if me.alive else -80.0
	if skp: skp.volume_db = linear2db(max(0.0001, me.skA * 0.5)) if me.alive else -80.0

func cam_sh(v): cam_shk = max(cam_shk, v)

# the web render() camera transform, shake included
func apply_camera():
	var sx = rnd(-1, 1) * cam_shk; var sy = rnd(-1, 1) * cam_shk
	scale = Vector2(cam_z, cam_z)
	position = Vector2(320 - cam_x * cam_z + sx, 240 - cam_y * cam_z + sy)

func pause_audio(on):
	if eng: eng.stream_paused = on
	if skp: skp.stream_paused = on

# test driver for the autotest: the web game's window.__auto (the player car driven by ai())
func autopilot():
	input = {}
	if me.alive and count <= 0 and not over: ai_drive = true

# ------------------------------------------------------------------ player input (web human())
func inp_steer(): return input.get("st", 0.0)
func inp_hb(): return input.get("hb", false)

func human(c, dt):
	if over or c.fin:
		c.thr = 0; c.tb = 0; c.steer *= 0.9; return
	var st = input.get("st", 0.0)
	c.steer += (st - c.steer) * min(1, dt * (22 if st == 0 or st * c.steer < 0 else 12))
	var th = 1.0 if input.get("gas", false) else 0.0
	if input.get("brk", false): th = -1.0
	c.thr = th
	c.tb = 1 if input.get("tb", false) else 0
	var auto_on = G.settings.autofire
	var fir = input.get("fire", false)
	if not fir and auto_on and c.ammo > 0:
		aim(c)
		var tg = c._tg
		if tg and pow(tg.x - c.x, 2) + pow(tg.y - c.y, 2) < pow(220 * grng(), 2):
			fir = true; c.afT = t
	if fir and c.ammo > 0 and c.ft <= 0: shoot(c)
	if not fir and c.spinV: c.spinV = max(0, c.spinV - dt * 1.2)
	var aMine = false; var aRk = false; var aSp = false
	if auto_on and c.alive:
		var tg = c._tg
		if tg and tg.alive:
			var dd = pow(tg.x - c.x, 2) + pow(tg.y - c.y, 2)
			aRk = dd < 240 * 240 * pow(grng(), 2) and dd > 60 * 60; aSp = dd < 260 * 260
		for q in cars:
			if q == c or not q.alive: continue
			var dx = q.x - c.x; var dy = q.y - c.y
			if dx * dx + dy * dy < 190 * 190 and dx * cos(c.a) + dy * sin(c.a) < -20:
				aMine = true; break
	if (input.get("mine", false) or aMine) and c.mines > 0 and c.mt <= 0: dropMine(c)
	var want_rk = input.get("rk", false)
	if not want_rk and aRk and c.rk > 0 and c.mt2 <= 0:
		c.rkAT -= dt
		if c.rkAT <= 0:
			c.rkAT = 1.6; want_rk = true
	if want_rk and c.rk > 0 and c.mt2 <= 0: fireRocket(c)
	if c.spCD > 0: c.spCD -= dt
	if input.get("sp", false) or c.flT > 0 or (aSp and c.spCD <= 0): special(c, dt)
	if c.aoeCD != null and c.aoeCD > 0: c.aoeCD -= dt
	if input.get("aoe", false):
		input.aoe = false; shockwave(c)

# ------------------------------------------------------------------ web ai() for race tracks
func ai(c, dt):
	if not c.civ and not c.cop and not c.parked and not c.junk and not demo and me.alive:
		if c.aoeCD == null: c.aoeCD = rnd(3, 8)
		if c.aoeCD > 0: c.aoeCD -= dt
		elif pow(c.x - me.x, 2) + pow(c.y - me.y, 2) < 140 * 140 and randf() < 0.04:
			shockwave(c); c.aoeCD = rnd(7, 11)
	if c.parked:
		c.thr = 0; c.steer = 0; c.tb = 0; return
	var A = c.ai; var sp = Vector2(c.vx, c.vy).length()
	if not c.civ and not c.cop and not c.gang and not T.arena and not demo and me.alive and not me.fin:
		var gap = prog(me) - prog(c); var f = clamp(gap / (T.N * 0.2), -1, 1); var tg = 1 + 0.17 * f if f > 0 else 1 + 0.04 * f
		c.rb += (tg - c.rb) * min(1, dt * 0.8)
	var tx = 0.0; var ty = 0.0; var want = c.spd
	if T.city:
		var r3 = _ai_city(c, A)
		tx = r3[0]; ty = r3[1]; want = r3[2]
	else:
		var look = 4 + int(sp / 60); var p = T.P[(c.seg + look) % T.N]; var q = T.TN[(c.seg + look * 2) % T.N]; var h = T.TN[c.seg]
		A.lt -= dt
		if A.lt <= 0:
			A.lane = rnd(-0.6, 0.6) * T.hw; A.lt = rnd(1.5, 4)
		A.lc += (A.lane - A.lc) * min(1, dt * 1.2)
		if A.block and me.alive and not demo:
			var dp = prog(c) - prog(me)
			if dp > 0 and dp < 14:
				var hh = T.P[c.seg]; var ht = T.TN[c.seg]; var ml = (me.x - hh.x) * (-ht.y) + (me.y - hh.y) * ht.x
				A.lc += (clamp(ml, -T.hw * 0.7, T.hw * 0.7) - A.lc) * min(1, dt * 3)
		var pt = T.TN[(c.seg + look) % T.N]
		tx = p.x - pt.y * A.lc; ty = p.y + pt.x * A.lc
		want = c.spd * (1 - clamp(abs(angN(atan2(q.y, q.x) - atan2(h.y, h.x))) - 0.3, 0, 1) * 0.45 * A.care)
		if c.fin: want *= 0.5
	if not T.arena and (A.ram or A.hate) and not (A.has("kd") and A.hate):
		var tg = me if A.hate and me.alive else null
		if not tg and A.ram:
			for oc in cars:
				if oc != c and oc.alive and pow(oc.x - c.x, 2) + pow(oc.y - c.y, 2) < 220 * 220:
					tg = oc; break
		if tg:
			var dx = tg.x - c.x; var dy = tg.y - c.y
			if dx * dx + dy * dy < 280 * 280 and abs(angN(atan2(dy, dx) - c.a)) < 1.1:
				tx = tx * 0.3 + (tg.x + tg.vx * 0.2) * 0.7; ty = ty * 0.3 + (tg.y + tg.vy * 0.2) * 0.7
	A.kite = 0
	var chase = (c.cop or (c.gang and gh.get(c.gz, 0) >= 2)) if city else A.hate
	if not c.civ and not c.junk and not demo and me.alive and chase:
		var m = me; var armed = not c.cop and c.ammo > 0
		var dx = c.x - m.x; var dy = c.y - m.y; var d = Vector2(dx, dy).length()
		if d == 0: d = 1
		if not A.has("kd"):
			A.kd = rnd(210, 290); A.side = -1 if randf() < 0.5 else 1; A.ph = 0; A.pt = rnd(1, 2)
		var hold = armed
		if c.cop:
			var nn = 0
			for oc in cars:
				if oc != c and oc.cop and oc.alive and pow(oc.x - m.x, 2) + pow(oc.y - m.y, 2) < d * d: nn += 1
			hold = nn >= 2
		if hold and d < A.kd * 1.7:
			A.kite = 1; A.pt -= dt
			if A.pt <= 0:
				A.ph = A.ph ^ 1 if armed else 0; A.pt = rnd(1, 1.6) if A.ph else rnd(1.2, 2.4)
				if not A.ph and randf() < 0.35: A.side *= -1
			var nx2; var ny2; var nw
			if A.ph and d > A.kd * 0.65:
				nx2 = m.x + m.vx * 0.3; ny2 = m.y + m.vy * 0.3; nw = c.spd * 0.45 if d > A.kd * 1.1 else 80.0
			else:
				var oa = atan2(dy, dx) + A.side * (0.3 if d < A.kd * 0.8 else 0.85); var rr = A.kd * 1.1
				nx2 = m.x + cos(oa) * rr; ny2 = m.y + sin(oa) * rr; nw = c.spd * (0.85 if d < A.kd * 0.8 else 0.6)
			for oc in cars:
				if oc != c and oc.alive and not oc.player:
					var ex = c.x - oc.x; var ey = c.y - oc.y; var e2 = ex * ex + ey * ey
					if e2 < 110 * 110:
						var e = sqrt(e2) if e2 > 0 else 1.0
						nx2 += ex / e * 120; ny2 += ey / e * 120
			if city and (T.inBlock(nx2, ny2) or T.inBlock((c.x + nx2) / 2, (c.y + ny2) / 2)):
				if d < A.kd: want = min(want, c.spd * 0.35)
			else:
				tx = nx2; ty = ny2; want = min(want, nw)
	var diff = angN(atan2(ty - c.y, tx - c.x) - c.a); var st = clamp(diff * 2.4, -1, 1)
	var th = -1 if sp > want * 1.12 else (0 if sp > want else 1)
	for oc in (cars if not T.arena else []):
		if not oc.alive:
			var dx = oc.x - c.x; var dy = oc.y - c.y
			if dx * dx + dy * dy < 170 * 170:
				var an = angN(atan2(dy, dx) - c.a)
				if abs(an) < 0.7: st = clamp(st + (-0.9 if an > 0 else 0.9), -1, 1)
	if sp < 28:
		A.st += dt
		if A.st > 0.9:
			A.rev = 0.8; A.st = 0
	else: A.st = 0
	if A.rev > 0:
		A.rev -= dt; th = -1; st = -st
	c.steer += (st - c.steer) * min(1, dt * 10); c.thr = th
	A.tb -= dt; c.tb = 1 if A.tb > 0 else 0
	if c.turbo > 0.3 and abs(diff) < 0.1 and randf() < dt * 0.25: A.tb = 1
	if t < A.peace or c.fin or c.cop: return
	var fire = false
	for oc in cars:
		if oc == c or not oc.alive or (city and not oc.player): continue
		var dx = oc.x - c.x; var dy = oc.y - c.y; var d = Vector2(dx, dy).length()
		if d > (460 if A.snipe else 390): continue
		var an = abs(angN(atan2(dy, dx) - c.a))
		if an < (0.24 if A.snipe else (0.2 if A.kite and oc.player else 0.13)) or (A.hate and oc.player and an < 0.2): fire = true
		if c.spT != "" and c.spN > 0 and ((c.spT == "shot" and an < 0.25 and d < 210) or (c.spT == "flame" and an < 0.3 and d < 150) or (c.spT == "oil" and an > 2.5 and d < 200 and randf() < dt * 2) or (c.spT == "emp" and d < 200 and randf() < dt)):
			special(c, dt)
		if an < 0.2 and d > 120 and c.rk > 0 and c.mt2 <= 0 and randf() < dt * 0.6: fireRocket(c)
		if an > 2.5 and d < 190 and c.mines > 0 and c.mt <= 0 and randf() < dt * 0.9: dropMine(c)
	if fire and c.ammo > 0 and c.ft <= 0: shoot(c)

# the web ai() city branch: grid waypoints, lanes, roundabouts, lights and following (returns tx, ty, want)
func _ai_city(c, A):
	var L = T.L; var tx = 0.0; var ty = 0.0; var want = c.spd
	var ch = me if (c.cop or (c.gang and gh.get(c.gz, 0) >= 2)) and me.alive else null
	var gl = ch if ch else c.goal
	var direct = false
	if ch:
		var dx = ch.x - c.x; var dy = ch.y - c.y
		if dx * dx + dy * dy < 460 * 460:
			direct = true
			for q in range(1, 6):
				if T.inBlock(c.x + dx * q / 6.0, c.y + dy * q / 6.0):
					direct = false; break
		if direct:
			tx = ch.x + ch.vx * 0.2; ty = ch.y + ch.vy * 0.2; A.wp = null
	if direct: return [tx, ty, want]
	var w = A.get("wp")
	var rr = 110.0
	if w:
		for q in L.rb:
			if q.x == w.x and q.y == w.y:
				rr = q.r + 100; break
	if not w or pow(w.x - c.x, 2) + pow(w.y - c.y, 2) < rr * rr:
		var ix = 0; var iy = 0
		for k in range(1, int(L.NX) + 1):
			if abs(L.NXc[k] - c.x) < abs(L.NXc[ix] - c.x): ix = k
		for k in range(1, int(L.NY) + 1):
			if abs(L.NYc[k] - c.y) < abs(L.NYc[iy] - c.y): iy = k
		var best = null; var bs = 1e18
		var opts = []; var cand = []; var dr = A.get("dir")
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			if T.eOK(ix, iy, d):
				opts.append(d)
				if gl or not dr or not (d[0] == -dr[0] and d[1] == -dr[1]): cand.append(d)
		for d in (cand if cand.size() else opts):
			var X = L.NXc[ix + d[0]]; var Y = L.NYc[iy + d[1]]
			var sc = (pow(X - gl.x, 2) + pow(Y - gl.y, 2) + rnd(40000 if ch else 6000)) if gl else rnd(1)
			if sc < bs:
				bs = sc; best = {"x": X, "y": Y, "d": d, "lw": L.RWY[iy] if d[0] else L.RWX[ix], "n": T.lightSet.get(str(ix + d[0]) + "," + str(iy + d[1]))}
		if not best: best = {"x": L.NXc[ix], "y": L.NYc[iy], "d": [0, 0], "lw": 200, "n": null}
		A.wp = best; A.dir = best.d
	var d = A.dir if A.get("dir") else [0, 0]; var lo = T.laneOf(A.wp.lw if A.wp.lw else 200)
	if d[0]:
		tx = c.x + d[0] * 150; ty = A.wp.y + d[0] * lo
	elif d[1]:
		tx = A.wp.x - d[1] * lo; ty = c.y + d[1] * 150
	else:
		tx = A.wp.x; ty = A.wp.y
	for q in L.rb:
		var dx = c.x - q.x; var dy = c.y - q.y; var dd = Vector2(dx, dy).length()
		if dd > q.r + 120: continue
		var an = atan2(dy, dx); var ex = atan2(d[1], d[0]); var df = angN(an - ex)
		if (d[0] or d[1]) and df > -0.35 and df < 0.45 and dd > q.r + 30: break
		var oa = an - 0.65; var orr = q.r + 52
		tx = q.x + cos(oa) * orr; ty = q.y + sin(oa) * orr; want = min(want, c.spd * 0.55)
		break
	if c.civ and A.wp.n and A.get("dir"):
		var n = A.wp.n; var ax = 0 if A.dir[0] else 1
		if cr.lightState(n, ax) > 0:
			var dd = Vector2(A.wp.x - c.x, A.wp.y - c.y).length(); var sdd = (L.RWX[n.i] if ax == 0 else L.RWY[n.j]) / 2.0 + 38
			if dd > sdd - 6 and dd < sdd + 140: want = min(want, 0.0 if dd < sdd + 30 else c.spd * 0.35)
	if c.civ:
		var ca = cos(c.a); var sa = sin(c.a)
		for oc in near_cars(c.x, c.y):
			if oc == c or not oc.alive: continue
			var dx = oc.x - c.x; var dy = oc.y - c.y; var ah = dx * ca + dy * sa
			if ah > 0 and ah < 95 and abs(-dx * sa + dy * ca) < 26:
				want = min(want, max(0, (oc.vx * ca + oc.vy * sa) - 20)); break
	want = min(want, c.spd * (0.6 if pow(A.wp.x - c.x, 2) + pow(A.wp.y - c.y, 2) < 210 * 210 else 1.0))
	return [tx, ty, want]

# ------------------------------------------------------------------ weapons
func aim(c):
	c._tg = null
	if not c.player: return c.a
	var gsp = 1100.0; var AR = 420 * grng(); var best = 0.0; var bs = 1e9
	for oc in cars:
		if oc == c or not oc.alive or (oc.civ and not city): continue
		var dx = oc.x - c.x; var dy = oc.y - c.y; var d = Vector2(dx, dy).length()
		if d > AR or d < 20 or not on_scr(oc, 18): continue
		var tt = d / gsp; var an = angN(atan2(dy + oc.vy * tt, dx + oc.vx * tt) - c.a); var aa = abs(an)
		if aa > 0.2: continue
		var s = d * (1 + aa * 2.5) * (1.35 if oc.civ else 1.0)
		if s < bs:
			bs = s; best = an; c._tg = oc
	if not c._tg:
		for oc in cars:
			if oc == c or not oc.alive or (oc.civ and not city): continue
			var dx = oc.x - c.x; var dy = oc.y - c.y; var d = Vector2(dx, dy).length()
			if d < AR and on_scr(oc, 18) and abs(angN(atan2(dy, dx) - c.a)) < 0.42:
				c._tg = oc; break
	return c.a + best

func on_scr(oc, mg): return abs(oc.x - cam_x) * cam_z < 320 - mg and abs(oc.y - cam_y) * cam_z < 240 - mg

func shoot(c):
	var g = G.R.GUN0; var twin = c.player; c.shN += 1
	if c.player:
		fired = 1
		if c.shN % 3 == 0: cam_sh(1.1)
	var rate = g.rate
	if c.player:
		c.spinV = min(1, c.spinV + 0.12); rate /= 0.35 + 0.65 * c.spinV
	c.mfl = 0.07; c.ft = rate * (0.75 if c.trait == "guns" else 1.0) * (0.62 if c.hot > 0 else 1.0); c.ammo -= 1; c.gs = -c.gs; c.kick = 1.0
	if c.player or randf() < 0.6:
		part(3, c.x, c.y, c.vx * 0.6 + rnd(-90, 90) - sin(c.a) * 120 * c.gs, c.vy * 0.6 + rnd(-90, 90) + cos(c.a) * 120 * c.gs, rnd(0.3, 0.6), 3.5, "#d9b64a")
	var ca = cos(c.a); var sa = sin(c.a); var base = aim(c)
	for side in ([-1, 1] if twin else [c.gs]):
		var ox = c.x + ca * c.l * 0.5 - sa * c.w * 0.32 * side; var oy = c.y + sa * c.l * 0.5 + ca * c.w * 0.32 * side
		var an = base + rnd(-g.spread, g.spread)
		bul.append({"x": ox, "y": oy, "vx": cos(an) * g.sp + c.vx, "vy": sin(an) * g.sp + c.vy, "l": (1045.0 / g.sp) * (0.4 * grng() if c.player else 0.45),
			"own": c, "tg": c._tg, "d": c.gd * g.dmg * (1.8 if c.hot > 0 else 1.0) * (0.6 if twin else 1.0), "hot": c.hot > 0, "col": g.col if c.player else "",
			"w": 1.0, "push": 1.0, "pc": 0, "age": 0.0, "hit": false, "sp": false, "hs": []})
		part(2, ox, oy, c.vx, c.vy, 0.06, 6, "#ff8a6a" if c.hot > 0 else "#ffe9a0")
	var v = vol(c.x, c.y)
	if v > 0.1 and t - gunT > 0.07:
		gunT = t; sfx("gat%d" % (1 + randi() % 3), 0.75 if c.player else v * 0.6 * 0.75, rnd(0.94, 1.07), 0.045)

func _bullets(dt):
	for b in bul:
		b.l -= dt; b.age += dt
		if b.tg and b.tg.alive:
			var cur = atan2(b.vy, b.vx); var da = angN(atan2(b.tg.y - b.y, b.tg.x - b.x) - cur)
			if abs(da) < 0.7:
				var rr = cur + clamp(da, -2.4 * dt, 2.4 * dt); var v = Vector2(b.vx, b.vy).length()
				b.vx = cos(rr) * v; b.vy = sin(rr) * v
		for s in 2:
			if b.l <= 0: break
			b.x += b.vx * dt / 2; b.y += b.vy * dt / 2
			if city and T.inBlock(b.x, b.y):
				b.l = 0; b.hit = true
				if vol(b.x, b.y) > 0.05:
					sparks(b.x - b.vx * 0.012, b.y - b.vy * 0.012, 4, -b.vx * 0.25, -b.vy * 0.25); part(1, b.x - b.vx * 0.01, b.y - b.vy * 0.01, rnd(-20, 20), rnd(-20, 20), 0.4, 7, "#9a948a")
					rings.append({"x": b.x, "y": b.y, "t": 0.09, "m": 0.09, "R": 14 * b.w, "c": "#ffd27a"})
					if b.own.player: hlAdd(b.x - b.vx * 0.012, b.y - b.vy * 0.012, b.col if b.col != "" else "#ffd27a", 0.6)
				continue
			for c in cars:
				if c == b.own or b.hs.has(c): continue
				var dx = b.x - c.x; var dy = b.y - c.y
				if dx * dx + dy * dy > c.l * c.l: continue
				var ca = cos(c.a); var sa = sin(c.a)
				if abs(dx * ca + dy * sa) < c.l / 2 + 2 and abs(-dx * sa + dy * ca) < c.w / 2 + 2:
					b.l = 0; b.hit = true
					sparks(b.x, b.y, 7 if b.own.player else 4, -b.vx * 0.35, -b.vy * 0.35)
					if randf() < 0.35: part(1, b.x, b.y, -b.vx * 0.04 + rnd(-20, 20), -b.vy * 0.04 + rnd(-20, 20), rnd(0.4, 0.7), rnd(6, 10), "#8a8480")
					rings.append({"x": b.x, "y": b.y, "t": 0.14, "m": 0.14, "R": 30 if b.hot else 22, "c": "#ff7a5a" if b.hot else "#ffe58a"})
					if b.own.player:
						part(5, b.x, b.y, 0, 0, 0.12, 24, "#fff"); hlAdd(b.x, b.y, "#ffe0a0", 1)
						if t - hitS > 0.045:
							hitS = t; sfx("hit%d" % (1 + randi() % 3), 0.75, rnd(0.9, 1.1), 0.05)
					if c.alive:
						var zz = zone_of(c, b.x, b.y); var zm = 1.5 if zz == 2 else (0.7 if zz == 0 else 1.0)
						var bd = (b.d if b.sp else b.d * ((((1.35 if c.cop else 1.8) if b.own.player and (c.civ or c.cop or c.junk) else 0.6) if city and not c.player else 0.17))) * zm
						if zz == 2 and b.own.player and randf() < 0.3: rings.append({"x": b.x, "y": b.y, "t": 0.2, "m": 0.2, "R": 34, "c": "#ff3b2f"})
						if (zz == 1 or zz == 3) and randf() < (0.035 if b.own.player else 0.012):
							if c.flat == null: c.flat = [0, 0, 0, 0]
							var wi = null
							for i in ([1, 3] if zz == 1 else [0, 2]):
								if not c.flat[i] and c.wh[i]:
									wi = i; break
							if wi != null:
								c.flat[wi] = 1; sparks(b.x, b.y, 8)
								if b.own.player: pop(c.x, c.y - 30, "TIRE SHOT", "#ffd84a", true)
								elif c.player: say("Tire Shot Out", 1, "bad", 2)
						var pu = b.push * (2.2 if b.own.player and (c.civ or c.cop or c.junk) else 1.0)
						c.vx = c.vx * 0.988 + b.vx * 0.0035 * pu; c.vy = c.vy * 0.988 + b.vy * 0.0035 * pu; c.av += rnd(-0.5, 0.5) * pu
						if b.own.player: c.dmgA += bd
						hurt(c, bd * (0.6 if c.player else 1.0), b.own, zone_of(c, b.x, b.y))
					break
			if b.l > 0:
				for p in near_props(b):
					if p.dead or (p.ty != "barrel" and p.ty != "crate" and p.ty != "pump"): continue
					if pow(b.x - p.x, 2) + pow(b.y - p.y, 2) < pow(p.r + 3, 2):
						b.l = 0; sparks(b.x, b.y, 3)
						if p.ty == "crate": breakCrate(p)
						else:
							p.hp -= 1
							if p.hp <= 0 and p.fuse < 0:
								p.fuse = 0.01; p.src = b.own
						break
	for b in bul:
		if b.l <= 0 and not b.hit and vol(b.x, b.y) > 0.05:
			part(1, b.x, b.y, rnd(-15, 15), rnd(-15, 15), 0.35, 4, "#cfc3a8")
			if randf() < 0.5: world.decal("hole", b.x, b.y, 7, rnd(TAU2), 0.6)
	var k = []
	for b in bul:
		if b.l > 0: k.append(b)
	bul = k

func special(c, dt):
	if c.spT == "" or c.spN <= 0: return
	if c.player and c.spMax:
		if c.flT > 0:
			c.flT -= dt; return special0(c, dt)
		if c.spCD > 0: return
		c.spCD = c.spMax
		if c.spT == "flame":
			c.flT = 2.4; return
		c.mt3 = 0
		return special0(c, dt)
	return special0(c, dt)

func special0(c, dt):
	var tt = c.spT; var ca = cos(c.a); var sa = sin(c.a); var fx = c.x + ca * c.l * 0.55; var fy = c.y + sa * c.l * 0.55; var k = 0.6
	var big = c.player and c.spMax
	if c.player and tt != "oil": fired = 1
	if tt == "flame":
		c.spN -= dt
		for i in (4 if big else 2):
			var an = c.a + rnd(-0.36, 0.36); var v = rnd(300, 480) * (1.4 if big else 1.0)
			part(2, fx, fy, cos(an) * v + c.vx, sin(an) * v + c.vy, rnd(0.2, 0.34), rnd(8, 14), pick(["#ffb020", "#ff6a1a", "#ffe070", "#fff3c0"]))
		for oc in cars:
			if oc == c or not oc.alive: continue
			var dx = oc.x - fx; var dy = oc.y - fy; var d = Vector2(dx, dy).length(); var fr = 240 if big else 160; var fd = 95 if big else 38
			if d < fr + oc.l * 0.4 and abs(angN(atan2(dy, dx) - c.a)) < (0.5 if big else 0.38):
				hurt(oc, fd * dt * k * (0.5 if oc.player else 1.0), c, -1)
				if big:
					oc.burn = max(oc.burn, 1.5); oc.vx += ca * 140 * dt; oc.vy += sa * 140 * dt
		for p in props:
			if p.dead: continue
			var dx = p.x - fx; var dy = p.y - fy
			if dx * dx + dy * dy < 150 * 150 and abs(angN(atan2(dy, dx) - c.a)) < 0.38:
				if p.ty == "barrel" or p.ty == "pump":
					if p.fuse < 0:
						p.fuse = 0.3; p.src = c
				elif p.ty == "crate" and randf() < dt * 3: breakCrate(p)
		if t - gunT > 0.12 and vol(c.x, c.y) > 0.1:
			gunT = t; sfx("flame", 0.8, rnd(0.95, 1.05), 0.5)
		return
	if c.mt3 > 0: return
	c.spN -= 1
	if tt == "shot":
		c.mt3 = 0.55; c.kick = 4.0 if big else 2.2; c.ft = 0.1
		for i in (12 if big else 7):
			var an = c.a + rnd(-0.24, 0.24); var v = 1000.0 if big else 900.0
			bul.append({"x": fx, "y": fy, "vx": cos(an) * v + c.vx, "vy": sin(an) * v + c.vy, "l": 0.3 if big else 0.2, "own": c, "tg": null, "d": (11.0 if big else 5.5) * k,
				"sp": true, "push": 5.0 if big else 1.0, "w": 1.6 if big else 1.0, "hot": false, "col": "", "pc": 0, "age": 0.0, "hit": false, "hs": []})
		if big:
			rings.append({"x": fx, "y": fy, "t": 0.15, "m": 0.15, "R": 40, "c": "#ffd27a"}); c.vx -= ca * 60; c.vy -= sa * 60
		var v2 = vol(c.x, c.y)
		if v2 > 0.1:
			sfx("toomp", 1.1 * v2, rnd(0.95, 1.05), 0.1)
			if c.player: cam_sh(6)
	elif tt == "emp":
		var RR = 440 if big else 270
		c.mt3 = 1.5; rings.append({"x": c.x, "y": c.y, "t": 0.5, "m": 0.5, "R": RR, "c": "#7fd0ff"})
		if big:
			rings.append({"x": c.x, "y": c.y, "t": 0.7, "m": 0.7, "R": RR * 1.15, "c": "#ffffff"}); cam_sh(8)
		for oc in cars:
			if oc != c and oc.alive and pow(oc.x - c.x, 2) + pow(oc.y - c.y, 2) < RR * RR:
				oc.stall = 4.5 if big else 2.2; sparks(oc.x, oc.y, 16 if big else 8)
				if big:
					var dx = oc.x - c.x; var dy = oc.y - c.y; var d = max(1, Vector2(dx, dy).length())
					oc.vx += dx / d * 160; oc.vy += dy / d * 160; oc.ft = max(oc.ft, 4); hurt(oc, 22, c, -1)
		var v3 = vol(c.x, c.y)
		if v3 > 0.1:
			sfx("implode", min(1.3, v3 * 1.2), 1, 0.05); flash = 0.06
	else:
		c.mt3 = 0.7
		if c.player: sfx("splat", 0.8, 1, 0.05)
		if big:
			for qq in [-1, 0, 1]:
				var an = c.a + PI + qq * 0.5; var d = c.l * 0.5 + 40 + (10 if qq else 30)
				slick(c.x + cos(an) * d, c.y + sin(an) * d, rnd(42, 54))
		else: slick(c.x - ca * (c.l * 0.5 + 26), c.y - sa * (c.l * 0.5 + 26), rnd(24, 32))
		if vol(c.x, c.y) > 0.2: sfx("thunk", 0.6, 1, 0.05)

func slick(px, py, rr):
	oil.append({"x": px, "y": py, "r": rr}); world.add_oil(px, py, rr)

func fireRocket(c):
	if c.player: fired = 1
	c.mt2 = 0.8; c.rk -= 1
	var ca = cos(c.a); var sa = sin(c.a)
	rkt.append({"x": c.x + ca * c.l * 0.6, "y": c.y + sa * c.l * 0.6, "a": c.a, "sp": 520 + Vector2(c.vx, c.vy).length(), "l": 1.7, "own": c, "dead": false})
	var v = vol(c.x, c.y)
	if v > 0.1: sfx("missile", min(1, 0.85 * v), rnd(0.95, 1.1), 0.1)

func dropMine(c):
	c.mt = 0.6; c.mines -= 1
	var ca = cos(c.a); var sa = sin(c.a)
	mines.append({"x": c.x - ca * (c.l * 0.5 + 14), "y": c.y - sa * (c.l * 0.5 + 14), "arm": 0.0, "own": c, "ot": 1e9 if c.player else 4.0, "dead": false})
	if vol(c.x, c.y) > 0.2: sfx("thunk", 0.6, 1, 0.05)

# ------------------------------------------------------------------ BLAST (shockwave / blastTick / blastGo)
const AOE_CD = 5.0; const AOE_R = 190.0; const BL_R = 440.0; const BL_WIND = 0.7
func shockwave(c):
	if not c.alive or (c.aoeCD != null and c.aoeCD > 0) or c.bw != null or over or done: return false
	c.aoeCD = AOE_CD; var mm = c.player
	c.bw = {"t": 0.0, "T": BL_WIND if mm else 0.55, "R": BL_R if mm else AOE_R * 1.3, "me": mm}
	var v = 1.0 if mm else vol(c.x, c.y)
	if v > 0.05: sfx("implode", (1.0 if mm else 0.8) * v, 1.08 if mm else 1.25, 0.3)
	if mm: pop(c.x, c.y - 50, "BLAST", "#7fe8ff", true)
	return true

func blastTick(c, dt):
	var b = c.bw
	if not c.alive or done:
		c.bw = null; return
	b.t += dt; var u = min(1, b.t / b.T)
	if randf() < dt * (70 if b.me else 30):
		var an = rnd(TAU2); var rr = b.R * rnd(0.35, 0.6) * (1 - u * 0.35); var s = rr / rnd(0.22, 0.32)
		part(1, c.x + cos(an) * rr, c.y + sin(an) * rr, -cos(an) * s + c.vx, -sin(an) * s + c.vy, rnd(0.2, 0.3), rnd(2, 3.5), pick(["#bff4ff", "#7fe8ff", "#ffffff", "#ffd27a"]))
	var k = exp(-1.6 * dt); c.vx *= k; c.vy *= k
	if b.me: cam_sh(1.5 + 5 * u * u)
	if b.t >= b.T:
		c.bw = null; blastGo(c, b)

func blastGo(c, b):
	var bx = c.x; var by = c.y; var RR = b.R; var mm = b.me; var v = 1.0 if mm else vol(bx, by); var nf = 0
	for oc in cars:
		if oc == c: continue
		var dx = oc.x - bx; var dy = oc.y - by; var d = max(1, Vector2(dx, dy).length())
		if d > RR + oc.l * 0.4: continue
		var k = clamp(1 - d / RR, 0, 1); var mf = min(1.6, 2400 / max(1500, oc.m * 1000)); var push = (300 + 620 * k) * mf
		oc.vx += dx / d * push; oc.vy += dy / d * push; oc.av += rnd(-8, 8) * (0.3 + k)
		if not (oc.air > 0):
			oc.air = 0.3 + 0.45 * k; oc.airT = oc.air
		if oc.alive:
			hurt(oc, (14 if oc.civ else (32 if city else 24)) * (0.45 + 0.55 * k) * (1.0 if mm else 0.8), c, zone_of(oc, bx, by)); oc.lastHit = c; oc.ai.st = 0
		elif not oc.blown2 and k > 0.6 and oc.cfuse == null and nf < 3:
			nf += 1; oc.cfuse = rnd(0.35, 0.9); oc.cSrc = c
	for p in props:
		if p.dead: continue
		var dx = p.x - bx; var dy = p.y - by; var d = max(1, Vector2(dx, dy).length())
		if d > RR: continue
		var k = 1 - d / RR
		p.vx += dx / d * 700 * k; p.vy += dy / d * 700 * k; p.av += rnd(-12, 12)
		if p.ty == "crate": breakCrate(p)
		elif (p.ty == "barrel" or p.ty == "pump") and p.fuse < 0:
			p.fuse = 0.12 + 0.4 * (d / RR); p.src = c
	fxl.blast_push(bx, by, RR)
	for mn in mines:
		if mn.dead: continue
		var dx = mn.x - bx; var dy = mn.y - by; var d = max(1, Vector2(dx, dy).length())
		if d < RR * 0.8:
			var s = (1 - d / RR) * 90; mn.x += dx / d * s; mn.y += dy / d * s
	fxl.explosion(bx, by, 1.5 if mm else 1.0, 1, RR * (0.95 if mm else 0.85), 1.25, true)
	blw.append({"x": bx, "y": by, "t": 0.0, "T": 0.55 if mm else 0.45, "R": RR * 1.08})
	rings.append({"x": bx, "y": by, "t": 0.5, "m": 0.5, "R": RR * 1.1, "c": "#bff4ff"}); rings.append({"x": bx, "y": by, "t": 0.7, "m": 0.7, "R": RR * 1.25, "c": "#ffb060"})
	var n = 26 if mm else 14
	for i in n:
		var an = i / float(n) * TAU2 + rnd(-0.1, 0.1); var s = rnd(380, 520) * (RR / BL_R)
		part(1, bx + cos(an) * 24, by + sin(an) * 24, cos(an) * s, sin(an) * s, rnd(0.55, 0.9), rnd(14, 22), pick(["#6e655c", "#857a6c", "#5a524a"]))
	for i in (22 if mm else 10):
		var an = rnd(TAU2); var s = rnd(260, 620)
		part(1, bx, by, cos(an) * s, sin(an) * s, rnd(0.4, 0.9), rnd(2.5, 4.5), pick(["#ffd27a", "#ff8a2a", "#fff3c0", "#bff4ff"]))
	for i in (4 if mm else 2):
		var an = rnd(TAU2); var s = rnd(80, 260)
		part(2, bx, by, cos(an) * s, sin(an) * s, rnd(0.3, 0.6), rnd(14, 26), pick(["#ffb020", "#ff6a1a", "#ffe070", "#fff3c0"]))
	sparks(bx, by, 12 if mm else 6); debris(bx, by, 10 if mm else 5, "#333")
	world.decal("scorch", bx, by, (120 if mm else 70) * 2.4, rnd(TAU2), 0.8)
	flashL = {"x": bx, "y": by, "t": 0.4 if mm else 0.3, "m": 0.7 if mm else 0.5, "r": 400 if mm else 280, "c": "#bff4ff"}
	if mm or v > 0.5:
		stop = max(stop, 0.12 if mm else 0.05); flash = max(flash, 0.07 if mm else 0.04)
	cam_sh(26 if mm else 8 * v)
	if v > 0.05:
		sfx("blast", min(1.5, 1.35 * v), rnd(0.95, 1.03), 0.05); sfx("boom2", min(1.4, 1.2 * v), 0.72, 0.1)

# ------------------------------------------------------------------ explosions, damage, wrecks
func boom(bx, by, pw, src, brl = false):
	var v = vol(bx, by); var mm = src != null and src.player; var vb = pw * (1.4 if mm else 1.2)
	fxl.explosion(bx, by, vb, 2, 150 * vb, 1.1, false)
	for i in int(ceil(7 * pw)):
		var an = rnd(TAU2); var s = rnd(60, 300) * pw
		part(2, bx, by, cos(an) * s, sin(an) * s, rnd(0.35, 0.85), rnd(10, 20) * pw, pick(["#ffb020", "#ff6a1a", "#ffe070", "#fff3c0"]))
	if v > 0:
		for i in int(ceil(10 * pw)):
			var an = rnd(TAU2); var s = rnd(160, 420) * pw
			part(1, bx, by, cos(an) * s, sin(an) * s, rnd(0.5, 1.1), rnd(2.5, 4.5), pick(["#ffd27a", "#ff8a2a", "#fff3c0"]))
	for i in int(ceil(6 * pw)): smoke(bx + rnd(-30, 30) * pw, by + rnd(-30, 30) * pw, true)
	debris(bx, by, int(8 * pw), "#333"); sparks(bx, by, 12)
	rings.append({"x": bx, "y": by, "t": 0.32, "m": 0.32, "R": 135 * vb, "c": "#ffb060"}); rings.append({"x": bx, "y": by, "t": 0.18, "m": 0.18, "R": 70 * vb, "c": "#fff3c0"})
	world.decal("scorch", bx, by, 60 * pw * 2.4, rnd(TAU2), 0.8)
	if v > 0:
		cam_sh((15 if mm else 12) * pw * v); sfx_boom(v * pw)
		if pw >= 0.7 and v > 0.6 and mm and t - stopT > 0.7:
			stopT = t; stop = max(stop, 0.05); flash = max(flash, 0.05)
		if pw >= 0.7 and v > 0.75 and t - slowT > 2:
			slowT = t; slow = 0.15; stop = max(stop, 0.03); flash = 0.06
	var rad = 125 * pw
	for c in cars:
		var dx = c.x - bx; var dy = c.y - by; var d = max(1, Vector2(dx, dy).length())
		if d < rad:
			var f = 1 - d / rad
			c.vx += dx / d * 330 * f * pw / c.m; c.vy += dy / d * 330 * f * pw / c.m; c.av += rnd(-5, 5) * f
			if c.alive:
				var mul = (0.0 if c.player else 0.2) if c == src else (0.6 if c.player else 1.0)
				hurt(c, 30 * pw * f * secK * (1.35 if brl else 1.0) * (0.5 if c.trait == "blast" else 1.0) * mul, src, zone_of(c, bx, by))
				if c.alive and not c.player and c.ign == null and f > 0.6 and c.hp < c.maxHp * 0.5:
					c.ign = rnd(0.5, 1.3); c.ignSrc = src
			elif not c.blown2 and f > 0.2 and c.cfuse == null:
				c.cfuse = rnd(0.25, 0.6); c.cSrc = src
	for p in props:
		if p.dead: continue
		var dx = p.x - bx; var dy = p.y - by; var d = max(1, Vector2(dx, dy).length())
		if d < rad:
			var f = 1 - d / rad
			p.vx += dx / d * 500 * f; p.vy += dy / d * 500 * f; p.av += rnd(-10, 10)
			if p.ty == "barrel" or p.ty == "pump":
				if p.fuse < 0:
					p.fuse = 0.22 + 0.5 * (d / rad) + rnd(0, 0.18); p.src = src
			elif p.ty == "crate": breakCrate(p)

func zone_of(c, px, py):
	var la = angN(atan2(py - c.y, px - c.x) - c.a); var aa = abs(la)
	if aa < 0.75: return 0
	if aa > 2.4: return 2
	return 1 if la > 0 else 3

func hurt(c, amt, src, z):
	if not c.alive or amt <= 0 or (c.player and over) or c.shield > 0: return
	if city and src and src.player and not c.player: amt *= 1.15
	if src and src.player and c != src and not c.player:
		c.dn += amt; c.hitT = t
	if src and src.player and src != c and amt > 3: src.turbo = min(src.tmax, src.turbo + amt * 0.02)
	c.hp -= amt; c.flash = 0.07; c.pop = max(c.pop, min(1, amt / 12.0))
	if src and src != c: c.lastHit = src
	if src and src.player: c.lhT = t
	if c.player and src and not src.player and amt > 5:
		rev = src; revT = t
	if z >= 0:
		c.dent[z] = min(1, c.dent[z] + amt / 50.0)
		if c.dent[z] >= 0.5:
			if c.pan == null: c.pan = [0, 0, 0, 0]
			if not c.pan[z]:
				c.pan[z] = 1; panelOff(c, z)
		if z == 0 and c.player and c.dent[0] > 0.55 and not c.engMsg and not demo:
			c.engMsg = true; say("Engine Damaged", 1, "bad", 2)
		if amt > 7:
			debris(c.x, c.y, min(6, int(amt / 5)), c.col, c.vx, c.vy)
			if randf() < amt / 45.0: loseWheel(c, z)
	if c.player and amt > 4: cam_sh(min(16, amt * 0.9))
	if c.hp <= 0: wreck(c)

func panelOff(c, z):
	var ca = cos(c.a); var sa = sin(c.a); var of = [[c.l * 0.42, 0], [0, c.w * 0.5], [-c.l * 0.42, 0], [0, -c.w * 0.5]][z]
	var px = c.x + ca * of[0] - sa * of[1]; var py = c.y + sa * of[0] + ca * of[1]; var dx = px - c.x; var dy = py - c.y; var dl = max(1, Vector2(dx, dy).length())
	for k in 2: part(3, px, py, c.vx * 0.6 + dx / dl * rnd(120, 240) + rnd(-60, 60), c.vy * 0.6 + dy / dl * rnd(120, 240) + rnd(-60, 60), rnd(1.6, 2.4), rnd(11, 16), c.col)
	sparks(px, py, 6)
	if c.player and not demo: pop(c.x, c.y - 40, "ARMOR PANEL GONE", "#ff8a5a", true)

func loseWheel(c, z):
	var cand = []
	for i in [[0, 1], [1, 3], [2, 3], [0, 2]][z]:
		if c.wh[i]: cand.append(i)
	if cand.empty(): return
	c.wh[pick(cand)] = 0
	part(4, c.x, c.y, c.vx + rnd(-160, 160), c.vy + rnd(-160, 160), 2.5, 6, "#111")
	if c.player and not demo: say("Wheel Gone", 1, "bad", 2)

func bounty(c):
	if c.civ: return [20, 3]
	if c.cop: return [90, 10] if c.get("big") else [50, 6]
	if city: return [50, 6]
	var pm = G.R.WORLDS[o.get("world", 0)].pm
	return [round(600 * (o.tier + 1) * pm) if pm > 1 else 600 * (o.tier + 1), 40 + 20 * o.tier]

func wreck(c):
	c.alive = false; c.hp = 0; c.burn = 4; c.tb = 0; c.pop = 1; c.av += rnd(-7, 7); c.ign = null; dead.append(c)
	var k = c.lastHit
	boom(c.x, c.y, 0.95, k)
	chainTick(c, k)
	if demo: return
	if c.player and not city:
		c.after = 1.8; slow = 1.8
	if c.civ:
		if k and k.player and not c.keep:
			var bb = bounty(c); var bv = round(bb[0] * (dimin("wreck") if city else 1.0))
			stop = max(stop, 0.04); kc += bv; kx += bb[1]
			pop(c.x, c.y - 34, "+" + fmt(bv) + "  +" + str(bb[1]) + " XP", "#8fdc6a", true)
			if city and not c.junk:
				cvk += 1
				if cvk % 3 == 0: heat = min(5, heat + 1)
				heatT = 0.0
		return
	if k and k.player and not c.player:
		kills += 1; gr.append(c.drv); k.turbo = k.tmax; td = {"c": c, "t": 0.42}; slow = 1.1
		var bb = bounty(c); var b = round(bb[0] * tdMult(c, k))
		kc += b; stop = max(stop, 0.07); kx += bb[1]
		pop(c.x, c.y + 52, "WRECKED " + c.cname.to_upper() + ("  +" + fmt(b) if b else "") + "  +" + str(bb[1]) + " XP", "#ffd84a")
		if c.drv == o.get("bounty", -9):
			bountyHit = 1; pop(c.x, c.y + 78, "BOUNTY  +" + fmt(o.bountyCash), "#8fdc6a")
		sfx("cash", 0.55, rnd(0.95, 1.05), 0.1)
	elif not c.player: pop(c.x, c.y - 34, c.cname.to_upper() + " WRECKED", "#fff")

func tdMult(c, k):
	var mm = 1.0; var lab = "Takedown"
	if t - c.wallT < 0.35:
		mm *= 1.5; lab = "Wall Takedown"
	if k and not k.alive and k.player:
		mm *= 2; lab = "Aftertouch Takedown"
	if rev and c == rev and t - revT < 15:
		mm *= 1.5; lab = "Revenge"; rev = null
	chN = chN + 1 if t - chT < 7 else 1; chT = t
	if chN > 1:
		mm *= 1 + 0.5 * min(4, chN - 1)
		lab = ["", "", "Double", "Triple", "Quad", "Mega"][min(5, chN)] + (" Takedown" if lab == "Takedown" else " " + lab)
	say(lab, 1, "good", 3)
	if chN > 1: pop(me.x, me.y - 70, "CHAIN x%.1f" % (1 + 0.5 * min(4, chN - 1)), "#ff8a2a")
	return mm

func chainTick(c, k):
	if demo or not k or not k.player: return
	if t - chR > 2.2: chRN = 0
	chR = t; chRN += 1
	if chRN >= 2:
		var n = chRN; var v = round(100 * min(5, n) * (o.tier + 1) * dimin("chain") / 10.0) * 10
		cash += v; cg("Chain Reactions", v); pop(c.x, c.y - 64, "CHAIN REACTION ×%d" % n, "#ff8a2a"); pop(c.x, c.y - 40, "+" + fmt(v), "#8fdc6a", true)

func chainUpdate(dt):
	var n = 0
	for c in cars:
		if c.alive and c.ign != null:
			c.ign -= dt
			if randf() < dt * 30: flame(c.x + rnd(-10, 10), c.y + rnd(-10, 10))
			if c.ign <= 0:
				c.ign = null; c.lastHit = c.ignSrc if c.ignSrc else c.lastHit; hurt(c, c.hp + 999, c.ignSrc, -1)
		elif not c.alive and c.cfuse != null and not c.blown2:
			c.cfuse -= dt
			if randf() < dt * 24: flame(c.x + rnd(-8, 8), c.y + rnd(-8, 8))
			if c.cfuse <= 0 and n < 2:
				n += 1; c.cfuse = null; c.blown2 = true; c.burn = 5; c.av += rnd(-9, 9); c.vx += rnd(-60, 60); c.vy += rnd(-60, 60)
				boom(c.x, c.y, 1.05, c.cSrc)
				if c.cSrc and c.cSrc.player and not demo:
					var v = round(60 * (o.tier + 1) * dimin("chain") / 10.0) * 10
					cash += v; cg("Chain Reactions", v); pop(c.x, c.y - 36, "BOOM +" + fmt(v), "#ffb020", true)

func collide(A, B):
	if A.air > 0 or B.air > 0: return
	var dx0 = B.x - A.x; var dy0 = B.y - A.y
	if dx0 * dx0 + dy0 * dy0 > pow(A.l + B.l, 2): return
	var cA = cos(A.a); var sA = sin(A.a); var cB = cos(B.a); var sB = sin(B.a); var best = 0.0; var nx = 0.0; var ny = 0.0; var px = 0.0; var py = 0.0
	for i in A.cir:
		for j in B.cir:
			var ax = A.x + cA * A.l * i; var ay = A.y + sA * A.l * i; var dx = B.x + cB * B.l * j - ax; var dy = B.y + sB * B.l * j - ay
			var d = Vector2(dx, dy).length()
			if d == 0: d = 1
			var ov = A.r + B.r - d
			if ov > best:
				best = ov; nx = dx / d; ny = dy / d; px = ax + nx * A.r; py = ay + ny * A.r
	if best <= 0: return
	var mA = A.m * (1.0 if A.alive else 1.5); var mB = B.m * (1.0 if B.alive else 1.5); var tot = mA + mB
	A.x -= nx * best * mB / tot; A.y -= ny * best * mB / tot; B.x += nx * best * mA / tot; B.y += ny * best * mA / tot
	var vn = (B.vx - A.vx) * nx + (B.vy - A.vy) * ny
	if vn >= 0: return
	var j = -1.3 * vn / (1 / mA + 1 / mB)
	A.vx -= j * nx / mA; A.vy -= j * ny / mA; B.vx += j * nx / mB; B.vy += j * ny / mB
	A.av += ((px - A.x) * -j * ny - (py - A.y) * -j * nx) / (mA * 900); B.av += ((px - B.x) * j * ny - (py - B.y) * j * nx) / (mB * 900)
	var imp = -vn
	if imp > 70 and t > 6.4:
		var base = (imp - 70) * 0.04; var zA = zone_of(A, px, py); var zB = zone_of(B, px, py)
		var dA = base * min(2.5, mB / mA); var dB = base * min(2.5, mA / mB)
		if zA == 0:
			dA *= 0.6 * (1 - 0.2 * A.spk); dB *= (1 + 0.35 * A.spk) * (1.5 if A.trait == "ram" else 1.0)
		if zB == 0:
			dB *= 0.6 * (1 - 0.2 * B.spk); dA *= (1 + 0.35 * B.spk) * (1.5 if B.trait == "ram" else 1.0)
		sparks(px, py, 10)
		var v = vol(px, py)
		if v > 0.1: sfx_crash(v * clamp(imp / 350.0, 0.3, 1))
		if v > 0.5 and imp > 260: slow = max(slow, 0.12)
		dB *= _rk(A, B); dA *= _rk(B, A)
		for pair in [[A, B], [B, A]]:
			var P0 = pair[0]; var Q = pair[1]
			if P0.player and not Q.player and imp > 360 and Q.alive:
				Q.air = 0.42; Q.airT = 0.42; Q.av += rnd(-9, 9)
				Q.vx += nx * (1 if P0 == A else -1) * 120; Q.vy += ny * (1 if P0 == A else -1) * 120
				pop(Q.x, Q.y - 40, pick(["LAUNCHED!", "YEET!", "AIRMAIL!", "BYE!"]), "#7fe8ff", true); stop = max(stop, 0.06); cam_sh(10)
		if (A.player or B.player) and imp > 280: stop = max(stop, 0.035)
		hurt(A, dA, B, zA); hurt(B, dB, A, zB)
	elif imp > 12: sparks(px, py, 2)

func _rk(P0, Q):
	if P0.player and not Q.player: return 1 + min(1.5, pow(Vector2(P0.vx, P0.vy).length() / 300.0, 2)) * (1.3 if P0.tbOn else 1.0)
	return 1.0

# web carProps(): cars against loose props
func carProps(c):
	var ca = cos(c.a); var sa = sin(c.a)
	for p in near_props(c):
		if p.dead: continue
		var qx = p.x - c.x; var qy = p.y - c.y
		if qx * qx + qy * qy > pow(c.l + p.r, 2): continue
		for s in c.cir:
			var ax = c.x + ca * c.l * s; var ay = c.y + sa * c.l * s; var ex = p.x - ax; var ey = p.y - ay; var d = Vector2(ex, ey).length()
			if d == 0: d = 1
			var ov = c.r + p.r - d
			if ov <= 0: continue
			var nx = ex / d; var ny = ey / d
			p.x += nx * ov; p.y += ny * ov
			var vn = (p.vx - c.vx) * nx + (p.vy - c.vy) * ny
			if vn >= 0: continue
			var j = -1.4 * vn / (1 / c.m + 1 / p.m)
			p.vx += j * nx / p.m; p.vy += j * ny / p.m; c.vx -= j * nx / c.m; c.vy -= j * ny / c.m; p.av += rnd(-9, 9)
			var imp = -vn
			if p.ty == "hyd" and imp > 30:
				p.dead = true; cr.geys.append({"x": p.x, "y": p.y, "t": 7.0}); sparks(p.x, p.y, 8)
				if vol(p.x, p.y) > 0.1: sfx_wall(0.6)
				if c.player: pop(p.x, p.y - 30, "SPLASH!", "#7fc8ff", true)
			elif p.ty == "bench" and imp > 150: breakCrate(p)
			elif (p.ty == "crate" and imp > 140) or (p.ty == "fence" and imp > 40):
				breakCrate(p)
				if c.alive and p.ty == "crate": hurt(c, 1.5, null, -1)
			elif ((p.ty == "barrel" and imp > 60) or (p.ty == "pump" and imp > 200)) and p.fuse < 0:
				p.fuse = 0.02; p.src = c
			elif imp > 120 and vol(p.x, p.y) > 0.3: sfx_crash(0.3)

func breakCrate(p):
	if p.dead: return
	p.dead = true
	if city and not demo:
		var q = p.duplicate(); q.x = p.ox if p.ox != null else p.x; q.y = p.oy if p.oy != null else p.y
		q.vx = 0.0; q.vy = 0.0; q.av = 0.0; q.fuse = -1.0; q.hp = 2; q.dead = false; q.src = null
		resp.append({"p": q, "t": t + rnd(20, 30)})
	debris(p.x, p.y, 7, "#a9793f", p.vx, p.vy)
	if vol(p.x, p.y) > 0.2: sfx("wood", 0.45 * 0.6, rnd(0.9, 1.15), 0.12)
	if randf() < 0.3 and not demo: pk.append({"x": p.x, "y": p.y, "ty": "cash", "rt": 0.0, "once": 1, "v": 100 * (o.tier + 1)})

# web take(): pickups
func take(c, p):
	p.rt = 1e9 if p.get("once", 0) else 11.0
	var mm = c.player and not demo; var s = ""
	if p.ty == "part":
		if mm:
			scrap += 1; pop(p.x, p.y - 30, "+1 SCRAP PART", "#ffb020"); sfx("pick", 0.6, rnd(0.95, 1.08), 0.08)
			for i in 8: part(2, p.x, p.y, rnd(-120, 120), rnd(-120, 120), 0.4, 5, "#ffd23f")
		return
	if p.ty == "cash":
		if mm:
			var v = round(p.v) * (2 if c.trait == "luck" else 1)
			cash += v; cg("Cash Pickups", v); s = "+" + fmt(v); sfx("cash", 0.55, rnd(0.95, 1.05), 0.1)
	elif p.ty == "box":
		var nn = 0
		for q in cars: nn += 1
		var pr = 0.5 if not c.player else standings().find(c) / float(max(1, nn - 1))
		var kk = pick(["rk", "rk", "shield", "turbo", "turbo", "ammo", "fix"] if pr > 0.6 else (["mine", "mine", "turbo", "fix", "ammo"] if pr < 0.25 else ["rk", "mine", "shield", "turbo", "fix", "ammo"]))
		if kk == "rk":
			c.rk += 1; s = "+1 ROCKET"
		elif kk == "mine":
			c.mines += 2; s = "+2 MINES"
		elif kk == "shield":
			c.shield = 5; s = "SHIELD"
		elif kk == "turbo":
			c.turbo = c.tmax; s = "TURBO FULL"
		elif kk == "ammo":
			if c.player:
				c.hot = 7; s = "HOT ROUNDS"
			else:
				c.ammo += 80; s = "+80 AMMO"
		else:
			c.hp = min(c.maxHp, c.hp + c.maxHp * 0.2); s = "REPAIR"
	elif p.ty == "fix":
		c.hp = min(c.maxHp, c.hp + c.maxHp * 0.3); c.wh = [1, 1, 1, 1]; c.flat = [0, 0, 0, 0]
		for i in 4: c.dent[i] *= 0.4
		s = "REPAIR"
	elif p.ty == "ammo":
		if c.player:
			c.hot = 7; s = "HOT ROUNDS"
		else:
			c.ammo += 60; s = "+60 AMMO"
	else:
		c.turbo = c.tmax; s = "TURBO FULL"
	if mm and s != "":
		pop(p.x, p.y - 24, s, "#8fdc6a" if p.ty == "cash" else "#fff", true)
		if p.ty != "cash": sfx("pick", 0.6, rnd(0.95, 1.08), 0.08)

# web trainUpdate()
func trainUpdate(dt):
	var rl = T.rail
	if train == null: train = {"t": 9.0, "ph": 0, "s": -rl.S, "dir": 1}
	var Q = train; Q.t -= dt
	if Q.ph == 0 and Q.t <= 0:
		Q.ph = 1; Q.t = 3.0
		if vol(rl.p.x, rl.p.y) > 0.05: sfx("xbell", 0.9 * vol(rl.p.x, rl.p.y), 1, 1)
	elif Q.ph == 1 and Q.t <= 0:
		Q.ph = 2; var st = min(rl.S + 700, 1900); Q.s = -st; Q.dir = 1 if randf() < 0.5 else -1
		if Q.dir < 0: Q.s = st
		if vol(rl.p.x, rl.p.y) > 0.05: sfx("train", 1.1 * vol(rl.p.x, rl.p.y), 1, 1)
	elif Q.ph == 2:
		Q.s += Q.dir * 620 * dt
		if abs(Q.s) > rl.S + 760:
			Q.ph = 0; Q.t = rnd(18, 28)
		var ux = cos(rl.a); var uy = sin(rl.a)
		for c in cars:
			if not c.alive or c.air > 0: continue
			var dx = c.x - rl.p.x; var dy = c.y - rl.p.y; var u = dx * ux + dy * uy; var v = -dx * uy + dy * ux
			if abs(v) < 24 + c.r and u > Q.s - 360 - c.r and u < Q.s + 360 + c.r and u > rl.lc[0] - 90 and u < rl.lc[1] + 90 and c.trT < t:
				c.trT = t + 0.6; var sg = 1 if v >= 0 else -1
				c.vx = ux * Q.dir * 520 - uy * sg * 260; c.vy = uy * Q.dir * 520 + ux * sg * 260; c.av += rnd(-6, 6)
				hurt(c, c.maxHp * 0.35, null, 1 if v >= 0 else 3); sparks(c.x, c.y, 14)
				if vol(c.x, c.y) > 0.1: sfx_crash(1)
				if c.player: say("Hit By A Train", 1.2, "bad", 2)

func dmgNums():
	for c in cars:
		if not c.dn or t - c.dnT < 0.22: continue
		var n = c.dn; c.dn = 0; c.dnT = t
		if n < 0.15: continue
		pop(c.x + rnd(-12, 12), c.y - c.l * 0.5 - 30, "-" + ("%.1f" % n if n < 1 else str(int(round(n)))), "#ff8a5a" if n > 12 else ("#ff8a2a" if n > 8 else "#ffe58a"), true)

# ------------------------------------------------------------------ race flow
func prog(c): return (c.lap - (0 if c.started else 1) - (1 if c.back else 0)) * T.N + c.seg + c.t

func standings():
	var rest = []
	for c in cars:
		if not c.fin and c.alive: rest.append(c)
	rest.sort_custom(self, "_by_prog")
	var out = fin.duplicate() + rest
	var dd = dead.duplicate(); dd.invert()
	for c in dd:
		if not c.fin: out.append(c)
	return out
func _by_prog(x, y): return prog(x) > prog(y)

func end(kind, delay, text):
	over = delay; endKind = kind
	say(text, delay, "bad" if kind == "wreck" else "good", 5)

func on_lap(c):
	if c.lap >= laps and not c.fin:
		c.fin = t; fin.append(c)
	if c.player and not demo and not c.fin:
		say("Final Lap" if c.lap == laps - 1 else "Lap %d" % (c.lap + 1), 1.2, "good" if c.lap == laps - 1 else "", 2)
		sfx("tick", 0.75, 1, 0.2)

func say(s, d = 1.4, cls = "", prio = 1):
	if msg_t > 0 and prio < msg_p: return
	msg = s; msg_cls = cls; msg_t = d * 0.8; msg_p = prio

func hlAdd(px, py, c, k):
	if hl.size() > 24: hl.pop_front()
	hl.append({"x": px, "y": py, "c": c, "t": 0.11, "k": k})

func pop(px, py, s, c, small = false):
	for q in pops:
		if abs(q.x - px) < 130 and abs(q.y - py) < 18: py -= 22
	pops.append({"x": px, "y": py, "s": s, "c": c, "t": 0.9 if small else 1.3, "m": small})
	if pops.size() > 3: pops.pop_front()

# ------------------------------------------------------------------ effects and sound helpers
func part(ty, px, py, pvx, pvy, l, s, c): fxl.part(ty, px, py, pvx, pvy, l, s, c)
func sparks(px, py, n, svx = 0.0, svy = 0.0):
	for i in n:
		var an = rnd(TAU2); var v = rnd(80, 320)
		part(0, px, py, cos(an) * v + svx * 0.3, sin(an) * v + svy * 0.3, rnd(0.15, 0.4), 2, pick(["#ffe9a0", "#ffb347", "#fff"]))
func smoke(px, py, dark):
	part(1, px + rnd(-4, 4), py + rnd(-4, 4), rnd(-18, 18), rnd(-18, 18) - 10, rnd(0.6, 1.3), rnd(6, 11), "#1c1c1c" if dark else "#8a8a8a")
func flame(px, py, fvx = 0.0, fvy = 0.0, blue = false):
	part(2, px + rnd(-4, 4), py + rnd(-4, 4), fvx + rnd(-25, 25), fvy + rnd(-25, 25), rnd(0.2, 0.5), rnd(6, 12), pick(["#9fd8ff", "#ffffff", "#ffb020", "#5aa8ff"] if blue else ["#ffb020", "#ff6a1a", "#ffe070"]))
func debris(px, py, n, c, dvx = 0.0, dvy = 0.0):
	for i in n:
		var an = rnd(TAU2); var v = rnd(60, 320)
		part(3, px, py, cos(an) * v + dvx * 0.5, sin(an) * v + dvy * 0.5, rnd(0.8, 1.8), rnd(3, 8), c)
func skid(a0, b0): world.skid(a0, b0)
func atl_draw(ci, name, p, w, ang = 0.0, al = 1.0): G.atl_draw(ci, name, p, w, ang, al)

func vol(px, py):
	if demo: return 0.0
	return clamp(1 - Vector2(px - cam_x, py - cam_y).length() / 900.0, 0, 1)
func sfx(name, v = 1.0, rate = 1.0, gap = 0.05):
	if demo: return
	G.pfx(name, v, rate, gap)
func sfx_boom(v):
	sfx(("boom1" if randf() < 0.5 else "boom2") if v > 0.75 else "boom3", min(1.4, v * 1.25), rnd(0.9, 1.1), 0.08)
func sfx_crash(v):
	sfx("crash4" if v > 0.85 else ("crash3" if v > 0.6 else ("crash2" if v > 0.35 else "crash1")), min(1.3, 0.5 + v * 0.8), rnd(0.9, 1.1), 0.07)
func sfx_wall(v): sfx("wall", min(1.2, 0.4 + v * 0.75), rnd(0.9, 1.1), 0.1)
