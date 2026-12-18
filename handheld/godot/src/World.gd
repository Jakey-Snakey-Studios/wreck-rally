extends Node2D
# Ground marks (below), then pickups, mines and props, drawn as the web render() draws them.

var R
# The web game paints skids, oil, scorch, bullet holes and settled debris straight onto the track canvas, where they stay
# for the whole race. Here that canvas is cut into 512px paint tiles (Viewports that are never cleared), made only where
# something is painted; each frame the new marks are drawn into their tiles once.
const CH = 512
var chunks = {}   # Vector2(i, j) -> {vp, painter, ops}
var dirty = {}
var paint_root: Node2D
var pmat: CanvasItemMaterial
var objs: Node2D
var font

func _init():
	paint_root = Node2D.new(); add_child(paint_root)
	pmat = CanvasItemMaterial.new(); pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	objs = Node2D.new(); objs.connect("draw", self, "_draw_objs"); add_child(objs)

func _ready():
	font = R.G.font("title", 27, 0)

func add_oil(x, y, r): _op(["oil", Vector2(x, y), r, randf() * 3], Rect2(x - r * 1.1, y - r * 1.1, r * 2.2, r * 2.2))
func decal(name, x, y, w, ang, al): _op(["decal", name, Vector2(x, y), w, ang, al], Rect2(x - w, y - w, w * 2, w * 2))
func stamp(p): _op(["stamp", p], Rect2(p[0].x - 12, p[0].y - 12, 24, 24))
func skid(a0, b0):
	var seg = [Vector2(a0[0], a0[1]), Vector2(b0[0], b0[1]), Vector2(a0[2], a0[3]), Vector2(b0[2], b0[3])]
	var r = Rect2(seg[0], Vector2())
	for v in seg: r = r.expand(v)
	_op(["skid", seg], r.grow(3))

func _op(op, r):
	if R.city and not R.T.paint_ok(r): return   # the web's T.g only stamps tiles that are on screen
	var i0 = int(max(0, floor(r.position.x / CH))); var i1 = int(floor(r.end.x / CH))
	var j0 = int(max(0, floor(r.position.y / CH))); var j1 = int(floor(r.end.y / CH))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k = Vector2(i, j)
			if not chunks.has(k): chunks[k] = _mk(k)
			chunks[k].ops.append(op); dirty[k] = true

func _mk(k):
	var vp = Viewport.new(); vp.size = Vector2(CH, CH); vp.transparent_bg = true; vp.disable_3d = true
	vp.usage = Viewport.USAGE_2D; vp.render_target_v_flip = true
	vp.render_target_clear_mode = Viewport.CLEAR_MODE_ONLY_NEXT_FRAME
	vp.render_target_update_mode = Viewport.UPDATE_ONCE
	add_child(vp)
	var ch = {"vp": vp, "ops": []}
	var pt = Node2D.new(); pt.position = -k * CH; pt.connect("draw", self, "_paint", [ch]); vp.add_child(pt); ch.painter = pt
	var tx = vp.get_texture(); tx.flags = Texture.FLAG_FILTER
	var sp = Sprite.new(); sp.centered = false; sp.position = k * CH; sp.texture = tx; sp.material = pmat; paint_root.add_child(sp)
	ch.sprite = sp
	return ch

func _paint(ch):
	var ci = ch.painter
	var sc = Color(18 / 255.0, 16 / 255.0, 14 / 255.0, 0.3)
	for op in ch.ops:
		match op[0]:
			"skid":
				var g = op[1]
				_tline(ci, g[0], g[1], sc, 4.0); _tline(ci, g[2], g[3], sc, 4.0)
			"oil":
				_ell(ci, op[1], op[2], op[2] * 0.75, op[3], Color(12 / 255.0, 10 / 255.0, 16 / 255.0, 0.6))
				_ell(ci, op[1] + Vector2(-5, -4), op[2] * 0.5, op[2] * 0.3, 1.0, Color(120 / 255.0, 90 / 255.0, 200 / 255.0, 0.25))
			"decal":
				R.G.atl_draw(ci, op[1], op[2], op[3], op[4], op[5])
			"stamp":
				var s = op[1]
				ci.draw_set_transform(s[0], s[1], Vector2.ONE)
				if s[4]:
					ci.draw_circle(Vector2(), 6, Color(s[3])); ci.draw_circle(Vector2(), 2.5, Color("#555555"))
				else:
					var z = s[2] if s[2] < 4 else s[2] * 0.5
					var c = Color(s[3]) if s[2] < 4 else Color("#1d1b1a"); c.a = 0.75
					ci.draw_rect(Rect2(-z / 2, -z * 0.3, z, z * 0.6), c)
				ci.draw_set_transform(Vector2(), 0, Vector2.ONE)
	ch.ops.clear()

