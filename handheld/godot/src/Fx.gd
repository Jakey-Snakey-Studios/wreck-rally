extends Node2D
# Effects drawn above the cars, in the web render() order:
# name tags and hp strips, bullets (additive), blast waves, rockets, particles, explosions, flames (additive), rings, drift arc.
# The layer above the lights (train, enemy hp bars, pops) is drawn by draw_over(), called from Lights.gd.

var R
var parts = []     # web R.parts: {t, x, y, vx, vy, l, m, s, c, r, vr}
var fx = []        # web R.fx (mkFx)
var flip_tex: Texture
var glow_tex: ImageTexture
var add_mat: CanvasItemMaterial
var L = {}         # draw layers
var fnt_tag; var fnt_drift
const FXC = [[0.1, "#ffffff"], [0.26, "#fff2a8"], [0.45, "#ffb020"], [0.62, "#f0541a"], [0.8, "#8a1f10"], [2.0, "#2b2523"]]
var cols = {}

func _ready():
	flip_tex = load("res://assets/fx/explflip.png")
	glow_tex = make_glow()
	add_mat = CanvasItemMaterial.new(); add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for n in ["tags", "bul", "blastN", "blastA", "rk", "parts", "fx", "flame", "rings", "drift"]:
		var c = Node2D.new(); c.name = n
		if n in ["bul", "blastA", "flame"]: c.material = add_mat
		c.connect("draw", self, "_d_" + n, [c])
		add_child(c); L[n] = c
	fnt_tag = R.G.font("body", 13)
	fnt_drift = R.G.font("body", 11)

# web glowSpr(): a 64px radial gradient, colour at the centre, colour+77 at .4, transparent at the edge. Tinted with modulate.
static func make_glow():
	var im = Image.new(); im.create(64, 64, false, Image.FORMAT_RGBA8); im.lock()
	for y in 64:
		for x in 64:
			var d = Vector2(x + 0.5 - 32, y + 0.5 - 32).length() / 32.0
			var a = 0.0
			if d < 0.4: a = lerp(1.0, 0x77 / 255.0, d / 0.4)
			elif d < 1.0: a = lerp(0x77 / 255.0, 0.0, (d - 0.4) / 0.6)
			im.set_pixel(x, y, Color(1, 1, 1, a))
	im.unlock()
	var t = ImageTexture.new(); t.create_from_image(im, Texture.FLAG_FILTER)
	return t

func col(s):
	if not cols.has(s): cols[s] = Color(s)
	return cols[s]
func ca(s, a):
	var c = col(s); return Color(c.r, c.g, c.b, c.a * a)

# web part()
func part(t, x, y, vx, vy, l, s, c):
	if parts.size() < 320: parts.append({"t": t, "x": x, "y": y, "vx": vx, "vy": vy, "l": l, "m": l, "s": s, "c": c, "r": randf() * TAU, "vr": R.rnd(-9, 9)})

# web mkFx() plus the fb/fbS/d/nl fields the callers set
func explosion(x, y, pw, fb, fbS, d, nl):
	var b = []
	for i in 10: b.append({"a": R.rnd(TAU), "r": R.rnd(8, 50) * pw, "s": R.rnd(13, 26) * pw, "dl": R.rnd(0, 0.28)})
	b.append({"a": 0.0, "r": 0.0, "s": 32 * pw, "dl": 0.0})
	fx.append({"x": x, "y": y, "t": 0.0, "d": d, "b": b, "pw": pw, "fb": fb, "fbS": fbS, "nl": nl,
		"sub": [{"dl": 0.0, "s": 1.3, "ox": 0.0, "oy": 0.0}, {"dl": 0.12, "s": 0.7, "ox": R.rnd(-34, 34), "oy": R.rnd(-34, 34)}, {"dl": 0.24, "s": 0.55, "ox": R.rnd(-40, 40), "oy": R.rnd(-40, 40)}]})

# the particle push from blastGo()
func blast_push(x, y, RR):
	for p in parts:
		var dx = p.x - x; var dy = p.y - y; var d2 = dx * dx + dy * dy
		if d2 > RR * RR: continue
		var d = max(0.001, sqrt(d2)); var k = 1 - d / RR
		p.vx += dx / d * 520 * k; p.vy += dy / d * 520 * k
		if p.t >= 3:
			p.l = max(p.l, 0.6); p.vr += R.rnd(-14, 14)

