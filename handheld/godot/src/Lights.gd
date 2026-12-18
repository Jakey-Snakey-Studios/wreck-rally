extends Node2D
# The web render() light pass. Every frame it builds the light list LT and the headlight list CN.
# Night-type themes (th.amb) get a light map: the ambient colour plus white glows and headlight cones,
# drawn small (screen / 6, QL 2) and multiplied over the scene. Then coloured glows and cones are added on top.
# Above the lights it draws the train, enemy hp bars after a hit, and the floating score pops (draw_over).

var R
var LT = []; var CN = []
var vp: Viewport; var lm: Node2D; var lm_add: Node2D
var mul: Node2D; var glow: Node2D; var over: Node2D; var lamp: Node2D
var amb = null
var fnt_pop; var fnt_pop_s
const QL = 2
const Q = 6

func _ready():
	var th = R.G.D.themes[R.T.def.th]
	if th.has("amb"): amb = Color(th.amb)
	var add_mat = CanvasItemMaterial.new(); add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if amb != null:
		vp = Viewport.new(); vp.size = Vector2(ceil(640.0 / Q), ceil(480.0 / Q)); vp.usage = Viewport.USAGE_2D; vp.disable_3d = true
		vp.transparent_bg = false; vp.render_target_v_flip = true; vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
		add_child(vp)
		lm = Node2D.new(); lm.connect("draw", self, "_d_lm", [lm]); vp.add_child(lm)
		lm_add = Node2D.new(); lm_add.material = add_mat; lm_add.connect("draw", self, "_d_lm_add", [lm_add]); vp.add_child(lm_add)
		mul = Node2D.new(); var mm = CanvasItemMaterial.new(); mm.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL; mul.material = mm
		mul.connect("draw", self, "_d_mul", [mul]); add_child(mul)
	glow = Node2D.new(); glow.material = add_mat; glow.connect("draw", self, "_d_glow", [glow]); add_child(glow)
	over = Node2D.new(); over.connect("draw", self, "_d_over", [over])
	if R.city: R.call_deferred("add_child", over)   # pops go above drawCity() in the city render
	else: add_child(over)
	lamp = Node2D.new(); lamp.material = add_mat; lamp.connect("draw", self, "_d_lamp", [lamp]); add_child(lamp)
	fnt_pop = R.G.font("title", 16, 0); fnt_pop_s = R.G.font("title", 12, 0)

func _vis(x, y):
	return abs(x - R.cam_x) < 320 / R.cam_z + 90 and abs(y - R.cam_y) < 240 / R.cam_z + 90

func refresh():
	if R.city: amb = Color(R.T.th.amb)   # worldUpdate() eases the city's ambient between weather and districts
	_build()
	if vp:
		var z = R.cam_z
		vp.canvas_transform = Transform2D(Vector2(z / Q, 0), Vector2(0, z / Q), Vector2((320 - R.cam_x * z) / Q, (240 - R.cam_y * z) / Q))
		lm.update(); lm_add.update(); mul.update()
	glow.update(); over.update(); lamp.update()

