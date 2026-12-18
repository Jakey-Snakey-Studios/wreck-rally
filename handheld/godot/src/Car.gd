extends Node2D
# One car, field for field the web game's mkCar() object. Physics is stepCar(), wall(), locate() and landCar().
# Drawing follows drawCar()'s sprite path: shadow, body, hit flash, damage darkening, missing/flat wheels,
# dent scratches, brake lights and muzzle flashes.

var R; var G
# --- web mkCar fields ---
var x = 0.0; var y = 0.0; var vx = 0.0; var vy = 0.0; var a = 0.0; var av = 0.0
var steer = 0.0; var thr = 0.0; var tb = 0
var dent = [0.0, 0.0, 0.0, 0.0]; var wh = [1, 1, 1, 1]; var dj = []
var flat = null; var pan = null
var alive = true; var lap = 0; var cp = 0; var seg = 0; var t = 0.0; var d2 = 0.0; var nx = 0.0; var ny = 0.0
var started = 0; var back = 0; var fin = 0.0; var ft = 0.0; var mt = 0.0; var mt2 = 0.0; var mt3 = 0.0
var oil = 0.0; var flash = 0.0; var lastHit = null; var lhT = -9.0; var burn = 0.0
var ammo = 0.0; var mines = 0; var rk = 0; var turbo = 0.0; var tmax = 1.0; var spk = 0
var rb = 1.0; var gd = 2.0; var gs = 1; var drv = -1; var kick = 0.0; var roll = 0.0; var pop = 0.0; var brk = false; var wo = 0.0
var spT = ""; var spN = 0.0; var spCD = 0.0; var spMax = 0.0; var flT = 0.0; var stall = 0.0; var sty = ""
var drift = 0.0; var dboost = 0.0; var dlv = 0; var slip = 0.0; var shield = 0.0; var trait = ""; var nm = 0.0; var hot = 0.0
var dmgA = 0.0; var cir = [-0.26, 0.26]
var hp = 100.0; var maxHp = 100.0; var m = 1.0; var r = 10.0; var l = 42.0; var w = 23.0
var spd = 330.0; var acc = 260.0; var grip = 7.0; var turn = 2.7
var cname = ""; var col = "#888888"; var player = false; var ai = {}
var air = 0.0; var airT = 0.0; var tbOn = 0; var ign = null; var ignSrc = null; var cfuse = null; var cSrc = null; var blown2 = false
var after = 0.0; var wallT = -9.0; var trT = -9.0; var padT = -9.0; var aoeCD = null; var bw = null; var _tg = null
var shN = 0; var spinV = 0.0; var mfl = 0.0; var dn = 0.0; var dnT = 0.0; var hitT = -9.0; var engMsg = false
var pThr = 0.0; var up = null; var skA = 0.0; var sk = null; var stRv = 0; var rkAT = 0.0; var afT = -9.0
var slug = ""; var spr = {}; var synced = false
# city (web mkCiv / parked / cop / gang fields)
var civ = false; var parked = false; var junk = false; var spot = null; var keep = false; var racer = false; var cop = false; var gang = false
var ci = -1; var surf = 0; var susp = 0; var pOR = false; var goal = null; var rig = false; var gz = 0
# --- nodes ---
var shadow: Sprite; var root: Node2D; var body: Sprite; var flashS: Sprite; var darkS: Sprite; var over: Node2D; var addS: Node2D