# web update(): particles and explosions
func step(dt):
	var keep = []
	for p in parts:
		p.l -= dt; p.x += p.vx * dt; p.y += p.vy * dt
		if p.t >= 3:
			var f = exp(-2.4 * dt); p.vx *= f; p.vy *= f; p.r += p.vr * dt; p.vr *= f
			if p.c == "#333" and p.l > p.m * 0.45 and randf() < dt * 24: R.flame(p.x, p.y)
			if p.l <= 0 and (p.t == 4 or p.s < 4 or randf() < 0.15): R.world.stamp([Vector2(p.x, p.y), p.r, p.s, p.c, p.t == 4])
		elif p.t == 1:
			p.vx *= 0.98; p.vy *= 0.98
		if p.l > 0: keep.append(p)
	parts = keep
	var fk = []
	for e in fx:
		e.t += dt
		if e.t < e.d: fk.append(e)
	fx = fk

func refresh():
	for n in L.values(): n.update()

func _vis(x, y):
	return abs(x - R.cam_x) < 320 / R.cam_z + 90 and abs(y - R.cam_y) < 240 / R.cam_z + 90

func _text_c(ci, f, p, s, c):
	var w = f.get_string_size(s).x
	ci.draw_string(f, Vector2(p.x - w / 2, p.y + f.get_ascent() / 2 - 1), s, c)

# ---------------------------------------------------------------- name tags and hp strips (drawn with the cars)
func _d_tags(ci):
	var o = R.o; var me = R.me
	if R.demo: return
	for c in R.cars:
		if not c.alive or c.player or not _vis(c.x, c.y): continue
		var b = c.drv == o.get("bounty", -2)
		var hate = c.ai and c.ai.get("hate", 0)
		var d2 = pow(c.x - me.x, 2) + pow(c.y - me.y, 2)
		if b or hate or d2 < 260 * 260:
			var s = ("BOUNTY · " if b else ("GRUDGE · " if hate else "")) + c.cname
			_text_c(ci, fnt_tag, Vector2(c.x, c.y - c.l * 0.5 - 22), s, col("#ffd84a") if b else (col("#ff7a6a") if hate else Color(1, 1, 1, 0.8)))
		ci.draw_rect(Rect2(c.x - 18, c.y - c.l * 0.5 - 14, 36, 4), Color(0, 0, 0, 0.6))
		ci.draw_rect(Rect2(c.x - 18, c.y - c.l * 0.5 - 14, 36 * clamp(c.hp / c.maxHp, 0, 1), 4), col("#e3261b"))
	for c in R.cars:
		if c.alive and c.shield > 0 and _vis(c.x, c.y):
			ci.draw_arc(Vector2(c.x, c.y), c.l * 0.75, 0, TAU, 32, Color(0.5, 0.82, 1, 0.5 + 0.4 * sin(R.t * 12)), 3.0)

# ---------------------------------------------------------------- bullets (lighter)
func _d_bul(ci):
	for ps in [0, 1]:
		for b in R.bul:
			var w = b.w * (1.25 if b.own.player else 1.0)
			var c = Color(1, 1, 1) if ps else (col("#ff3a2a") if b.hot else (col(b.col) if b.col != "" else (col("#ffae20") if b.own.player else col("#ff4a2a"))))
			c.a = 1.0 if ps else 0.5
			var k = (0.018 if ps else 0.04) * (1.5 if b.own.player else 1.0) * min(1, 0.35 + b.age * 9)
			_tline(ci, Vector2(b.x, b.y), Vector2(b.x - b.vx * k, b.y - b.vy * k), c, (2.6 if ps else 8.0) * w)
	for b in R.bul:
		var w = b.w * 11
		var gc = col(b.col if b.col != "" else "#ffd27a") if b.own.player else col("#ff7a4a")
		gc.a = 0.9
		ci.draw_texture_rect(glow_tex, Rect2(b.x - w, b.y - w, w * 2, w * 2), false, gc)