# a ground tile left the web's 26-tile cache: its marks go with it
func drop_area(r):
	for k in chunks.keys():
		if r.encloses(Rect2(k * CH, Vector2(CH, CH))):
			var ch = chunks[k]
			ch.vp.queue_free(); ch.sprite.queue_free(); chunks.erase(k); dirty.erase(k)

func refresh():
	for k in dirty:
		var ch = chunks[k]
		ch.painter.update(); ch.vp.render_target_update_mode = Viewport.UPDATE_ONCE
	dirty.clear()
	objs.update()

# Godot turns a thick line into a polygon; short segments at city-scale coordinates fail to triangulate,
# so draw them relative to their start point.
static func _tline(ci, a, b, c, w):
	ci.draw_set_transform(a, 0, Vector2.ONE)
	ci.draw_line(Vector2.ZERO, b - a, c, w)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

func _ell(ci, c, rx, ry, rot, col):
	if rx < 0.3 or ry < 0.3: return
	var pts = PoolVector2Array()
	for i in 20:
		var a = i / 20.0 * TAU
		pts.append(Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	ci.draw_set_transform(c, 0, Vector2.ONE)   # local points: world-scale coordinates break triangulation
	ci.draw_colored_polygon(pts, col)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

func _vis(x, y):
	var vw = 320 / R.cam_z + 90; var vh = 240 / R.cam_z + 90
	return abs(x - R.cam_x) < vw and abs(y - R.cam_y) < vh

func _draw_objs():
	var ci = objs
	for p in R.pk:
		if p.rt > 0 or not _vis(p.x, p.y): continue
		if p.ty == "part":
			var b = 1 + sin(R.t * 6 + p.x) * 0.1
			ci.draw_circle(Vector2(p.x, p.y), 30 * b, Color("#ffb02033"))
			_gear(ci, Vector2(p.x, p.y), 15 * b, R.t * 1.5)
		else:
			var k = R.G.R.PKC[p.ty]; var b = 1 + sin(R.t * 5 + p.x) * 0.08
			ci.draw_circle(Vector2(p.x, p.y), 30 * b, Color(1, 1, 1, 0.2))
			ci.draw_circle(Vector2(p.x, p.y), 21 * b, Color(k[0]))
			ci.draw_arc(Vector2(p.x, p.y), 21 * b, 0, TAU, 32, Color("#140d0a"), 4.0)
			var sz = font.get_string_size(k[1])
			ci.draw_string(font, Vector2(p.x - sz.x / 2, p.y + 1 + font.get_ascent() - sz.y / 2), k[1], Color(1, 1, 1))
	for m in R.mines:
		if not _vis(m.x, m.y): continue
		var c = Vector2(m.x, m.y)
		for i in 8:
			var a = i / 8.0 * TAU
			ci.draw_line(c, c + Vector2(cos(a), sin(a)) * 13, Color("#16181b"), 3.0)
		ci.draw_circle(c, 9, Color("#16181b")); ci.draw_arc(c, 9, 0, TAU, 20, Color("#6a7078"), 2.0)
		ci.draw_circle(c, 3.5, Color("#ff2a1a") if sin(R.t * 14) > 0 else Color("#5a0c08"))
	for p in (R.pact if R.city else R.props):
		if not p.dead and _vis(p.x, p.y): _prop(ci, p)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# web drawGear()
func _gear(ci, c, r, rot):
	var p1 = PoolVector2Array(); var p2 = PoolVector2Array()
	for k in 16:
		var a = rot + k / 16.0 * TAU
		p1.append(c + Vector2(cos(a), sin(a)) * (r * 1.02 if k % 2 else r * 1.32))
		p2.append(c + Vector2(cos(a), sin(a)) * (r * 0.86 if k % 2 else r * 1.14))
	ci.draw_colored_polygon(p1, Color("#140d0a")); ci.draw_colored_polygon(p2, Color("#ffb020"))
	ci.draw_circle(c + Vector2(-r * 0.2, -r * 0.25).rotated(rot), r * 0.35, Color("#ffe08a"))
	ci.draw_circle(c, r * 0.38, Color("#140d0a"))

# web drawProp() for race props
func _prop(ci, p):
	ci.draw_set_transform(Vector2(p.x, p.y), p.a, Vector2.ONE)
	var ty = p.ty
	if ty == "hyd":
		ci.draw_circle(Vector2(2, 2), 7, Color(0, 0, 0, 0.33)); ci.draw_circle(Vector2(), 6.5, Color("#d6352b"))
		ci.draw_rect(Rect2(-9, -2, 18, 4), Color("#a42218")); ci.draw_circle(Vector2(-1.5, -1.5), 2.3, Color("#ff8a7a"))
	elif ty == "bin":
		ci.draw_rect(Rect2(-8, -6, 20, 16), Color(0, 0, 0, 0.33)); ci.draw_rect(Rect2(-10, -8, 20, 16), Color("#2f6b3a"))
		ci.draw_rect(Rect2(-10, -1, 20, 2), Color("#24552e")); ci.draw_rect(Rect2(-7, -5, 14, 4), Color("#1d1f23"))
	elif ty == "bench":
		ci.draw_rect(Rect2(-14, -2, 30, 10), Color(0, 0, 0, 0.33)); ci.draw_rect(Rect2(-15, -5, 30, 9), Color("#7a5a3a"))
		ci.draw_rect(Rect2(-15, -1, 30, 1.5), Color("#5a3f28")); ci.draw_rect(Rect2(-13, -6, 3, 11), Color("#2a2d33")); ci.draw_rect(Rect2(10, -6, 3, 11), Color("#2a2d33"))
	elif ty == "pump":
		ci.draw_rect(Rect2(-10, -13, 20, 26), Color("#140d0a")); ci.draw_rect(Rect2(-8, -11, 16, 22), Color(1, 1, 1) if p.fuse >= 0 else Color("#e3261b"))
		ci.draw_rect(Rect2(-5, -7, 10, 6), Color("#f4f4f4")); ci.draw_rect(Rect2(-5, 3, 10, 5), Color("#1d1f23"))
	elif ty == "fence":
		ci.draw_rect(Rect2(-10, -2, 24, 8), Color(0, 0, 0, 0.33)); ci.draw_rect(Rect2(-12, -4, 24, 8), Color("#6b4a2a"))
		ci.draw_rect(Rect2(-12, -3, 24, 2), Color("#a9793f")); ci.draw_rect(Rect2(-12, 1, 24, 2), Color("#a9793f"))
		ci.draw_rect(Rect2(-12, -5, 3, 10), Color("#4a2f14")); ci.draw_rect(Rect2(9, -5, 3, 10), Color("#4a2f14"))
	elif ty == "cone":
		ci.draw_rect(Rect2(-8, -8, 16, 16), Color("#ff7a1a")); ci.draw_circle(Vector2(), 5, Color(1, 1, 1)); ci.draw_circle(Vector2(), 2.5, Color("#ff7a1a"))
	elif ty == "tire":
		ci.draw_circle(Vector2(), 11.5, Color("#0b0b0b")); ci.draw_circle(Vector2(), 9, Color("#262626")); ci.draw_circle(Vector2(), 4.5, Color("#3a3a3a"))
	elif ty == "crate":
		ci.draw_rect(Rect2(-15, -15, 30, 30), Color("#140d0a")); ci.draw_rect(Rect2(-13, -13, 26, 26), Color("#b98545"))
		ci.draw_rect(Rect2(-11.5, -11.5, 23, 23), Color("#7c5527"), false, 3.0); ci.draw_line(Vector2(-11, -11), Vector2(11, 11), Color("#7c5527"), 3.0)
	else:
		ci.draw_circle(Vector2(), 13, Color("#140d0a")); ci.draw_circle(Vector2(), 11, Color(1, 1, 1) if p.fuse >= 0 else Color("#d8261c"))
		ci.draw_circle(Vector2(), 6, Color("#ffd84a")); ci.draw_circle(Vector2(), 2.5, Color("#1a1a1a"))
