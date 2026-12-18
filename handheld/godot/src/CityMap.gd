extends "res://src/Ui.gd"
# The web cityMap(): Pause › City Map. A full-screen map of the city with the route, spots, phones and district names.
# On the web it is driven by touch and the mouse; on the handheld the D-pad moves a crosshair (the view pans when it
# reaches the edge), L1 / R1 zoom out / in, A sets a route to the nearest street point under the crosshair,
# X is Find Me, Y is Clear Route and B (or Select) is Done. The game stays paused when it closes.

signal closed

var R; var nav; var C; var L
var mapc: Control; var xc: Control; var wl: Node2D
var bvx = 0.0; var bvy = 0.0   # the view the map layer was last drawn at (it is moved, not redrawn, while panning)
var cw = 620.0; var ch = 380.0; var fit = 1.0; var z = 1.0; var vx = 0.0; var vy = 0.0
var cur = Vector2()          # the crosshair, in map-area pixels
var hint = ""
var skip = 1; var held = 0.0
var flash = {}               # button -> time left of the pressed look
var zc = []                  # district name, world centroid
var btns = []                # [label, key glyph, Rect2, id]
var lay_legend = []          # [x, y, kind, label, colour]
const HINT = "Press A on a street to set a route. L1 or R1 to zoom, D-pad to move."
const PANBG = Color("#14161a")
const KC = {"park": "#4f8a46", "lot": "#4f5257", "gas": "#5d6167", "vacant": "#7a6346", "site": "#8f7440", "court": "#3d5a7a", "plaza": "#b3ad9f", "yard": "#6e5e50"}
const ZC = ["#8a7f70", "#7d838c", "#b0604d", "#64758a", "#a8784f", "#86669f", "#b08a55", "#c8dcec", "#2a4a7a", "#8a2a18", "#5a3a9a"]
const ZG = ["#4d4840", "#4a4e54", "#5a3f36", "#3f4a56", "#56463a", "#4c3f5a", "#8a6a45", "#dfeef8", "#101830", "#3a120c", "#1a0c30"]
const REGC = {6: "#6a5038", 7: "#7a8a98", 8: "#141c34", 9: "#3a1610", 10: "#1a1030"}
const SPC = {"fix": "#3b8fe6", "ammo": "#e0a51e", "spray": "#e85fa8", "bribe": "#3fbf5f", "hide": "#8a5cf0", "plates": "#ff8a2a"}

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	visible = false

# race: the Race (web R). city_nav: its CityNav (found as R.nav when not given).
func open(race, city_nav = null):
	R = race; G = R.G
	nav = city_nav if city_nav != null else R.get("nav")
	C = nav.C; L = C.L
	if mapc == null: _build()
	hint = HINT; skip = 1; held = 0.0; flash = {}
	z = 1.0; vx = L.W / 2.0; vy = L.H / 2.0   # the web opens on the whole map
	_clampV()
	cur = _toS(R.me.x, R.me.y)
	cur.x = clamp(cur.x, 6, cw - 6); cur.y = clamp(cur.y, 6, ch - 6)
	visible = true
	update(); _redraw(); xc.update()