# ---------------------------------------------------------------- drawBlast(): the charge glow and the shock wave
func _d_blastN(ci):
	for w in R.blw:
		var k = w.t / w.T
		if k >= 1 or not _vis(w.x, w.y): continue
		var e = 1 - pow(1 - k, 3); var r = w.R * e; var r2 = max(0, r - 26 - 30 * (1 - k))
		_ring(ci, Vector2(w.x, w.y), r2, r, Color(20 / 255.0, 16 / 255.0, 12 / 255.0, (1 - k) * 0.55))

func _d_blastA(ci):
	for c in R.cars:
		var b = c.bw
		if b == null or not _vis(c.x, c.y): continue
		var u = min(1, b.t / b.T); var r = b.R * (1 - u) * 0.55 + c.l * 0.6; var p = Vector2(c.x, c.y)
		ci.draw_arc(p, r, 0, TAU, 48, Color(0.5, 0.91, 1, 0.25 + 0.6 * u), 3 + 5 * u)
		ci.draw_arc(p, r * 0.55 + 6, 0, TAU, 40, Color(1, 1, 1, 0.5 * u), 2.0)
		var gr = c.l * (1 + 1.2 * u)
		ci.draw_texture_rect(glow_tex, Rect2(p.x - gr, p.y - gr, gr * 2, gr * 2), false, Color(220 / 255.0, 250 / 255.0, 1, 0.35 + 0.55 * u))
	for w in R.blw:
		var k = w.t / w.T
		if k >= 1 or not _vis(w.x, w.y): continue
		var r = w.R * (1 - pow(1 - k, 3)); var p = Vector2(w.x, w.y)
		ci.draw_arc(p, r, 0, TAU, 64, Color(0.9, 0.98, 1, 1 - k), 14 * (1 - k) + 2)
		ci.draw_arc(p, max(1, r - 10), 0, TAU, 64, Color(0.5, 0.91, 1, (1 - k) * 0.6), 30 * (1 - k) + 4)

# thick lines become polygons in Godot: draw short ones relative to their start so city-scale coordinates triangulate
static func _tline(ci, a, b, c, w):
	ci.draw_set_transform(a, 0, Vector2.ONE)
	ci.draw_line(Vector2.ZERO, b - a, c, w)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

func _ring(ci, c, r0, r1, colr):
	if r1 <= 0 or r1 - r0 < 0.5: return
	var n = 48
	ci.draw_set_transform(c, 0, Vector2.ONE)   # local points: world-scale coordinates break triangulation
	var o = Vector2.ZERO
	for i in n:
		var u0 = Vector2(cos(i * TAU / n), sin(i * TAU / n)); var u1 = Vector2(cos((i + 1) * TAU / n), sin((i + 1) * TAU / n))
		if r0 < 0.5: ci.draw_colored_polygon(PoolVector2Array([o, u1 * r1, u0 * r1]), colr)
		else: ci.draw_colored_polygon(PoolVector2Array([u0 * r0, u1 * r0, u1 * r1, u0 * r1]), colr)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# ---------------------------------------------------------------- rockets
