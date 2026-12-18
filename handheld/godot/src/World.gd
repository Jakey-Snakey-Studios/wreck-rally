extends Node2D
# Ground decals the web game paints onto the track canvas (skid marks, oil slicks, scorch marks, bullet holes, settled debris),
# then pickups, mines and props, drawn as the web render() draws them.

var R
var skids = PoolVector2Array(); var skid_i = 0
const SKID_MAX = 1800
var oils = []
var decals = []   # [name, pos, w, ang, alpha]
var stamps = []   # settled debris [pos, ang, size, color, wheel]
var objs: Node2D
var font

func _ready():
	objs = Node2D.new(); objs.connect("draw", self, "_draw_objs"); add_child(objs)
	font = R.G.font("title", 27, 0)

func add_oil(x, y, r): oils.append([Vector2(x, y), r, randf() * 3])
func decal(name, x, y, w, ang, al):
	decals.append([name, Vector2(x, y), w, ang, al])
	if decals.size() > 80: decals.pop_front()
func stamp(p):
	stamps.append(p)
	if stamps.size() > 200: stamps.pop_front()
func skid(a0, b0):
	var seg = [Vector2(a0[0], a0[1]), Vector2(b0[0], b0[1]), Vector2(a0[2], a0[3]), Vector2(b0[2], b0[3])]
	if skids.size() < SKID_MAX * 2:
		for v in seg: skids.append(v)
	else:
		for k in 4:
			skids[skid_i] = seg[k]; skid_i = (skid_i + 1) % skids.size()

func refresh():
	update(); objs.update()

func _draw():
	for q in oils:
		_ell(q[0], q[1], q[1] * 0.75, q[2], Color(12 / 255.0, 10 / 255.0, 16 / 255.0, 0.6))
		_ell(q[0] + Vector2(-5, -4), q[1] * 0.5, q[1] * 0.3, 1.0, Color(120 / 255.0, 90 / 255.0, 200 / 255.0, 0.25))
	var sc = Color(18 / 255.0, 16 / 255.0, 14 / 255.0, 0.3)
	for i in range(0, skids.size() - 1, 2): draw_line(skids[i], skids[i + 1], sc, 4.0)
	for d in decals: R.G.atl_draw(self, d[0], d[1], d[2], d[3], d[4])
	for s in stamps:
		draw_set_transform(s[0], s[1], Vector2.ONE)
		if s[4]:
			draw_circle(Vector2(), 6, Color(s[3])); draw_circle(Vector2(), 2.5, Color("#555555"))
		else:
			var z = s[2] if s[2] < 4 else s[2] * 0.5
			var c = Color(s[3]) if s[2] < 4 else Color("#1d1b1a"); c.a = 0.75
			draw_rect(Rect2(-z / 2, -z * 0.3, z, z * 0.6), c)
	draw_set_transform(Vector2(), 0, Vector2.ONE)

func _ell(c, rx, ry, rot, col):
	if rx < 0.3 or ry < 0.3: return
	var pts = PoolVector2Array()
	for i in 20:
		var a = i / 20.0 * TAU
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)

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
	for p in R.props:
		if _vis(p.x, p.y): _prop(ci, p)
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
	if ty == "fence":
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