func setup(race, o):
	R = race; G = race.G
	for k in o: set(k, o[k])
	for i in 10: dj.append(R.rnd(0.35, 1.0))
	if hp <= 0: hp = maxHp
	m = l * w / 1000.0; r = w * 0.56
	spr = G.car_sprites[slug]
	if spr.has("l") and abs(l - spr.l) > 0.01:   # web drSprite(): the picture is sized by the car's own length (buses, trucks)
		var k = l / spr.l; var ws = []
		for q in spr.wheels: ws.append([q[0] * k, q[1] * k])
		spr = {"l": l, "w": spr.w * k, "h": spr.h * k, "mx": spr.mx * k, "wheels": ws, "wr": spr.wr * k}
	var tex = load("res://assets/cars/%s_%s.png" % [slug, col.substr(1).to_lower()])
	var flat_mat = ShaderMaterial.new(); flat_mat.shader = preload("res://shaders/flat.shader")
	var sc = Vector2(spr.w / tex.get_width(), spr.h / tex.get_height())
	shadow = Sprite.new(); shadow.texture = tex; shadow.scale = sc; shadow.material = flat_mat
	shadow.position = Vector2(4, 5); shadow.modulate.a = 0.42
	add_child(shadow)
	root = Node2D.new(); add_child(root)
	body = Sprite.new(); body.texture = tex; body.scale = sc; root.add_child(body)
	var add_mat = CanvasItemMaterial.new(); add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flashS = Sprite.new(); flashS.texture = tex; flashS.scale = sc; flashS.material = add_mat; flashS.visible = false; root.add_child(flashS)
	darkS = Sprite.new(); darkS.texture = tex; darkS.scale = sc; darkS.material = flat_mat; darkS.visible = false; root.add_child(darkS)
	over = Node2D.new(); over.connect("draw", self, "_draw_over"); root.add_child(over)
	addS = Node2D.new(); addS.material = add_mat; addS.connect("draw", self, "_draw_add"); root.add_child(addS)

func pos(): return Vector2(x, y)

# A parked car that nothing has touched sits still: its step would change nothing, so the race skips it (city
# performance; the web steps all of them). It wakes as soon as it is pushed, hit or set on fire.
func resting():
	return parked and alive and air <= 0 and vx == 0 and vy == 0 and av == 0 and flash <= 0 and kick < 0.01 and pop < 0.01 and ign == null and oil <= 0

