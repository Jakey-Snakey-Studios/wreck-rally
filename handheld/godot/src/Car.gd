extends Node2D
# One car. Driving model ported from the web game's stepCar(): forward/side velocity split,
# side grip, throttle curve, off-road drag, handbrake drift charging mini/super/ultra boosts, turbo.

var G; var R
var data = {}
var player = false
var cname = ""
var vel = Vector2()
var a = 0.0
var av = 0.0
var thr = 0.0
var steer = 0.0
var want_drift = false
var want_turbo = false
var want_fire = false
var spd = 330.0; var acc = 260.0; var grip = 7.0; var turn = 2.7
var hp = 100.0; var max_hp = 100.0
var l = 42.0; var w = 23.0; var r = 18.0
var alive = true
var dead_t = 0.0
var ghost = 0.0
var seg = 0; var side = 0.0
var lap = 0; var cp = 0; var started = false; var back = false
var fin = -1.0
var lap_t0 = 0.0; var best_lap = 0.0
var turbo = 1.5; var tmax = 3.0; var tb_on = false
var drift = 0.0; var dboost = 0.0; var dlv = 0
var rb = 1.0
var shoot_cd = 0.0; var shots = 0
var flash = 0.0
var off = false
var skid = false
var wrecks = 0; var kills = 0
var ai_lane = 0.0; var ai_aim = 0.7; var ai_think = 0.0; var ai_fire = 0.0
var last_hit_by = null
var body: Sprite; var shadow: Sprite; var muz: Sprite; var flame: Sprite

func setup(main, race, d, is_player):
	G = main; R = race; data = d; player = is_player; cname = d.name
	spd = d.spd; acc = d.acc; grip = d.grip; max_hp = d.hp; hp = max_hp
	l = d.l; w = d.w; r = l * 0.42
	var tex = load("res://assets/cars/%s.png" % d.slug)
	var sc = 1.0 / G.D.px
	shadow = Sprite.new(); shadow.texture = tex; shadow.scale = Vector2(sc, sc) * 1.04
	shadow.modulate = Color(0, 0, 0, 0.42); shadow.position = Vector2(4, 6)
	add_child(shadow)
	flame = R.track.atlas_sprite("x3", 0.45); flame.position = Vector2(-l * 0.62, 0); flame.rotation = PI; flame.visible = false
	add_child(flame)
	body = Sprite.new(); body.texture = tex; body.scale = Vector2(sc, sc)
	add_child(body)
	muz = R.track.atlas_sprite("muz", 0.42); muz.position = Vector2(l * 0.62, 0); muz.visible = false
	add_child(muz)

func step(dt):
	var T = R.track
	var ca = cos(a); var sa = sin(a)
	var vf = vel.x * ca + vel.y * sa
	var vr = -vel.x * sa + vel.y * ca
	var th = thr; var st = steer
	var gr = grip * T.grip
	var max_s = spd * rb
	flash -= dt; ghost -= dt
	if not alive:
		th = 0; st = 0; gr = 5.0
		vf *= exp(-2.2 * dt)
	var hb_b = player and alive and want_drift and vf > 70
	var hb = hb_b or (player and alive and th < 0 and abs(st) > 0.35 and vf > 130)
	if hb:
		if not hb_b: th = 0
		vf *= exp(-(0.22 if hb_b else 0.45) * dt)
	if hp < max_hp * 0.25: max_s *= 0.9
	off = abs(side) > T.hw
	if off:
		max_s *= 0.62; gr *= 0.6
	if hb: gr *= 0.3 if hb_b else 0.38
	var boost = 0
	if want_turbo and turbo > 0 and th > 0 and alive:
		if not tb_on and player:
			G.sfx("boost", -2.0)
			R.shake(6.0)
		turbo -= dt; boost = 1; max_s *= 1.38
	tb_on = boost == 1
	if dboost > 0 and alive:
		dboost -= dt; max_s *= 1.14 + 0.06 * dlv
		if boost == 0: boost = 2
	if th > 0: vf += acc * (1.9 if boost else 1.0) * th * (1.0 - vf / max_s) * dt
	elif th < 0:
		if vf > 15: vf -= acc * 2.4 * dt
		else: vf -= acc * 0.7 * max(0.0, 1.0 + vf / (max_s * 0.4)) * dt
	else: vf *= exp(-0.7 * dt)
	if off and vf > max_s: vf *= exp(-1.5 * dt)
	vr *= exp(-gr * dt)
	if player and alive and not R.demo:
		if (abs(vr) > 50 and vf > 110) or (hb_b and abs(st) > 0.3 and vf > 100):
			var pl = _dl(drift)
			drift += dt
			turbo = min(tmax, turbo + dt * 0.3)
			if _dl(drift) > pl: G.sfx("tick", -6.0, 0.9 + _dl(drift) * 0.15)
		else:
			var lv = _dl(drift)
			if lv > 0:
				dboost = [0, 0.7, 1.15, 1.7][lv]; dlv = lv
				R.popup(["", "Mini Boost", "Super Boost", "Ultra Boost"][lv], [Color(), Color("#7fd0ff"), Color("#ffb020"), Color("#c86bff")][lv])
				G.sfx("boost", -4.0)
				R.shake(2.0 + lv)
			drift = 0.0
	vel = Vector2(ca * vf - sa * vr, sa * vf + ca * vr)
	var sf = clamp(vf / 150.0, -1, 1) * (1.0 - 0.3 * clamp(abs(vf) / 650.0, 0, 1))
	av = clamp(av, -9, 9) * exp(-3.2 * dt)
	a += st * turn * sf * dt + av * dt
	position += vel * dt
	rotation = a
	_locate()
	_wall()
	skid = alive and (abs(vr) > 75 or (th < 0 and vf > 120) or (th > 0 and vf > 5 and vf < 70))
	flame.visible = boost > 0 and alive
	if flame.visible:
		flame.scale = Vector2(0.4, 0.4) * rand_range(0.8, 1.2)
		flame.modulate = Color(1, 1, 1) if boost == 1 else [Color(), Color("#7fd0ff"), Color("#ffb020"), Color("#c86bff")][dlv]
	shoot_cd -= dt
	muz.visible = shoot_cd > 0.05 and alive
	body.modulate = Color(1, 0.7, 0.6) if flash > 0 else (Color(1, 1, 1) if alive else Color(0.22, 0.2, 0.19))
	if ghost > 0 and alive: body.modulate.a = 0.45 if int(ghost * 12) % 2 == 0 else 0.9
	else: body.modulate.a = 1.0
	var h = hp / max_hp
	if alive and h < 0.5 and randf() < dt * (22 if h < 0.25 else 9): R.fx.smoke(position + Vector2(ca, sa) * l * 0.35, h < 0.25)
	if not alive and randf() < dt * 5: R.fx.smoke(position, true)
	if off and abs(vf) > 90 and randf() < dt * 18: R.fx.dust(position - Vector2(ca, sa) * l * 0.4, Color(T.th.spk[0]))