func _d_rk(ci):
	for r in R.rkt:
		ci.draw_set_transform(Vector2(r.x, r.y), r.a, Vector2.ONE)
		ci.draw_rect(Rect2(-11, -5, 23, 10), col("#140d0a")); ci.draw_rect(Rect2(-13, -7, 6, 14), col("#140d0a"))
		ci.draw_rect(Rect2(-9, -3, 18, 6), col("#e8e8e8"))
		ci.draw_colored_polygon(PoolVector2Array([Vector2(6, -3), Vector2(13, 0), Vector2(6, 3)]), col("#e3261b"))
		ci.draw_circle(Vector2(-14, 0), 5 + R.rnd(4), col("#ffb020")); ci.draw_circle(Vector2(-13, 0), 2.5, Color(1, 1, 1))
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# ---------------------------------------------------------------- particles (all but flames)
func _d_parts(ci):
	for p in parts:
		if p.t == 2 or not _vis(p.x, p.y): continue
		var f = clamp(p.l / p.m, 0, 1)
		if p.t == 0:
			_tline(ci, Vector2(p.x, p.y), Vector2(p.x - p.vx * 0.03, p.y - p.vy * 0.03), ca(p.c, f), 2.0)
		elif p.t == 1:
			var q = ceil(f * 5) / 5.0; var rr = p.s * (1 + (1 - q) * 2.2)
			if p.c == "#1c1c1c" or p.c == "#8a8a8a":
				R.G.atl_draw(ci, "smkd" if p.c == "#1c1c1c" else "smk", Vector2(p.x, p.y), rr * 2.8, p.r, q * 0.75)
			else:
				ci.draw_circle(Vector2(p.x, p.y), rr, ca(p.c, q * 0.5))
		elif p.t == 5:
			ci.draw_circle(Vector2(p.x, p.y), p.s * (1.2 - f * 0.6), ca(p.c, f))
		elif p.t == 4:
			ci.draw_circle(Vector2(p.x, p.y), 6, col("#111111"))
		else:
			ci.draw_set_transform(Vector2(p.x, p.y), p.r, Vector2.ONE)
			ci.draw_rect(Rect2(-p.s / 2, -p.s * 0.3, p.s, p.s * 0.6), ca(p.c, min(1, f * 2.5)))
			ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# ---------------------------------------------------------------- explosions: web drawFx() and drawFlip()
func _d_fx(ci):
	for e in fx:
		if not _vis(e.x, e.y): continue
		var k = e.t / e.d
		if e.fb:
			if k < 1:
				var i = min(35, int(k * 36)); var cs = flip_tex.get_width() / 6.0; var S = e.fbS
				var fa = 1 - (k - 0.6) / 0.4 if k > 0.6 else 1.0
				ci.draw_texture_rect_region(flip_tex, Rect2(e.x - S / 2, e.y - S / 2, S, S), Rect2((i % 6) * cs, (i / 6) * cs, cs, cs), Color(1, 1, 1, fa))
			if e.fb == 1: continue
		for q in e.sub:
			var kk = (k - q.dl) / (1 - q.dl)
			if kk <= 0 or kk >= 1: continue
			var nm = "x%d" % min(8, int(kk * 9)); var r = R.G.D.atlas[nm]; var sc = q.s * e.pw
			R.G.atl_draw(ci, nm, Vector2(e.x + q.ox * e.pw, e.y + q.oy * e.pw), r[2] * sc, 0.0, 1.0, r[3] * sc)

# ---------------------------------------------------------------- flames (lighter)
func _d_flame(ci):
	for p in parts:
		if p.t != 2 or not _vis(p.x, p.y): continue
		var f = clamp(p.l / p.m, 0, 1)
		ci.draw_circle(Vector2(p.x, p.y), p.s * (0.4 + f * 0.6), ca(p.c, f))

# ---------------------------------------------------------------- rings
func _d_rings(ci):
	for r in R.rings:
		var f = r.t / r.m
		ci.draw_arc(Vector2(r.x, r.y), r.R * (1 - f) + 8, 0, TAU, 40, ca(r.c if r.c != "" else "#ffffff", f), 6 * f + 1)

# ---------------------------------------------------------------- web driftDraw()
func _d_drift(ci):
	var m = R.me
	if R.demo or m == null or not m.alive or m.drift < 0.2: return
	var lv = 3 if m.drift > 2.1 else (2 if m.drift > 1.2 else (1 if m.drift > 0.55 else 0))
	var f = 1.0 if lv >= 3 else ((m.drift - 1.2) / 0.9 if lv == 2 else ((m.drift - 0.55) / 0.65 if lv == 1 else m.drift / 0.55))
	var cs = ["#9aa0a8", "#7fd0ff", "#ffb020", "#c86bff"]
	var p = Vector2(m.x, m.y)
	ci.draw_arc(p, m.l * 0.85, -PI * 0.8, -PI * 0.2, 24, Color(0, 0, 0, 0.53), 5.0)
	ci.draw_arc(p, m.l * 0.85, -PI * 0.8, -PI * 0.8 + PI * 0.6 * min(1, f), 24, col(cs[lv]), 5.0)
	if lv: _text_c(ci, fnt_drift, Vector2(m.x, m.y - m.l * 0.85 - 8), ["", "MINI", "SUPER", "ULTRA"][lv], col(cs[lv]))