func _build():
	rect_size = Vector2(640, 480)
	# header: title, then the buttons on the right (web .cmh); the hint goes on its own line under it on this small screen
	var fb = f("title", 13); var x = 630.0
	var defs = [["Done", "B", "done"], ["Clear Route", "Y", "clear"], ["Find Me", "X", "find"], ["+", "R1", "in"], ["−", "L1", "out"]]
	for d in defs:
		var w = max(40.0, fb.get_string_size(d[0]).x + 20 + _kw(d[1]) + 4)
		btns.push_front([d[0], d[1], Rect2(x - w, 8, w, 40), d[2]]); x -= w + 6
	# legend (web .cml): wraps like a flex row
	var items = [["sq", "You", "#e3261b"], ["sq", "Job / Route", "#ffd84a"], ["sq", "Repair", SPC.fix], ["sq", "Ammo", SPC.ammo], ["sq", "Spray", SPC.spray],
		["sq", "Donuts", SPC.bribe], ["sq", "Hideout", SPC.hide], ["sq", "Plates", SPC.plates], ["dot", "Phone Booth", "#3d8ee0"], ["ring", "Your Turf", "#ffd84a"]]
	var fl = f("body", 12); var lines = [[]]; var lw = 0.0
	for it in items:
		var w = 15 + fl.get_string_size(it[1]).x
		if lines[-1].size() and lw + 14 + w > 620:
			lines.append([]); lw = 0.0
		lw += (14 if lines[-1].size() else 0) + w
		lines[-1].append([it, w])
	var ly = 480 - 6 - lines.size() * 15 + 11
	for ln in lines:
		var lx = 10.0
		for e in ln:
			lay_legend.append([lx, ly, e[0][0], e[0][1], Color(e[0][2])]); lx += e[1] + 14
		ly += 15
	var top = 8 + 40 + 4 + 15 + 6
	var bot = 480 - 6 - lines.size() * 15 - 6
	mapc = Control.new(); mapc.rect_position = Vector2(10, top); mapc.rect_size = Vector2(620, bot - top)
	mapc.rect_clip_content = true; mapc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mapc)
	wl = Node2D.new(); wl.connect("draw", self, "_draw_map"); mapc.add_child(wl)
	xc = Control.new(); xc.rect_size = mapc.rect_size; xc.mouse_filter = MOUSE_FILTER_IGNORE
	xc.connect("draw", self, "_draw_over"); mapc.add_child(xc)
	cw = mapc.rect_size.x; ch = mapc.rect_size.y
	fit = min(cw / L.W, ch / L.H) * 0.97
	# district names at the centroid of each district's blocks
	var zs = {}
	for b in L.blocks:
		var k = int(b.z)
		if not zs.has(k): zs[k] = [0.0, 0.0, 0]
		zs[k][0] += b.x + b.w / 2.0; zs[k][1] += b.y + b.h / 2.0; zs[k][2] += 1
	var ks = zs.keys(); ks.sort()
	for k in ks: zc.append([str(C.zones[k]).to_upper(), Vector2(zs[k][0] / zs[k][2], zs[k][1] / zs[k][2])])

func _kw(k): return f("title", 10).get_string_size(k).x + 8

# ---------------------------------------------------------------- view (web size / clampV / toW / toS / zoomAt)
func _clampV():
	z = clamp(z, 1, 8)
	var sc = fit * z; var hw = cw / 2 / sc; var hh = ch / 2 / sc
	vx = clamp(vx, hw, L.W - hw) if L.W / 2.0 > hw else L.W / 2.0
	vy = clamp(vy, hh, L.H - hh) if L.H / 2.0 > hh else L.H / 2.0

func _toW(p):
	var sc = fit * z
	return Vector2(vx + (p.x - cw / 2) / sc, vy + (p.y - ch / 2) / sc)

func _toS(x, y):
	var sc = fit * z
	return Vector2((x - vx) * sc + cw / 2, (y - vy) * sc + ch / 2)

func _zoomAt(fz, p):
	var w = _toW(p)
	z *= fz; _clampV()
	var sc = fit * z
	vx = w.x - (p.x - cw / 2) / sc; vy = w.y - (p.y - ch / 2) / sc; _clampV()
	cur = _toS(w.x, w.y)
	cur.x = clamp(cur.x, 6, cw - 6); cur.y = clamp(cur.y, 6, ch - 6)
	_redraw(); xc.update()

func _setRoute(p):
	var w = _toW(p); var best = null; var bd = 1e18
	for sg in L.segs:
		var qx = clamp(w.x, sg.a, sg.b) if sg.hz else sg.c
		var qy = sg.c if sg.hz else clamp(w.y, sg.a, sg.b)
		var d = pow(qx - w.x, 2) + pow(qy - w.y, 2)
		if d < bd:
			bd = d; best = {"x": qx, "y": qy}
	nav.wpt = best; nav.route_update(); nav.update()
	hint = "Route set. Follow the yellow arrows."; G.sfx("pick", -4.0)
	_redraw(); update()

