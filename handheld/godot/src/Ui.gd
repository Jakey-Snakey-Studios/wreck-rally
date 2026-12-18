extends Control
# Shared drawing for the menu screens, in the web game's colours (:root --bg --pan --ink --mut --red --cash --gold).
# Every screen is a full-screen Control that draws itself and moves a focus with the D-pad.

const BG = Color("#16181b"); const PAN = Color("#22262b"); const PAN2 = Color("#2e343a")
const INK = Color("#f1ece1"); const MUT = Color("#a3abb3"); const RED = Color("#e3261b"); const RED2 = Color("#96140c")
const CASH = Color("#8fdc6a"); const GOLD = Color("#ffd84a")
var G

func _ready():
	rect_size = Vector2(640, 480)

func f(kind, size): return G.font(kind, size)

# The web game's medal emoji, drawn from images baked from Noto Color Emoji (the handheld fonts have no emoji).
const EMO = {"🥉": "bronze", "🥈": "silver", "🥇": "gold"}

func _parts(s):
	var out = []; var cur = ""
	for i in s.length():
		var ch = s.substr(i, 1)
		if EMO.has(ch):
			if cur != "": out.append(cur)
			out.append(ch); cur = ""
		else: cur += ch
	if cur != "": out.append(cur)
	return out

func sw(fnt, s):
	var w = 0.0
	for q in _parts(s): w += fnt.get_height() if EMO.has(q) else fnt.get_string_size(q).x
	return w

func txt(fnt, p, s, c, align = 0.0):
	var w = sw(fnt, s); var x = p.x - w * align
	for q in _parts(s):
		if EMO.has(q):
			var h = fnt.get_height()
			draw_texture_rect(tex("res://assets/emoji/%s.png" % EMO[q]), Rect2(x, p.y - fnt.get_ascent(), h, h), false)
			x += h
		else:
			draw_string(fnt, Vector2(x, p.y), q, c); x += fnt.get_string_size(q).x
	return w

# word wrap into lines no wider than w
func wrap(fnt, s, w):
	var out = []; var line = ""
	for word in s.split(" "):
		var t = word if line == "" else line + " " + word
		if sw(fnt, t) > w and line != "":
			out.append(line); line = word
		else: line = t
	if line != "": out.append(line)
	return out

func panel(r, c = PAN):
	draw_rect(r, c)

func chip(p, s, c = INK, bg = Color(0, 0, 0, 0.45)):
	var fn = f("title", 13); var w = fn.get_string_size(s).x + 16
	draw_rect(Rect2(p.x, p.y, w, 22), bg)
	txt(fn, Vector2(p.x + 8, p.y + 16), s, c)
	return w

# the web .btn: slanted; red when focused (or the main action), dark otherwise
func button(r, s, on, main = false, dis = false):
	var col = RED if (on or main) else PAN2
	if dis: col = Color(0.2, 0.22, 0.24)
	var sl = 8.0
	draw_colored_polygon(PoolVector2Array([r.position + Vector2(sl, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(sl, 0), Vector2(r.position.x, r.end.y)]), col)
	if on: draw_polyline(PoolVector2Array([r.position + Vector2(sl, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(sl, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(sl, 0)]), GOLD, 2.0)
	var fn = f("title", 15)
	txt(fn, Vector2(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2 + 6), s, MUT if dis else INK, 0.5)

var texs = {}   # textures stay referenced while the canvas draws them
func tex(path):
	if not texs.has(path): texs[path] = load(path)
	return texs[path]

func face_tex(d):
	return tex("res://assets/faces/%s.png" % ("me" if str(d) == "me" else "d%d" % int(d)))

func face(p, d, size):
	draw_rect(Rect2(p - Vector2(2, 2), Vector2(size + 4, size + 4)), Color(0, 0, 0))
	draw_texture_rect(face_tex(d), Rect2(p, Vector2(size, size)), false)

# web drawMini() for a race track: walls, road, a dashed centre line and the start dot
func track_map(r, ti):
	draw_rect(r, Color("#0b0c0e"))
	var x = r.position.x
	while x < r.end.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.03), 1.0); x += 18
	var y = r.position.y
	while y < r.end.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.03), 1.0); y += 18
	var P = G.D.tracks[ti].pts; var pad = 18.0
	var x0 = 1e9; var y0 = 1e9; var x1 = -1e9; var y1 = -1e9
	for q in P:
		x0 = min(x0, q[0]); y0 = min(y0, q[1]); x1 = max(x1, q[0]); y1 = max(y1, q[1])
	var s = min((r.size.x - pad * 2) / (x1 - x0), (r.size.y - pad * 2) / (y1 - y0))
	var ox = r.position.x + (r.size.x - (x1 - x0) * s) / 2 - x0 * s; var oy = r.position.y + (r.size.y - (y1 - y0) * s) / 2 - y0 * s
	var n = P.size(); var path = PoolVector2Array()
	for i in n + 1:
		var a = P[i % n]; var b = P[(i + 1) % n]
		var m = Vector2((a[0] + b[0]) / 2 * s + ox, (a[1] + b[1]) / 2 * s + oy)
		if i == 0:
			path.append(m); continue
		var pa = P[(i - 1) % n]; var m0 = Vector2((pa[0] + a[0]) / 2 * s + ox, (pa[1] + a[1]) / 2 * s + oy); var c = Vector2(a[0] * s + ox, a[1] * s + oy)
		for k in range(1, 9):
			var t = k / 8.0
			path.append(m0 * (1 - t) * (1 - t) + c * 2 * (1 - t) * t + m * t * t)
	var th = G.D.themes[G.D.tracks[ti].th]
	draw_polyline(path, Color(th.wall), 16.0, true); draw_polyline(path, Color(th.road), 11.0, true)
	# dashes: 6 on, 8 off
	var lc = Color(th.line); var acc = 0.0
	for i in range(1, path.size()):
		var a = path[i - 1]; var b = path[i]; var L = a.distance_to(b); var u = 0.0
		while u < L:
			var ph = fmod(acc + u, 14.0)
			var seg = min(L - u, (6.0 - ph) if ph < 6 else (14.0 - ph))
			if ph < 6: draw_line(a.linear_interpolate(b, u / L), a.linear_interpolate(b, (u + seg) / L), lc, 2.0)
			u += max(seg, 0.01)
		acc += L
	var a0 = P[0]; var b0 = P[1]; var st = Vector2((a0[0] + b0[0]) / 2 * s + ox, (a0[1] + b0[1]) / 2 * s + oy)
	draw_circle(st, 5, Color(1, 1, 1)); draw_circle(st, 3, RED)

func nav():   # -1/1 for up/down, -2/2 for left/right, 3 accept, 4 back
	if Input.is_action_just_pressed("up"): return -1
	if Input.is_action_just_pressed("down"): return 1
	if Input.is_action_just_pressed("left"): return -2
	if Input.is_action_just_pressed("right"): return 2
	if Input.is_action_just_pressed("accept"): return 3
	if Input.is_action_just_pressed("back"): return 4
	return 0