# ------------------------------------------------------------------ web stepCar()
func step(dt):
	var T = R.T; var ca = cos(a); var sa = sin(a)
	var vf = vx * ca + vy * sa; var vr = -vx * sa + vy * ca; var th = thr; var st = steer; var gr = grip * T.grip; var maxS = spd * rb
	ft -= dt; mt -= dt; mt2 -= dt; mt3 -= dt; hot -= dt; flash -= dt; kick *= exp(-18 * dt); pop *= exp(-10 * dt); brk = th < 0 and vf > 15
	roll += (clamp(st * vf / 380.0, -1, 1) - roll) * min(1, dt * 8); wo += vf * dt * 0.15
	if air > 0:
		air -= dt; x += vx * dt; y += vy * dt; steer *= 0.9; brk = false
		if T.city: T.wall(self)
		if air <= 0: _land()
		return
	if not alive:
		th = 0; st = 0; gr = 5.0; vf *= exp(-2.2 * dt)
		if player and after > 0:
			after -= dt
			var s2 = R.inp_steer()
			vx += -sa * s2 * 480 * dt; vy += ca * s2 * 480 * dt
			gr = 0.6; vf *= exp(1.7 * dt)
	shield -= dt
	var hbB = player and alive and R.inp_hb() and vf > 70
	var hb = hbB or (player and alive and th < 0 and abs(st) > 0.35 and vf > 130)
	if hb:
		if not hbB: th = 0
		vf *= exp(-(0.22 if hbB else 0.45) * dt)
	var miss = 4 - wh[0] - wh[1] - wh[2] - wh[3]; maxS *= 1 - 0.12 * miss
	var flN = 0
	if flat != null: flN = flat[0] + flat[1] + flat[2] + flat[3]
	if flN:
		maxS *= 1 - 0.06 * flN; gr *= 1 - 0.1 * flN
	var ed = (dent[0] - 0.55) / 0.45 if dent[0] > 0.55 else 0.0
	if ed: maxS *= 1 - 0.2 * ed
	if hp < maxHp * 0.25: maxS *= 0.9
	if T.city and not civ: maxS *= 0.72
	if T.city and alive:
		var su = T.surf(x, y)
		if su and not surf and player and abs(vf) > 120:
			R.cam_sh(2.2); pop = max(pop, 0.5)
		surf = su
		if _ramp_check(abs(vf)): return
		if pOR: su = 0
		if su == 1: maxS *= 0.9 + 0.03 * susp
		elif su == 2:
			maxS *= 0.78 + 0.06 * susp; gr *= 0.72 + 0.08 * susp
	var off = not T.arena and d2 > T.hw * T.hw and not T.in_sc(pos())
	if not T.arena and alive:
		_pad_check()
		if T.ramps.size() and _ramp_check(abs(vf)): return
	if off:
		maxS *= 0.62; gr *= 0.6
	if oil > 0:
		oil -= dt; gr *= 0.1
	if hb: gr *= 0.3 if hbB else 0.38
	var boost = 0
	if tb and turbo > 0 and th > 0 and alive:
		if not tbOn and player and not R.demo:
			R.sfx("boost", 0.7, 1, 0.3); R.cam_sh(6); R.cam_z *= 0.95; R.flash = max(R.flash, 0.05)
		turbo -= dt; boost = 1; maxS *= 1.55 if trait == "turbo" else 1.38
	tbOn = boost
	if dboost > 0 and alive:
		dboost -= dt; maxS *= 1.14 + 0.06 * (dlv if dlv else 1)
		if not boost: boost = 2
	if slip > 0.4: maxS *= 1.2 if trait == "slip" else 1.1
	if th > 0: vf += acc * (1.9 if boost else 1.0) * th * (1 - vf / maxS) * dt
	elif th < 0:
		if vf > 15: vf -= acc * 2.4 * dt
		else: vf -= acc * 0.7 * max(0, 1 + vf / (maxS * 0.4)) * dt
	else: vf *= exp(-0.7 * dt)
	if off and vf > maxS: vf *= exp(-1.5 * dt)
	vr *= exp(-gr * dt)
	if player and alive and not R.demo:
		if (abs(vr) > 50 and vf > 110) or (hbB and abs(st) > 0.3 and vf > 100):
			var pl = _dl(drift)
			drift += dt * (1.6 if trait == "drift" else 1.0)
			turbo = min(tmax, turbo + dt * 0.3)
			var nl = _dl(drift)
			if nl > pl: R.sfx("tick", 0.4, 0.9 + nl * 0.15, 0.1)
		else:
			var lv = _dl(drift)
			if lv:
				dboost = [0, 0.7, 1.15, 1.7][lv]; dlv = lv
				R.pop(x, y - 34, ["", "MINI BOOST", "SUPER BOOST", "ULTRA BOOST"][lv], ["", "#7fd0ff", "#ffb020", "#c86bff"][lv], true)
				R.sfx("boost", 0.7, 1, 0.3); R.cam_sh(2 + lv)
			drift = 0.0
	vx = ca * vf - sa * vr; vy = sa * vf + ca * vr
	var sf = clamp(vf / 150.0, -1, 1) * (1 - 0.3 * clamp(abs(vf) / 650.0, 0, 1))
	av = clamp(av, -9, 9) * exp(-3.2 * dt)
	var fl_turn = 0.0
	if flat != null: fl_turn = (flat[1] + flat[3] - flat[0] - flat[2]) * 0.3
	a += (st * turn + (wh[0] - wh[1]) * 0.35 + fl_turn) * sf * dt + av * dt
	x += vx * dt; y += vy * dt
	var ps = seg
	locate(false)
	if not T.arena and d2 > pow(T.lim - r, 2): locate(true)
	_wall()
	if T.city: T.wall(self)
	if alive and not T.arena:
		var N = T.N; var q = int(seg * 4 / N)
		if q == cp + 1: cp = q
		if ps > N * 0.75 and seg < N * 0.25 and N - ps + seg < 14:
			if back: back = 0
			elif not started: started = 1
			elif cp == 3:
				lap += 1; cp = 0; R.on_lap(self)
		elif ps < N * 0.25 and seg > N * 0.75 and N - seg + ps < 14: back = 1
	for o in R.oil:
		if pow(x - o.x, 2) + pow(y - o.y, 2) < o.r * o.r: oil = 0.7
	# effects
	var sp = abs(vf); var fx = x + ca * l * 0.3; var fy = y + sa * l * 0.3
	if boost:
		var blue = boost == 1
		R.flame(x - ca * l * 0.5, y - sa * l * 0.5, -ca * 120, -sa * 120, blue)
		R.flame(x - ca * l * 0.55, y - sa * l * 0.55, -ca * 200, -sa * 200, blue)
		if player and boost == 1:
			R.flame(x - ca * l * 0.7, y - sa * l * 0.7, -ca * 320 + vx * 0.3, -sa * 320 + vy * 0.3, blue)
			if randf() < 0.5: R.part(1, x - ca * l * 0.8, y - sa * l * 0.8, -ca * 60, -sa * 60, 0.5, 9, "#9a9a9a")
		if boost == 1 and trait == "fire" and randf() < dt * 9: R.fires.append({"x": x - ca * l * 0.7, "y": y - sa * l * 0.7, "t": 1.8, "own": self})
	if drift > 0.55 and randf() < dt * (30 + drift * 14):
		var s2 = 1 if randf() < 0.5 else -1
		R.part(0, x - ca * l * 0.3 - sa * w * 0.42 * s2, y - sa * l * 0.3 + ca * w * 0.42 * s2, -vx * 0.2 + R.rnd(-60, 60), -vy * 0.2 + R.rnd(-60, 60), 0.3, 2.5, "#c86bff" if drift > 2.1 else ("#ffb020" if drift > 1.2 else "#7fd0ff"))
	if alive and dent[0] > 0.55 and randf() < dt * 14 * (dent[0] - 0.4): R.smoke(x + ca * l * 0.4, y + sa * l * 0.4, true)
	if flat != null and alive and sp > 80 and flN and randf() < dt * 18: R.sparks(x - ca * l * 0.3, y - sa * l * 0.3, 1)
	if alive:
		var h = hp / maxHp
		if h < 0.5 and randf() < dt * (22 if h < 0.25 else 9): R.smoke(fx, fy, h < 0.25)
		if h < 0.2 and randf() < dt * 14: R.flame(fx, fy)
		if miss and sp > 80 and randf() < dt * 25: R.sparks(x, y, 1)
	else:
		if burn > 0:
			burn -= dt
			if randf() < dt * 10: R.flame(x + R.rnd(-8, 8), y + R.rnd(-8, 8))
		if randf() < dt * (6 if burn > 0 else 1): R.smoke(x, y, true)
	if off and sp > 90 and randf() < dt * 18: R.part(1, x - ca * l * 0.4, y - sa * l * 0.4, R.rnd(-20, 20), R.rnd(-20, 20), 0.5, 7, T.th.spk[0])
	var skid = alive and (abs(vr) > 75 or (th < 0 and vf > 120) or (th > 0 and vf > 5 and vf < 70))
	var rx = x - ca * l * 0.3; var ry = y - sa * l * 0.3; var wx = -sa * w * 0.42; var wy = ca * w * 0.42
	if skid and sk != null: R.skid(sk, [rx - wx, ry - wy, rx + wx, ry + wy])
	if player:
		var ta = 0.0
		if alive: ta = clamp((abs(vr) - 60) / 220.0, 0, 1) + (0.45 if th < 0 and vf > 140 else 0.0)
		skA += (min(1, ta) - skA) * min(1, dt * 10)
	sk = [rx - wx, ry - wy, rx + wx, ry + wy] if skid else null
	var tl = up.t if up != null else 0
	if skid and randf() < dt * 22 * (1 + tl * 0.6):
		R.part(1, rx + R.rnd(-tl * 2, tl * 2), ry + R.rnd(-tl * 2, tl * 2), R.rnd(-12, 12) - vx * 0.05, R.rnd(-12, 12) - vy * 0.05, 0.45 + tl * 0.12, 5 + tl * 1.8, "#e8e8e8" if tl >= 3 else "#cfcfcf")
	if up != null and alive and (up.get("x", 0) or up.e >= 2):
		if pThr > 0 and th <= 0 and vf > 180 and randf() < 0.35 + 0.15 * up.get("x", 0):
			var k = -l * 0.55
			for s in [-1, 1]: R.flame(x + ca * k - sa * w * 0.3 * s, y + sa * k + ca * w * 0.3 * s, -ca * 160, -sa * 160, false)
		pThr = th