func _press(id):
	flash[id] = 0.18
	match id:
		"out": _zoomAt(1 / 1.5, cur)
		"in": _zoomAt(1.5, cur)
		"find":
			z = max(z, 3); vx = R.me.x; vy = R.me.y; _clampV()
			cur = _toS(R.me.x, R.me.y); cur.x = clamp(cur.x, 6, cw - 6); cur.y = clamp(cur.y, 6, ch - 6)
			_redraw(); xc.update()
		"clear":
			nav.wpt = null; nav.route_update(); nav.update()
			hint = "Route cleared."; _redraw()
		"done":
			visible = false; G.sfx("click", -6.0)
			emit_signal("closed")
	update()

func _process(dt):
	if not visible: return
	for k in flash.keys():
		flash[k] -= dt
		if flash[k] <= 0:
			flash.erase(k); update()
	if skip > 0:
		skip -= 1; return
	if Input.is_action_just_pressed("back"):
		_press("done"); return
	if Input.is_action_just_pressed("tab_l"): _press("out")
	if Input.is_action_just_pressed("tab_r"): _press("in")
	if Input.is_action_just_pressed("mine"): _press("find")
	if Input.is_action_just_pressed("rocket"): _press("clear")
	if Input.is_action_just_pressed("accept"): _setRoute(cur)
	var d = Vector2((1 if Input.is_action_pressed("right") else 0) - (1 if Input.is_action_pressed("left") else 0),
		(1 if Input.is_action_pressed("down") else 0) - (1 if Input.is_action_pressed("up") else 0))
	if d == Vector2():
		held = 0.0; return
	held += dt
	var mv = d.normalized() * min(420.0, 150.0 + held * 300.0) * dt
	var sc = fit * z; var ox = vx; var oy = vy
	var nx = cur.x + mv.x; var ny = cur.y + mv.y
	if nx < 40 or nx > cw - 40: vx += mv.x / sc
	if ny < 40 or ny > ch - 40: vy += mv.y / sc
	_clampV()
	cur.x = clamp(cur.x + mv.x - (vx - ox) * sc, 6, cw - 6); cur.y = clamp(cur.y + mv.y - (vy - oy) * sc, 6, ch - 6)
	if vx != ox or vy != oy:
		var off = Vector2((bvx - vx) * sc, (bvy - vy) * sc)
		if abs(off.x) > cw * 0.8 or abs(off.y) > ch * 0.8: _redraw()
		else: wl.position = off
	xc.update()

# ---------------------------------------------------------------- the panel (web #cmapV)
func _draw():
	draw_rect(Rect2(0, 0, 640, 480), PANBG)
	txt(f("title", 18), Vector2(10, 8 + 20 + 7), "Scrap City Map", INK)
	for b in btns:
		var r = b[2]
		button_k(r, b[0], b[1], flash.has(b[3]), b[3] == "done")
	var fh = f("body", 13)
	txt(fh, Vector2(10, 8 + 40 + 4 + 12), hint, MUT)
	# the map area's rounded box (web .cmw, background #0f1114)
	var fl = f("body", 12)
	for e in lay_legend:
		var x = e[0]; var y = e[1]; var c = e[4]; c.a *= 0.85
		var sq = Rect2(x, y - 9, 10, 10)
		if e[2] == "sq": _rr(sq, 2, c)
		elif e[2] == "dot": draw_circle(sq.position + Vector2(5, 5), 5, c)
		else: draw_rect(Rect2(sq.position + Vector2(1, 1), Vector2(8, 8)), c, false, 2.0)
		var tc = INK; tc.a = 0.85
		txt(fl, Vector2(x + 15, y), e[3], tc)

