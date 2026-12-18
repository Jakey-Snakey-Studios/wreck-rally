extends Node2D
# Scrap City pedestrians: faithful port of the web game's pedsUpdate / pedsDraw / perim (index.html).
# setup(R, C) once; step(dt) each frame (web pedsUpdate); refresh() each frame to redraw (web pedsDraw).
# Drawn in world coordinates (child of the Race node, which applies the camera).

const PEDC = ["#e3261b", "#2f7bff", "#3fae4a", "#f2c230", "#e85fa8", "#e8e2d4", "#8e44d9", "#ff8a1a", "#2a2a2a", "#5fb8d8"]
const SKIN = ["#f1c9a5", "#d9a37a", "#a86f4a", "#6b4329", "#e8b48a"]
const HAIR = ["#2a1a10", "#5a3a1a", "#c9a12a", "#1a1a1a", "#8a2a1a", "#d8d2c4"]
const SHADOW = Color(0, 0, 0, 0x44 / 255.0)    # web '#0004'
const FEET = Color("#2a2a30")
const DIZZY = Color("#ffd84a")
const DODGE_POPS = ["HEY!", "WHOA!", "YIKES", "!!"]
const HIT_POPS = ["OOF!", "OUCH", "BONK", "HEY!"]

var R = null
var pedB = []          # web T.pedB (block dicts with x y w h)
var peds = []          # web R.peds
var _unit = PoolVector2Array()   # unit circle, reused for every ellipse/arc

func setup(race, C):
	R = race
	pedB = C.get("pedB", []) if typeof(C) == TYPE_DICTIONARY else []
	peds = []
	_unit = PoolVector2Array()
	for i in 14:
		var an = TAU * i / 14.0
		_unit.append(Vector2(cos(an), sin(an)))

func _rnd(a, b = null):
	if b == null: return randf() * a
	return a + randf() * (b - a)

func _pick(arr): return arr[randi() % arr.size()]

func _tv(key):
	# read a flag from R.T whether it is a Dictionary or an Object (Track)
	if R.T == null: return false
	if typeof(R.T) == TYPE_DICTIONARY: return bool(R.T.get(key, false))
	var v = R.T.get(key)
	return bool(v) if v != null else false

func _vol(px, py):
	if R.has_method("vol"): return R.vol(px, py)
	return clamp(1 - Vector2(px - R.cam_x, py - R.cam_y).length() / 900.0, 0, 1)

# The web's spawn rule: in the first 2 s of the run peds may spawn on any ped block within 1,400;
# afterwards only on blocks farther than 500 (so they don't pop in on screen).
func spawn_ok(d2):
	return d2 < 1400 * 1400 and (R.t < 2 or d2 > 500 * 500)

# web perim(b,o,t): point on a block's perimeter inset by o, at distance t; returns [x, y, angle]
static func perim(b, o, t):
	var w = b.w - 2 * o; var h = b.h - 2 * o; var P = 2 * (w + h)
	t = fmod(fmod(t, P) + P, P)
	if t < w: return [b.x + o + t, b.y + o, 0.0]
	t -= w
	if t < h: return [b.x + b.w - o, b.y + o + t, PI / 2]
	t -= h
	if t < w: return [b.x + b.w - o - t, b.y + b.h - o, PI]
	t -= w
	return [b.x + o, b.y + b.h - o - t, -PI / 2]