func _dl(d):
	if d > 2.1: return 3
	if d > 1.2: return 2
	if d > 0.55: return 1
	return 0

# web locate(): nearest centreline segment in a window (or half the loop when full)
func locate(full):
	var T = R.T; var P = T.P; var N = T.N; var wn = N >> 1 if full else 9
	var best = 1e18; var bi = seg; var bt = 0.0; var bx = 0.0; var by = 0.0
	for k in range(-wn, wn + 1):
		var i = ((seg + k) % N + N) % N
		var pa = P[i]; var pb = P[(i + 1) % N]; var dx = pb.x - pa.x; var dy = pb.y - pa.y
		var ll = dx * dx + dy * dy
		var tt = clamp(((x - pa.x) * dx + (y - pa.y) * dy) / (ll if ll else 1.0), 0, 1)
		var px = pa.x + dx * tt; var py = pa.y + dy * tt; var dd = pow(x - px, 2) + pow(y - py, 2)
		if dd < best:
			best = dd; bi = i; bt = tt; bx = px; by = py
	seg = bi; t = bt; d2 = best; nx = bx; ny = by

# web wall()
func _wall():
	var T = R.T; var d = sqrt(d2); var lm = T.lim - r * 0.8
	if d <= lm or d < 1 or T.in_sc(pos()): return
	var ux = (x - nx) / d; var uy = (y - ny) / d
	x -= ux * (d - lm); y -= uy * (d - lm)
	var vn = vx * ux + vy * uy
	if vn > 0:
		vx -= 1.35 * vn * ux; vy -= 1.35 * vn * uy; vx *= 0.97; vy *= 0.97
		var ca = cos(a); var sa = sin(a); var fw = 1 if vx * ca + vy * sa >= 0 else -1; var rx = ca * l * 0.5 * fw; var ry = sa * l * 0.5 * fw
		av += clamp((rx * -uy * vn - ry * -ux * vn) / 2500.0, -3, 3)
		var px = x + ux * r; var py = y + uy * r
		if vn > 130 and lastHit != null and lastHit.player and self != lastHit and R.t - lhT < 1.8:
			wallT = R.t; R.hurt(self, (vn - 90) * 0.05, lastHit, -1)
		if vn > 90:
			R.hurt(self, (vn - 90) * 0.036 * (0.5 if trait == "wall" else 1.0), null, R.zone_of(self, px, py))
			R.sparks(px, py, 8)
			var v = R.vol(x, y)
			if v > 0.1: R.sfx_wall(v * clamp(vn / 300.0, 0.3, 1))
		elif vn > 6 and randf() < 0.5: R.sparks(px, py, 1)