func _build():
	var T = R.T; var fxl = R.fxl
	LT = []; CN = []
	var night = amb != null
	for c in R.cars:
		if not _vis(c.x, c.y): continue
		var ca = cos(c.a); var sa = sin(c.a)
		var hx = c.x + ca * c.l * 0.5; var hy = c.y + sa * c.l * 0.5; var bx = c.x - ca * c.l * 0.55; var by = c.y - sa * c.l * 0.55
		if c.alive:
			if c.dent[0] < 0.5 and not c.parked: CN.append([hx, hy, c.a])
			if c.brk: LT.append([bx, by, 30, "#ff2a1a", 0.7])
			if c.tbOn: LT.append([bx, by, 72 if c.player else 44, "#ffb04a" if c.player else "#7fc8ff", 0.9 if c.player else 0.7])
			if c.mfl > 0:
				c.mfl -= 1 / 60.0
				LT.append([hx + (ca * 30 if c.player else 0.0), hy + (sa * 30 if c.player else 0.0), (175 if R.city else 140) * (0.85 + randf() * 0.3) if c.player else 70.0,
					"#ffd27a" if c.player else "#ff8a4a", (1.0 if c.player else 0.6) * c.mfl / 0.07])
			if c.hp < c.maxHp * 0.2: LT.append([c.x, c.y, 60, "#ff8a2a", 0.5])
		elif c.burn > 0: LT.append([c.x, c.y, 90, "#ff8a2a", 0.5 + R.rnd(0.2)])
	for fi in range(max(0, fxl.fx.size() - 4), fxl.fx.size()):
		var e = fxl.fx[fi]
		if not e.nl: LT.append([e.x, e.y, (330 if night else 270) * e.pw, "#ffb060", (1.25 if night else 0.9) * (1 - e.t / e.d)])
	if R.flashL != null and R.flashL.t > 0:
		var q = R.flashL; q.t -= 1 / 60.0
		LT.append([q.x, q.y, q.get("r", 320), q.get("c", "#7fe8ff"), q.t / q.get("m", 0.3) * 1.2])
	for r in R.rkt: LT.append([r.x, r.y, 46, "#ffb020", 0.8])
	var hk = []
	for h in R.hl:
		h.t -= 1 / 60.0
		if h.t > 0:
			hk.append(h)
			if _vis(h.x, h.y): LT.append([h.x, h.y, (78 if R.city else 60) * h.k, h.c, h.t / 0.11 * 1.1])
	R.hl = hk
	for f in R.fires: LT.append([f.x, f.y, 44, "#ff8a2a", 0.6])
	if R.city:   # street lamps and building neon (the city is always night)
		var vw = 320 / R.cam_z; var vh = 240 / R.cam_z
		for l in R.cr.q_lamps(R.cam_x - vw, R.cam_y - vh, R.cam_x + vw, R.cam_y + vh):
			if not l.has("down"): LT.append([l.x, l.y, 105, "#ffd9a0", 0.6])
		if R.cdraw and R.cdraw.has_method("neon_lights"):
			for q in R.cdraw.neon_lights(R.cam_x - vw, R.cam_y - vh, R.cam_x + vw, R.cam_y + vh): LT.append([q[0], q[1], 95, q[2], 0.55])
	var n = 0
	for b in R.bul:
		if n >= 40: break
		if not _vis(b.x, b.y): continue
		n += 1
		LT.append([b.x, b.y, 40 * b.w * (1.4 if R.city else 1.0) if b.own.player else 22.0, (b.col if b.col != "" else "#ffd27a") if b.own.player else "#ff7a4a", 0.6 if b.own.player else 0.3])
	for q in R.rings:
		if q.t > 0 and q.c != "" and _vis(q.x, q.y): LT.append([q.x, q.y, min(140, q.R * 3.2), q.c.substr(0, 7), min(1, 1.2 * q.t / q.m)])
	for p in R.pk:
		if p.rt <= 0 and _vis(p.x, p.y): LT.append([p.x, p.y, 46, "#ffb020" if p.ty == "part" else R.G.R.PKC[p.ty][0], 0.5])
	# trainDraw() adds the carriage lights on night tracks
	if night and T.rail != null and R.train != null and R.train.ph == 2:
		var rl = T.rail; var ux = cos(rl.a); var uy = sin(rl.a)
		for k in [-1, 0, 1]: LT.append([rl.p.x + ux * (R.train.s + k * 240), rl.p.y + uy * (R.train.s + k * 240), 150, "#ffe0b0", 0.7])
	var LMAX = [90, 70, 50, 36][QL]; var GMAX = [48, 32, 20, 12][QL]
	if LT.size() > GMAX:
		LT.sort_custom(self, "_near")
		if LT.size() > LMAX: LT.resize(LMAX)
	if CN.size() > 16: CN.resize(16)

func _near(a, b):
	return pow(a[0] - R.cam_x, 2) + pow(a[1] - R.cam_y, 2) < pow(b[0] - R.cam_x, 2) + pow(b[1] - R.cam_y, 2)

func _cone(ci, x, y, a, ln, c, al):
	var c0 = Color(c); c0.a = al; var c1 = Color(c0.r, c0.g, c0.b, 0)
	ci.draw_set_transform(Vector2(x, y), a, Vector2.ONE)
	ci.draw_polygon(PoolVector2Array([Vector2(0, -7), Vector2(ln, -ln * 0.3), Vector2(ln, ln * 0.3), Vector2(0, 7)]),
		PoolColorArray([c0, c1, c1, c0]))
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# light map: ambient fill, then white light added
func _d_lm(ci):
	var z = R.cam_z
	ci.draw_rect(Rect2(R.cam_x - 400 / z, R.cam_y - 320 / z, 800 / z, 640 / z), amb)
func _d_lm_add(ci):
	var gt = R.fxl.glow_tex
	for c in CN: _cone(ci, c[0], c[1], c[2], 240, "#ffffff", 0.8)
	for l in LT:
		var r = l[2] * 1.5
		ci.draw_texture_rect(gt, Rect2(l[0] - r, l[1] - r, r * 2, r * 2), false, Color(1, 1, 1, min(1, l[4])))
func _d_mul(ci):
	var z = R.cam_z
	var vt = vp.get_texture(); vt.flags = Texture.FLAG_FILTER
	ci.draw_texture_rect(vt, Rect2(R.cam_x - 320 / z, R.cam_y - 240 / z, 640 / z, 480 / z), false)

# coloured light on top
func _d_glow(ci):
	var night = amb != null; var gt = R.fxl.glow_tex
	for c in CN: _cone(ci, c[0], c[1], c[2], 210 if night else 150, "#fff0b0", 0.2 if night else 0.08)
	var GMAX = [48, 32, 20, 12][QL]
	for li in min(LT.size(), GMAX):
		var l = LT[li]; var r = l[2]; var col = Color(l[3]); col.a = clamp(l[4], 0, 1) * (0.55 if night else 0.4)
		ci.draw_texture_rect(gt, Rect2(l[0] - r, l[1] - r, r * 2, r * 2), false, col)