# a web .btn with the handheld button that presses it
func button_k(r, s, key, on, main):
	var col = RED if (on or main) else PAN2
	if main and on: col = RED2
	var sl = 8.0
	draw_colored_polygon(PoolVector2Array([r.position + Vector2(sl, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(sl, 0), Vector2(r.position.x, r.end.y)]), col)
	var fk = f("title", 10); var kw = _kw(key); var fb = f("title", 13)
	var w = kw + 4 + fb.get_string_size(s).x; var x = r.position.x + (r.size.x - w) / 2; var cy = r.position.y + r.size.y / 2
	_rr(Rect2(x, cy - 8, kw, 16), 8, Color(0, 0, 0, 0.45))
	txt(fk, Vector2(x + kw / 2, cy + 4), key, GOLD, 0.5)
	txt(fb, Vector2(x + kw + 4, cy + 5), s, INK)

func _rr(r, rad, c):
	rad = min(rad, min(r.size.x, r.size.y) / 2)
	var pts = PoolVector2Array()
	for q in 4:
		var cc = [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)][q]
		for i in 5:
			var a = -PI / 2 + q * PI / 2 + i / 4.0 * PI / 2
			pts.append(cc + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, c)

func _redraw():
	bvx = vx; bvy = vy; wl.position = Vector2(); wl.update()

# ---------------------------------------------------------------- the map (web draw()), drawn in map-area pixels
# Canvas line widths are in world units; a line thinner than one pixel is drawn one pixel wide at its coverage.
func _ln(ci, a, b, w, c):
	if w < 1:
		c.a *= w; w = 1.0
	ci.draw_line(a, b, c, w)

func _srect(ci, x, y, w, h, c):
	var p = _toS(x, y); var sc = fit * z
	ci.draw_rect(Rect2(p, Vector2(w * sc, h * sc)), c)

func _sframe(ci, x, y, w, h, lw, c):
	var sc = fit * z; var a = _toS(x, y); var b = _toS(x + w, y + h); var t = lw * sc
	if t < 1:
		c.a *= t; t = 1.0
	ci.draw_rect(Rect2(a, b - a), c, false, t)

func _scircle(ci, p, r, c):
	var n = int(clamp(r * 1.2, 6, 32)); var pts = PoolVector2Array()
	for i in n: pts.append(p + Vector2(cos(i * TAU / n), sin(i * TAU / n)) * r)
	ci.draw_colored_polygon(pts, c)