func _dl(d):
	if d > 2.1: return 3
	if d > 1.2: return 2
	if d > 0.55: return 1
	return 0

func _locate():
	var T = R.track
	var ps = seg
	var n = T.nearest(position, seg)
	if abs(n.d) > T.lim * 3: n = T.nearest(position, -1)
	seg = n.i; side = n.d
	if not alive: return
	var N = T.N
	var q = int(seg * 4 / N)
	if q == cp + 1: cp = q
	if ps > N * 0.75 and seg < N * 0.25 and N - ps + seg < 14:
		if back: back = false
		elif not started: started = true
		elif cp == 3:
			lap += 1; cp = 0
			R.on_lap(self)
	elif ps < N * 0.25 and seg > N * 0.75 and N - seg + ps < 14:
		back = true

func _wall():
	var T = R.track
	var m = T.lim - r * 0.6
	if abs(side) <= m: return
	var nrm = T.Nrm[seg] * sign(side)
	position -= nrm * (abs(side) - m)
	side = sign(side) * m
	var vn = vel.dot(nrm)
	if vn > 0:
		vel -= nrm * vn * 1.35
		vel *= 0.92
		if vn > 120:
			damage(vn * 0.035, null)
			R.fx.sparks(position + nrm * r, 4)
			if R.near_cam(position): G.sfx("wall", -4.0 if player else -12.0, rand_range(0.9, 1.1), 0.12)
			if player: R.shake(min(6.0, vn / 60.0))

func progress():
	if fin >= 0: return 1e9 - fin * 1000.0
	var p = lap * R.track.N + seg
	if not started: p -= R.track.N
	return p

func damage(n, by):
	if not alive or ghost > 0 or R.state != "race" and not R.demo: return
	hp -= n
	flash = 0.08
	if by != null: last_hit_by = by
	if hp <= 0: wreck()

func wreck():
	alive = false
	hp = 0
	dead_t = 2.6
	wrecks += 1
	if last_hit_by != null and last_hit_by != self: last_hit_by.kills += 1
	R.fx.explode(position, 1.25)
	if R.near_cam(position, 900): G.sfx("boom%d" % (1 + randi() % 2), 0.0 if player else -3.0)
	if player or (last_hit_by != null and last_hit_by.player):
		G.sfx("blast", -2.0)
		R.shake(12.0)
		if last_hit_by != null and last_hit_by.player and not player: R.popup("Wrecked " + cname, Color("#ff5a3a"))
	if player: R.popup("Wrecked", Color("#ff3b2b"))
	vel *= 0.3
	av = rand_range(-4, 4)

func respawn():
	var T = R.track
	var i = (seg - 3 + T.N) % T.N
	alive = true
	hp = max_hp
	ghost = 1.8
	position = T.P[i] + T.Nrm[i] * clamp(side, -T.hw * 0.5, T.hw * 0.5)
	a = T.tangent(i).angle()
	rotation = a
	vel = T.tangent(i) * 60.0
	av = 0
	last_hit_by = null

# Machine gun (web game GUNS[0]): rate .1, damage 1, speed 1100, spread .025. Player fires twin hood guns.
func try_fire():
	if not alive or shoot_cd > 0: return
	shoot_cd = 0.1
	shots += 1
	var dir = Vector2(cos(a), sin(a))
	var pn = Vector2(-dir.y, dir.x)
	var spread = 0.025 if player else 0.06
	if player:
		for s in [-1, 1]:
			R.fx.bullet(position + dir * l * 0.55 + pn * s * w * 0.22, dir.rotated(rand_range(-spread, spread)) * 1100.0 + vel, self, 1.0)
	else:
		R.fx.bullet(position + dir * l * 0.55, dir.rotated(rand_range(-spread, spread)) * 1100.0 + vel, self, 1.0)
	if player:
		if shots % 2 == 0: G.sfx("gat%d" % (1 + randi() % 3), -7.0, rand_range(0.95, 1.05))
		if shots % 3 == 0: R.shake(1.1)
	elif shots % 3 == 0 and R.near_cam(position, 520):
		G.sfx("gat%d" % (1 + randi() % 3), -16.0, rand_range(0.9, 1.0), 0.08)