# ---------------------------------------------------------------- above the lights
func _d_over(ci):
	_train(ci)
	for c in R.cars:
		if c.alive and not c.player and R.t - c.hitT < 1.6 and _vis(c.x, c.y):
			var f = clamp(c.hp / c.maxHp, 0, 1); var w = 40.0; var y = c.y - c.l * 0.85 - 8; var a = min(1, (1.6 - (R.t - c.hitT)) * 2)
			ci.draw_rect(Rect2(c.x - w / 2 - 1, y - 1, w + 2, 7), Color(0, 0, 0, 0.67 * a))
			var fc = Color("#7dff6a") if f > 0.5 else (Color("#ffd23f") if f > 0.25 else Color("#ff3b2f")); fc.a = a
			ci.draw_rect(Rect2(c.x - w / 2, y, w * f, 5), fc)
	for p in R.pops:
		var f = fnt_pop_s if p.m else fnt_pop
		var a = clamp(p.t * 2, 0, 1); var sw = f.get_string_size(p.s).x
		var pos = Vector2(p.x - sw / 2, p.y + f.get_ascent() / 2 - 1)
		var lw = 1.5 if p.m else 2.5
		for k in 8: ci.draw_string(f, pos + Vector2(lw, 0).rotated(k * PI / 4), p.s, Color(0, 0, 0, a))
		var pc = Color(p.c); pc.a = a
		ci.draw_string(f, pos, p.s, pc)

# web trainDraw(): crossing lights, the bridge decks over the track, and the train
func _train(ci):
	var T = R.T; var r = T.rail
	if r == null: return
	var ph = R.train.ph if R.train != null else 0
	var ux = cos(r.a); var uy = sin(r.a)
	for sd in [-1, 1]:
		var px = r.p.x + ux * sd * (T.lim + 30); var py = r.p.y + uy * sd * (T.lim + 30); var qx = -uy; var qy = ux
		ci.draw_rect(Rect2(px - 6, py - 6, 12, 12), Color("#22252a"))
		var on = ph > 0 and int(R.t * 4) % 2
		ci.draw_circle(Vector2(px - qx * 9, py - qy * 9), 5, Color("#ff2a2a") if on else Color("#4a1010"))
		ci.draw_circle(Vector2(px + qx * 9, py + qy * 9), 5, Color("#ff2a2a") if (not on and ph > 0) else Color("#4a1010"))
	ci.draw_set_transform(r.p, r.a, Vector2.ONE)
	for b in r.br:
		var x0 = b[0] - 70; var w = b[1] - b[0] + 140
		ci.draw_rect(Rect2(x0 - 2, -32, w + 4, 64), Color("#14100c")); ci.draw_rect(Rect2(x0, -30, w, 60), Color("#8a857c"))
		var k = x0 + 4
		while k < x0 + w - 6:
			ci.draw_rect(Rect2(k, -20, 8, 40), Color("#5a4a3a")); k += 18
		ci.draw_rect(Rect2(x0, -13, w, 3), Color("#9aa0a8")); ci.draw_rect(Rect2(x0, 10, w, 3), Color("#9aa0a8"))
		ci.draw_rect(Rect2(x0, -30, w, 5), Color("#c9c2b4")); ci.draw_rect(Rect2(x0, 25, w, 5), Color("#c9c2b4"))
		k = x0
		while k < x0 + w:
			ci.draw_rect(Rect2(k, -30, 20, 3), Color("#f2c230")); ci.draw_rect(Rect2(k, 27, 20, 3), Color("#f2c230")); k += 40
	if ph == 2:
		var Qt = R.train
		for k in 3:
			var x0 = Qt.s - 360 + k * 240
			ci.draw_rect(Rect2(x0 + 8, -18, 226, 44), Color(0, 0, 0, 0.4))
			ci.draw_rect(Rect2(x0, -24, 230, 48), Color("#c9473a") if k == (2 if Qt.dir > 0 else 0) else Color("#3f5a7a"))
			ci.draw_rect(Rect2(x0, -24, 230, 6), Color(1, 1, 1, 0x30 / 255.0))
			var wx = x0 + 16
			while wx < x0 + 220:
				ci.draw_rect(Rect2(wx, -14, 14, 8), Color("#14100c")); wx += 26
		var hx = Qt.s + 360 if Qt.dir > 0 else Qt.s - 360
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# the train's headlamp (additive in trainDraw)
func _d_lamp(ci):
	var r = R.T.rail
	if r == null or R.train == null or R.train.ph != 2: return
	var hx = R.train.s + 360 if R.train.dir > 0 else R.train.s - 360
	ci.draw_set_transform(r.p, r.a, Vector2.ONE)
	ci.draw_texture_rect(R.fxl.glow_tex, Rect2(hx - 40, -40, 80, 80), false, Color("#fff3b0"))
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)