func _draw_map():
	var ci = wl; var sc = fit * z; var u = 1 / sc
	ci.draw_rect(Rect2(-cw, -ch, cw * 3, ch * 3), Color("#0f1114"))
	# drawn one map-area beyond each edge, so panning only moves this layer until it runs out
	var w0 = _toW(Vector2(-cw, -ch)); var w1 = _toW(Vector2(cw * 2, ch * 2))
	var x0 = w0.x; var y0 = w0.y; var x1 = w1.x; var y1 = w1.y
	_srect(ci, 0, 0, L.W, L.H, Color("#3a3d42"))
	for r in L.reg: _srect(ci, r.x, r.y, r.w, r.h, Color(REGC[int(r.z)]))
	var rv = L.river
	_srect(ci, rv.x0, rv.y, rv.x1 - rv.x0, rv.h, Color("#2c6c96"))
	var k = rv.x0
	while k < rv.x1:
		_srect(ci, k, rv.y + rv.h * 0.3 + (30 if fmod(k, 520) != 0 else 0), 120, 6, Color("#3a82b0")); k += 260
	for i in L.bridges:
		var bx = L.RX[i]; var bw = L.RWX[i]
		_srect(ci, bx, rv.y - 10, bw, rv.h + 20, Color("#45484e"))
		_srect(ci, bx, rv.y - 10, 8, rv.h + 20, Color("#9aa0a8")); _srect(ci, bx + bw - 8, rv.y - 10, 8, rv.h + 20, Color("#9aa0a8"))
	if z >= 1.8:
		# dashed centre lines, 40 on / 40 off in world units; at a few pixels per dash they read as a half-strength line
		var dc = Color(242 / 255.0, 194 / 255.0, 48 / 255.0, 0.55); var lw = 5 * sc
		for q in L.segs:
			var hz = q.hz
			if hz:
				if not (q.b > x0 and q.a < x1 and q.c + 10 > y0 and q.c - 10 < y1): continue
			elif not (q.c + 10 > x0 and q.c - 10 < x1 and q.b > y0 and q.a < y1): continue
			if 40 * sc < 2:
				var c2 = dc; c2.a *= 0.5
				_ln(ci, _toS(q.a, q.c) if hz else _toS(q.c, q.a), _toS(q.b, q.c) if hz else _toS(q.c, q.b), lw, c2)
			else:
				var t = q.a
				while t < q.b:
					var e = min(t + 40, q.b)
					_ln(ci, _toS(t, q.c) if hz else _toS(q.c, t), _toS(e, q.c) if hz else _toS(q.c, e), lw, dc)
					t += 80
	for b in L.blocks:
		if b.kind == "water" or not (b.x + b.w > x0 and b.x < x1 and b.y + b.h > y0 and b.y < y1): continue
		_srect(ci, b.x, b.y, b.w, b.h, Color("#8f8b84"))
		var p = 22
		var bz = int(b.z)
		_srect(ci, b.x + p, b.y + p, b.w - 2 * p, b.h - 2 * p, Color(ZG[bz] if (b.kind == "bld" or bz >= 6) else KC.get(b.kind, "#555")))
		if b.kind == "lot" and z >= 2:
			var kk = b.x + p + 30
			while kk < b.x + b.w - p:
				_ln(ci, _toS(kk, b.y + p + 10), _toS(kk, b.y + p + 70), 3 * sc, Color("#d8d8d8"))
				_ln(ci, _toS(kk, b.y + b.h - p - 10), _toS(kk, b.y + b.h - p - 70), 3 * sc, Color("#d8d8d8"))
				kk += 46
		elif b.kind == "court" and z >= 1.5:
			_sframe(ci, b.x + p + 30, b.y + p + 30, b.w - 2 * p - 60, b.h - 2 * p - 60, 4, Color("#e8e8e8"))
		elif b.kind == "gas":
			_srect(ci, b.x + b.w * 0.25, b.y + b.h * 0.3, b.w * 0.5, b.h * 0.3, Color("#c9473a"))
	for b in C.blds:
		if not (b.x + b.w > x0 and b.x < x1 and b.y + b.h > y0 and b.y < y1): continue
		var bz = int(b.z)
		_srect(ci, b.x, b.y, b.w, b.h, Color(ZC[bz]) if bz >= 0 and bz < ZC.size() else Color("#777"))
		_srect(ci, b.x + b.w * 0.1, b.y + b.h * 0.1, b.w * 0.8, b.h * 0.8, Color(0, 0, 0, 0.22))
		_srect(ci, b.x, b.y, b.w, min(10, b.h * 0.1), Color(1, 1, 1, 0.12))
	var tc = Color("#2f6a2a")
	for t in C.trees:
		if t.get("k"): continue
		if t.x < x0 - 60 or t.x > x1 + 60 or t.y < y0 - 60 or t.y > y1 + 60: continue
		var r = max(t.r if t.get("r") else 30, 1.6 * u)
		_scircle(ci, _toS(t.x, t.y), r * sc, tc)
	for q in L.rb:
		var p = _toS(q.x, q.y)
		_scircle(ci, p, (q.r + 70) * sc, Color("#3a3d42"))
		_scircle(ci, p, q.r * sc, Color("#4f8a46"))
		var lw = 6 * sc; var rc = Color("#d8d8d8")
		if lw < 1:
			rc.a *= lw; lw = 1.0
		ci.draw_arc(p, q.r * sc, 0, TAU, int(clamp(q.r * sc * 1.2, 8, 48)), rc, lw)
	var tf = G.S.get("turf", []) if typeof(G.S) == TYPE_DICTIONARY else []
	if tf != null and tf.size():
		for b in L.blocks:
			if b.kind != "water" and (int(b.z) in tf or float(b.z) in tf):
				_sframe(ci, b.x, b.y, b.w, b.h, max(10, 2.5 * u), Color("#ffd84a"))
	if nav.route != null:
		var P = nav.route; var lw = max(40, 5 * u) * sc; var yl = Color("#ffd84a")
		for i in P.size():
			var p = _toS(P[i][0], P[i][1])
			_scircle(ci, p, lw / 2, yl)
			if i: ci.draw_line(_toS(P[i - 1][0], P[i - 1][1]), p, yl, lw)
	# screen-space markers
	if z >= 2:
		for p in C.phones: _dot(ci, p.x, p.y, 3 + z * 0.3, Color("#3d8ee0"), false)
	for sp in nav._spots(): _dot(ci, nav._g(sp, "x"), nav._g(sp, "y"), 5, Color(SPC.get(nav._g(sp, "k"), "#888888")), true)
	if nav.wpt != null: _dot(ci, nav.wpt.x, nav.wpt.y, 8, Color("#ffd84a"), false)
	var mi = nav._mis()
	if mi != null: _dot(ci, nav._g(mi, "x"), nav._g(mi, "y"), 8, Color("#ffd84a"), true)
	var fs = int(round(clamp(11 + z * 2.2, 12, 26)))
	var fz = f("title", fs)
	for e in zc:
		var p = _toS(e[1].x, e[1].y)
		var w = fz.get_string_size(e[0]).x
		var pos = Vector2(p.x - w / 2, p.y + (fz.get_ascent() - fz.get_descent()) / 2)
		ci.draw_string(G.font("title", fs, 2, Color(0, 0, 0, 0.75)), pos, e[0], Color(1, 1, 1))
	var m = R.me; var mp = _toS(m.x, m.y)
	var ar = PoolVector2Array()
	for q in [Vector2(13, 0), Vector2(-9, -9), Vector2(-5, 0), Vector2(-9, 9)]: ar.append(mp + q.rotated(m.a))
	var ring = PoolVector2Array(ar); ring.append(ar[0])
	ci.draw_colored_polygon(ar, Color("#e3261b"))
	ci.draw_polyline(ring, Color(1, 1, 1), 2.5, true)