# ------------------------------------------------------------------ web pedsUpdate
func step(dt):
	var m = R.me
	if m == null: return
	var keep = []
	for p in peds:
		if (p.x - m.x) * (p.x - m.x) + (p.y - m.y) * (p.y - m.y) < 1600 * 1600 and not (p["free"] and p.tm <= 0):
			keep.append(p)
	peds = keep

	var want = 18 if _tv("rain") else (24 if _tv("night") else 38)
	var nf = 0
	for p in peds:
		if not p["free"]: nf += 1
	if nf < want:
		var near = []
		for b in pedB:
			var dx = b.x + b.w / 2.0 - m.x; var dy = b.y + b.h / 2.0 - m.y
			if spawn_ok(dx * dx + dy * dy): near.append(b)
		var k = 0
		while k < 4 and near.size() > 0 and peds.size() < want:
			var b = _pick(near)
			var t = _rnd(2 * (b.w + b.h - 60))
			var o = _rnd(10, 20)
			var q = perim(b, o, t)
			peds.append({"b": b, "t": t, "o": o, "dir": 1 if randf() < 0.5 else -1, "spd": _rnd(26, 48),
				"x": q[0], "y": q[1], "a": q[2], "ox": 0.0, "oy": 0.0, "vx": 0.0, "vy": 0.0, "st": 0, "tm": 0.0,
				"ph": _rnd(TAU), "col": Color(_pick(PEDC)), "sk": Color(_pick(SKIN)), "hr": Color(_pick(HAIR)),
				"spin": 0.0, "free": false})
			k += 1

	for p in peds:
		if p["free"]:
			p.x += p.vx * dt; p.y += p.vy * dt
			p.vx *= exp(-0.6 * dt); p.vy *= exp(-0.6 * dt)
			p.ph += dt * 12; p.tm -= dt
			continue
		p.tm -= dt
		if p.st == 0:
			p.t += p.dir * p.spd * dt
			p.ph += dt * p.spd * 0.25
			p.ox *= exp(-1.6 * dt); p.oy *= exp(-1.6 * dt)
			for c in (R.moving if R.get("city") else R.cars):   # only moving cars can scare or hit a ped
				if not c.alive: continue
				if abs(c.vx) < 1e-9 and abs(c.vy) < 1e-9: continue   # a still car can neither scare nor hit anyone
				var dx = p.x - c.x; var dy = p.y - c.y; var d2 = dx * dx + dy * dy
				var sp = Vector2(c.vx, c.vy).length()
				if d2 > 150 * 150 or sp < 60: continue
				if dx * c.vx + dy * c.vy > 0:
					var s = 1 if (c.vx * dy - c.vy * dx) > 0 else -1
					p.vx = -c.vy / sp * s * 190; p.vy = c.vx / sp * s * 190
					p.st = 1; p.tm = 0.45
					if randf() < 0.3 and _vol(p.x, p.y) > 0.3:
						R.pop(p.x, p.y - 18, _pick(DODGE_POPS), "#fff", true)
					break
		else:
			p.ox += p.vx * dt; p.oy += p.vy * dt
			var fr = 3 if p.st == 2 else 5
			p.vx *= exp(-fr * dt); p.vy *= exp(-fr * dt)
			p.spin *= exp(-3 * dt); p.a += p.spin * dt
			if p.tm <= 0: p.st = 0
		var q = perim(p.b, p.o, p.t)
		p.x = q[0] + p.ox; p.y = q[1] + p.oy
		if p.st == 0: p.a = q[2] + (PI if p.dir < 0 else 0.0)
		if p.st != 2:
			for c in (R.moving if R.get("city") else R.cars):   # only moving cars can scare or hit a ped
				if not c.alive: continue
				var sp = Vector2(c.vx, c.vy).length()
				if sp < 70: continue
				var dx = p.x - c.x; var dy = p.y - c.y
				var ca = cos(c.a); var sa = sin(c.a)
				var fw = dx * ca + dy * sa; var sd = -dx * sa + dy * ca
				if abs(fw) < c.l * 0.55 + 4 and abs(sd) < c.w * 0.5 + 4:
					p.st = 2; p.tm = 2.8
					p.vx = c.vx * 0.9 + _rnd(-60, 60); p.vy = c.vy * 0.9 + _rnd(-60, 60)
					p.spin = _rnd(-14, 14)
					var v = _vol(p.x, p.y)
					# web smp('wood', v*.5, rnd(1.2,1.5)); smp scales gain by .6, SGAP.wood = .12
					if v > 0.1: R.sfx("wood", v * 0.5 * 0.6, _rnd(1.2, 1.5), 0.12)
					R.pop(p.x, p.y - 20, _pick(HIT_POPS), "#ffd84a", true)
					if c.player:
						R.pedK += 1
						if R.pedK % 5 == 0 and R.heat < 5:
							R.heat += 1
							if R.get("heatT") != null: R.heatT = 0.0
					break

# ------------------------------------------------------------------ web pedsDraw
func refresh():
	update()

func _ell(cx, cy, rx, ry, col):
	var pts = PoolVector2Array()
	pts.resize(_unit.size())
	for i in _unit.size():
		pts[i] = Vector2(cx + _unit[i].x * rx, cy + _unit[i].y * ry)
	draw_colored_polygon(pts, col)

func _xf(pos, rot, s):
	var t = Transform2D(rot, pos)
	t.x *= s; t.y *= s
	return t

func _draw():
	if R == null or peds.empty(): return
	var z = max(0.05, R.cam_z)
	var vw = 640.0 / z / 2 + 90; var vh = 480.0 / z / 2 + 90   # web vis(): W/z/2+90, H/z/2+90
	for p in peds:
		if abs(p.x - R.cam_x) >= vw or abs(p.y - R.cam_y) >= vh: continue
		var base = _xf(Vector2(p.x, p.y), 0.0, 1.35)
		if p.st == 2 and p.tm < 2.1:
			draw_set_transform_matrix(base * _xf(Vector2.ZERO, p.a, 1.0))
			_ell(2, 2, 10, 5, SHADOW)
			_ell(0, 0, 9, 4.5, p.col)
			_ell(9, 0, 3.4, 3.4, p.sk)
			_ell(10, 0, 2.4, 2.4, p.hr)
			if p.tm < 1.4:
				draw_set_transform_matrix(base)
				for k in 3:
					var an = R.t * 5 + k * 2.1
					_ell(cos(an) * 9, -12 + sin(an) * 3, 2, 2, DIZZY)
		else:
			var air = 1.4 if p.st == 2 else 1.0
			draw_set_transform_matrix(base * _xf(Vector2.ZERO, p.a, air))
			var sw = sin(p.ph) * (5 if p.st == 1 else 3)
			_ell(1.5, 1.5, 4.5, 7, SHADOW)
			draw_rect(Rect2(sw - 3, -3.5, 4, 2.4), FEET)
			draw_rect(Rect2(-sw - 3, 1.1, 4, 2.4), FEET)
			_ell(0, 0, 3.8, 6.2, p.col)
			_ell(-sw * 0.4 + 1, -6.6, 1.6, 1.6, p.sk)
			_ell(sw * 0.4 + 1, 6.6, 1.6, 1.6, p.sk)
			_ell(0.5, 0, 3, 3, p.sk)
			_ell(-0.6, 0, 2.6, 2.6, p.hr)
	draw_set_transform_matrix(Transform2D.IDENTITY)