# web padCheck()
func _pad_check():
	if padT > R.t: return
	for p in R.T.pads:
		if pow(x - p[0].x, 2) + pow(y - p[0].y, 2) < 34 * 34 and abs(R.angN(a - p[1])) < 1.3:
			dboost = max(dboost, 0.9); dlv = max(dlv if dlv else 1, 2); padT = R.t + 0.6
			if player and not R.demo:
				R.pop(x, y - 36, "BOOST", "#2fd0ff", true); R.sfx("boost", 0.7, 1, 0.3); R.cam_sh(3)
			break

# web rampCheck()
func _ramp_check(sp):
	if air > 0 or sp < 150: return false
	for rp in R.T.ramps:
		if pow(x - rp[0].x, 2) + pow(y - rp[0].y, 2) > 40 * 40: continue
		if abs(R.angN(atan2(vy, vx) - rp[1])) > 0.65: continue
		var v = sp; var at = clamp(sp / 360.0, 0.45, 1.25) * (1.5 if rp.size() > 2 and rp[2] else 1.0)
		if rp.size() > 3 and rp[3]:
			v = max(sp, 430); at = (R.T.L.river.h + 150) / v
		if player: R.jumpR = rp
		vx = cos(rp[1]) * v; vy = sin(rp[1]) * v; a = rp[1]; air = at; airT = at; av = 0
		if player and R.vol(x, y) > 0.1: R.sfx("jump", 0.55, R.rnd(0.95, 1.08), 0.3)
		return true
	return false