func _dot(ci, x, y, r, c, sq):
	var p = _toS(x, y)
	if p.x < -cw - 20 or p.y < -ch - 20 or p.x > cw * 2 + 20 or p.y > ch * 2 + 20: return
	if sq:
		ci.draw_rect(Rect2(p - Vector2(r, r), Vector2(2 * r, 2 * r)), c)
		ci.draw_rect(Rect2(p - Vector2(r, r), Vector2(2 * r, 2 * r)), Color("#111111"), false, 1.5)
	else:
		ci.draw_circle(p, r, c)
		ci.draw_arc(p, r, 0, TAU, 24, Color("#111111"), 1.5, true)

# the crosshair, and the rounded corners of the map box (radius 10) masked in the panel colour
func _draw_over():
	var ci = xc
	for q in 4:
		var cc = [Vector2(10, 10), Vector2(cw - 10, 10), Vector2(cw - 10, ch - 10), Vector2(10, ch - 10)][q]
		var co = [Vector2(0, 0), Vector2(cw, 0), Vector2(cw, ch), Vector2(0, ch)][q]
		var pts = PoolVector2Array([co])
		for i in 7:
			var a = PI + q * PI / 2 + i / 6.0 * PI / 2
			pts.append(cc + Vector2(cos(a), sin(a)) * 10)
		ci.draw_colored_polygon(pts, PANBG)
	var c = cur
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		ci.draw_line(c - d * 13, c - d * 4, Color(0, 0, 0, 0.8), 4.0)
		ci.draw_line(c + d * 4, c + d * 13, Color(0, 0, 0, 0.8), 4.0)
	for d in [Vector2(1, 0), Vector2(0, 1)]:
		ci.draw_line(c - d * 12, c - d * 4, Color(1, 1, 1), 2.0)
		ci.draw_line(c + d * 4, c + d * 12, Color(1, 1, 1), 2.0)
	ci.draw_arc(c, 2, 0, TAU, 10, Color(1, 1, 1), 1.5)