# web landCar()
func _land():
	var wet = R.T.city and R.T.wet(x, y)
	for k in 10: R.part(2 if wet else 1, x + R.rnd(-14, 14), y + R.rnd(-14, 14), R.rnd(-60, 60), R.rnd(-60, 60), 0.5, 8 if wet else 6, "#bfe6ff" if wet else "#a9a29a")
	if wet:
		vx *= 0.1; vy *= 0.1; R.hurt(self, maxHp * 3, null, 0)
		if player: R.say("Sleeping With The Fishes", 1.4, "bad", 2)
		return
	if player:
		R.cam_sh(6)
		var tt = airT; var pay = round(tt * 320 * R.dimin("jump") / 10.0) * 10
		R.cash += pay; R.cg("Stunt Jumps", pay); R.stunts += 1
		R.pop(x, y - 40, ("MEGA JUMP" if tt > 1.1 else "STUNT JUMP") + "  +" + R.fmt(pay), "#7fd0ff")
		R.sfx("cash", 0.55, R.rnd(0.95, 1.05), 0.1)
	vx *= 0.9; vy *= 0.9; R.sparks(x, y, 6)

# ------------------------------------------------------------------ drawing (drawCar sprite path)
func sync():
	position = Vector2(x, y); rotation = a
	var hz = 0.0
	if air > 0: hz = sin(PI * (1 - air / airT))
	scale = Vector2.ONE * (1 + 0.45 * hz)
	root.position = Vector2(-kick * 2.5, 0); root.scale = Vector2(1 + pop * 0.1, 1 - pop * 0.07)
	var fl = flash > 0 and alive
	flashS.visible = fl
	var dmg = 0.82 if not alive else (1 - hp / maxHp) * 0.5
	darkS.visible = dmg > 0.05; darkS.modulate.a = dmg
	over.update(); addS.update()

func _draw_over():
	var sw = spr.w; var sh = spr.h; var L = l / 2.0; var Wd = w / 2.0
	var miss = 4 - wh[0] - wh[1] - wh[2] - wh[3]
	if spr.wheels.size() >= 4 and (flat != null or miss > 0):
		for i in 4:
			var gone = not wh[i]; var fl = flat != null and flat[i]
			if not gone and not fl: continue
			var fr = i < 2; var sd = 1 if i % 2 else -1
			var cand = []
			for q in spr.wheels:
				if (q[0] > 0) == fr: cand.append(q)
			if cand.empty(): continue
			var q = cand[0]
			for c in cand:
				if sd * (c[1] - q[1]) < 0: q = c
			var rr = spr.wr; var ww = spr.wr * 0.7
			if gone:
				_ellipse(over, Vector2(q[0], q[1]), rr * 1.05, ww * 0.75, Color("#0d0b0a"))
				over.draw_circle(Vector2(q[0], q[1]), ww * 0.35, Color("#5a5f66"))
			else:
				over.draw_rect(Rect2(q[0] - rr * 0.8, q[1] - 1.2, rr * 1.6, 2.4), Color(1, 0.54, 0.16, 0.85))
	if alive:
		var ZP = [Vector2(L * 0.72, 0), Vector2(0, Wd * 0.5), Vector2(-L * 0.75, 0), Vector2(0, -Wd * 0.5)]
		for z in 4:
			if dent[z] > 0.25:
				for k in 2:
					var o = ZP[z] + Vector2((dj[z + k] - 0.65) * 16, (dj[z + k + 3] - 0.65) * 9)
					over.draw_polyline(PoolVector2Array([o + Vector2(-5, -3), o + Vector2(0, 1), o + Vector2(4, -2), o + Vector2(7, 3)]), Color(0, 0, 0, 0.67), 1.3)

func _draw_add():
	if not alive: return
	var sw = spr.w; var sh = spr.h; var Wd = w / 2.0
	if brk: _ellipse(addS, Vector2(-sw * 0.47, 0), 5, sh * 0.34, Color(1, 0.16, 0.08, 0.5))
	if ft > 0.045:
		var yy = (1.3 if up != null and up.get("g", 0) >= 2 else 0.0) * gs; var xx = spr.mx + 4
		R.atl_draw(addS, "muz", Vector2(xx + 13, yy), 34 if hot > 0 else 28, PI / 2 + R.rnd(-0.15, 0.15))
		R.atl_draw(addS, "muz2", Vector2(xx + 3, yy), 18, R.rnd(0, TAU))

func _ellipse(ci, c, rx, ry, colr):
	if rx < 0.3 or ry < 0.3: return
	var pts = PoolVector2Array()
	for i in 16: pts.append(c + Vector2(cos(i / 16.0 * TAU) * rx, sin(i / 16.0 * TAU) * ry))
	ci.draw_colored_polygon(pts, colr)
