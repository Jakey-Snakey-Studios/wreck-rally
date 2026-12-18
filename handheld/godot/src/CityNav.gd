extends Node2D
# Scrap City navigation (web routeUpdate / routeDraw / gpsMark and the city part of the render() minimap).
# A child of the Race in world space: _draw() is the web routeDraw (faint route line + scrolling yellow arrows).
# The race HUD calls draw_gps(ci) and draw_minimap(ci) from its own _draw (screen space, 640x480: the web's H<520 sizes).
# The waypoint set on the City Map lives here (wpt), and so does the route (route: [[x, y], ...], player first).
# Jobs (R.mis), ringing phones (R.ring), spots (T.spots) and turf (G.S.turf) are read when they exist.

var R; var C; var L
var wpt = null        # {x, y} or null (web R.wpt)
var route = null      # web R.route
var rtT = 0.0         # web R.rtT
var NX = 61; var NY1 = 31
var cutV = {}; var cutH = {}
var c_s0 = -1; var c_g0 = -1; var c_chain = []
var edges = []; var base_dist = PoolRealArray(); var base_prev = PoolIntArray(); var base_done = PoolByteArray()
var faint = []        # the faint wide line over the first 1,400 px of the route (polygons, cached per route)
# minimap
const S0 = 76.0; const MX = 16.0; const MY = 74.0; const MS = 76.0 / 2400.0
var mb = []           # minimap blocks: [Rect2 in minimap units, Color]
var mgrid = {}; const MCELL = 1024.0
var mstamp = []; var mstampN = 0
var mrr = PoolVector2Array()   # the rounded clip (rrect 0,0,S0,S0,6)
var f_gps
const SPC = {"fix": "#3b8fe6", "ammo": "#e0a51e", "spray": "#e85fa8", "bribe": "#3fbf5f", "hide": "#8a5cf0", "plates": "#ff8a2a"}
const MBC = {"water": "#2f6f9a", "park": "#4f8a46", "lot": "#4a4d52", "gas": "#c9473a", "vacant": "#7a6346", "site": "#9a7a3a", "court": "#3d5a7a", "plaza": "#b9b3a6", "yard": "#8a6a5a"}

func setup(race, city):
	R = race; C = city; L = C.L
	NX = int(L.NX) + 1; NY1 = int(L.NY) + 1
	for k in L.cutV:
		var p = str(k).split(","); cutV[int(p[0]) * 1000 + int(p[1])] = true
	for k in L.cutH:
		var p = str(k).split(","); cutH[int(p[0]) * 1000 + int(p[1])] = true
	# the open edges of the intersection graph per node ([node, length, ...] in the web's direction order).
	# All intersection centres are whole numbers, so route lengths are exact and the heap key d*4096+node is exact.
	base_dist.resize(NX * NY1); base_prev.resize(NX * NY1); base_done.resize(NX * NY1)
	for u in NX * NY1:
		base_dist[u] = 1e18; base_prev[u] = -1; base_done[u] = 0
		var i = u % NX; var j = u / NX; var ed = []
		for d in DIRS:
			if eOK(i, j, d):
				ed.append((j + d[1]) * NX + i + d[0])
				ed.append(abs(L.NXc[i + d[0]] - L.NXc[i]) if d[0] != 0 else abs(L.NYc[j + d[1]] - L.NYc[j]))
		edges.append(ed)
	for v in L.NXc + L.NYc:
		if float(v) != floor(v): push_error("CityNav: intersection centre not whole, route ties may differ")
	f_gps = R.G.font("title", int(round(13 * 0.78)))
	# minimap blocks: colour per block in the web's draw order. 'junk' gives the invalid colour '#888cc',
	# which the canvas ignores, so such a block keeps the previous fill (the first fill before the loop is '#34383dee').
	var cur = Color("#ee34383d")
	for b in C.blocks:
		if b.kind == "bld": cur = Color("#50ffffff")
		elif MBC.has(b.kind): cur = _hexa(MBC[b.kind] + "cc")
		var r = Rect2(b.x * MS, b.y * MS, b.w * MS, b.h * MS)
		var i = mb.size(); mb.append([r, cur])
		for gx in range(int(floor(b.x / MCELL)), int(floor((b.x + b.w) / MCELL)) + 1):
			for gy in range(int(floor(b.y / MCELL)), int(floor((b.y + b.h) / MCELL)) + 1):
				var key = gx * 1000 + gy
				if not mgrid.has(key): mgrid[key] = []
				mgrid[key].append(i)
	mstamp.resize(mb.size())
	for i in mb.size(): mstamp[i] = 0
	var rad = 6.0
	for q in 4:
		var cc = [Vector2(S0 - rad, rad), Vector2(S0 - rad, S0 - rad), Vector2(rad, S0 - rad), Vector2(rad, rad)][q]
		for i in 5:
			var a = -PI / 2 + q * PI / 2 + i / 4.0 * PI / 2
			mrr.append(cc + Vector2(cos(a), sin(a)) * rad)

# web '#rrggbbaa' -> Color
static func _hexa(s):
	return Color("#" + s.substr(7, 2) + s.substr(1, 6))

func _g(o, k, d = null):   # optional member of a Dictionary or an Object
	if o == null: return d
	if typeof(o) == TYPE_DICTIONARY: return o.get(k, d)
	var v = o.get(k)
	return d if v == null else v

func _mis():   # web R.mis && !R.mis.noRing
	var m = R.get("mis")
	if m == null or _g(m, "noRing", false): return null
	return m

func _ring():
	var r = R.get("ring")
	return r if r != null else []

func _spots():
	var s = null
	if R.T != null: s = R.T.get("spots")
	if s == null and C.has("spots"): s = C.spots
	return s if s != null else []

func _nearest(arr, m):
	var best = null; var bd = 0.0
	for q in arr:
		var d = pow(_g(q, "x") - m.x, 2) + pow(_g(q, "y") - m.y, 2)
		if best == null or d < bd:
			best = q; bd = d
	return best

func refresh(): update()

# web: R.rtT=(R.rtT||0)-dt; if(R.rtT<=0){R.rtT=1.2; routeUpdate()}
func step(dt):
	rtT -= dt
	if rtT <= 0:
		rtT = 1.2; route_update()

func eOK(i, j, d):
	var a = i + d[0]; var b = j + d[1]
	if a < 0 or b < 0 or a > L.NX or b > L.NY: return false
	if d[0] != 0: return not cutH.has(j * 1000 + (i if d[0] > 0 else i - 1))
	return not cutV.has(i * 1000 + (j if d[1] > 0 else j - 1))

# the intersection nearest (x, y): the web scans j then i for the first strict minimum; the two terms are independent
func _near(x, y):
	var bi = 0; var bd = 1e18
	for i in NX:
		var d = pow(L.NXc[i] - x, 2)
		if d < bd:
			bd = d; bi = i
	var bj = 0; bd = 1e18
	for j in NY1:
		var d = pow(L.NYc[j] - y, 2)
		if d < bd:
			bd = d; bj = j
	return bj * NX + bi

const DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1]]

# web routeUpdate(). Dijkstra over the intersection graph; a heap ordered by (distance, index) takes nodes
# in exactly the order of the web's linear scan, so the path is the same.
func route_update():
	var m = R.me
	var tg = wpt
	if tg != null and pow(tg.x - m.x, 2) + pow(tg.y - m.y, 2) < 130 * 130:
		wpt = null; tg = null
		R.say("You Have Arrived", 1, "good", 2); R.sfx("pick", 0.75)
	var tx; var ty
	if tg != null:
		tx = tg.x; ty = tg.y
	else:
		var mi = _mis()
		if mi != null: tg = mi
		elif _ring().size(): tg = _nearest(_ring(), m)
		if tg == null:
			_set_route(null); return
		tx = _g(tg, "x"); ty = _g(tg, "y")
	var s0 = _near(m.x, m.y); var g0 = _near(tx, ty)
	# the graph never changes, so the same two intersections always give the same chain: reuse it
	if s0 == c_s0 and g0 == c_g0:
		_finish(tx, ty, m); return
	c_s0 = s0; c_g0 = g0
	var dist = PoolRealArray(); var prev = PoolIntArray(); var done = PoolByteArray()
	dist = base_dist; prev = base_prev; done = base_done   # copies (pool arrays are copy-on-write)
	dist[s0] = 0.0
	# heap of keys d * 4096 + node: (distance, index) order, as the web's scan for the first strict minimum
	var h = [float(s0)]
	while true:
		var u = -1; var ud = 0.0
		while h.size():
			var key = h[0]
			# pop
			var last = h.size() - 1
			h[0] = h[last]; h.remove(last)
			var hn = last; var i0 = 0
			while true:
				var l = i0 * 2 + 1
				if l >= hn: break
				var c = l
				if l + 1 < hn and h[l + 1] < h[l]: c = l + 1
				if h[c] < h[i0]:
					var tmp = h[c]; h[c] = h[i0]; h[i0] = tmp; i0 = c
				else: break
			var k0 = int(fmod(key, 4096.0)); var d0 = (key - k0) / 4096.0
			if done[k0] == 0 and d0 == dist[k0]:
				u = k0; ud = d0; break
		if u < 0 or u == g0: break
		done[u] = 1
		var ed = edges[u]
		for e in range(0, ed.size(), 2):
			var nv = ed[e]; var w = ud + ed[e + 1]
			if w < dist[nv]:
				dist[nv] = w; prev[nv] = u
				h.append(w * 4096.0 + nv)
				var i1 = h.size() - 1
				while i1 > 0:
					var pp = (i1 - 1) / 2
					if h[i1] < h[pp]:
						var tmp = h[i1]; h[i1] = h[pp]; h[pp] = tmp; i1 = pp
					else: break
	c_chain = []
	var v = g0
	while v >= 0:
		c_chain.append([float(L.NXc[v % NX]), float(L.NYc[v / NX])])
		if v == s0: break
		v = prev[v]
	_finish(tx, ty, m)

func _finish(tx, ty, m):
	var pts = [[float(tx), float(ty)]] + c_chain.duplicate(true)
	pts.append([m.x, m.y])
	pts.invert()
	_set_route(pts)

func _set_route(P):
	route = P; faint = []
	if P == null: return
	# the first 1,400 px of the route, stroked 16 wide with round caps and joins
	var line = PoolVector2Array([Vector2(P[0][0], P[0][1])]); var rem = 1400.0
	for k in range(1, P.size()):
		if rem <= 0: break
		var a = Vector2(P[k - 1][0], P[k - 1][1]); var b = Vector2(P[k][0], P[k][1]); var l = a.distance_to(b)
		var f = min(1.0, rem / l) if l > 0 else 1.0
		line.append(a.linear_interpolate(b, f)); rem -= l
	var clean = PoolVector2Array()
	for p in line:
		if clean.size() == 0 or clean[clean.size() - 1].distance_to(p) > 0.01: clean.append(p)
	if clean.size() == 1: clean.append(clean[0] + Vector2(0.01, 0))
	for poly in Geometry.offset_polyline_2d(clean, 8.0, Geometry.JOIN_ROUND, Geometry.END_ROUND):
		if not Geometry.is_polygon_clockwise(poly): faint.append(poly)

# ---------------------------------------------------------------- web routeDraw() (world space)
const ARROW = [Vector2(16, 0), Vector2(-10, -15), Vector2(-3, 0), Vector2(-10, 15)]

func _draw():
	var P = route
	if P == null: return
	var fc = Color(1.0, 0.847, 0.290, 0x2e / 255.0)
	for poly in faint: draw_colored_polygon(poly, fc)
	var left = 1400.0
	var fill = Color(1.0, 0.847, 0.290, 0.6); var line = Color("#14100c"); line.a = 0.6
	var sc = 0.62   # H < 520: smaller, see-through route arrows
	var k = 0
	while k < P.size() - 1 and left > 0:
		var a = P[k]; var b = P[k + 1]; var dx = b[0] - a[0]; var dy = b[1] - a[1]
		var l = sqrt(dx * dx + dy * dy)
		if l == 0: l = 1.0
		var an = atan2(dy, dx)
		var t = fmod(R.t * 70, 80)
		while t < l and left > 0:
			left -= 80
			if k == 0 and t < 60:
				t += 80; continue
			var x = a[0] + dx / l * t; var y = a[1] + dy / l * t
			var pts = PoolVector2Array()
			for q in ARROW: pts.append(Vector2(x, y) + (q * sc).rotated(an))
			var ring = PoolVector2Array(pts); ring.append(pts[0])
			draw_polyline(ring, line, 3 * sc, true)
			draw_colored_polygon(pts, fill)
			t += 80
		k += 1

# ---------------------------------------------------------------- GPS marker (hudCv city part + gpsMark), screen space
func draw_gps(ci):
	var me = R.me
	var mi = _mis(); var ringQ = _nearest(_ring(), me)
	var q = null; var col
	if wpt != null:
		q = wpt; col = Color("#ffd84a")
	elif mi != null:
		q = mi; col = Color("#ff3b2f") if _g(mi, "k") == "hit" else Color("#ffd84a")
	elif ringQ != null:
		q = ringQ; col = Color("#4fb3ff")
	if q == null: return
	var qx = _g(q, "x"); var qy = _g(q, "y")
	var a = atan2(qy - me.y, qx - me.x); var d = Vector2(qx - me.x, qy - me.y).length()
	_gpsMark(ci, qx, qy, a, d, col)

func _gpsMark(ci, qx, qy, a, d, col):
	var W = 640.0; var H = 480.0
	var z = R.cam_z; var px = W / 2 + (qx - R.cam_x) * z; var py = H / 2 + (qy - R.cam_y) * z
	var t = R.t; var pul = 1 + 0.08 * sin(t * 6); var s = 0.78
	var mT = 70 * s; var mB = 150 * s; var mS = 54 * s
	var inside = px > mS and px < W - mS and py > mT and py < H - mB
	if inside:
		if d < 70: return
		# beacon over the target: ground ring and a bouncing pin
		var ph = fmod(t * 1.4, 1.0)
		var rr = (22 + ph * 26) * s
		var rc = col; rc.a = 1 - ph
		ci.draw_arc(Vector2(px, py), rr, 0, TAU, 40, rc, 4 * s, true)
		var by = py - (46 + 6 * sin(t * 5)) * s
		var sh = PoolVector2Array()
		for i in 20: sh.append(Vector2(px + cos(i / 20.0 * TAU) * 10 * s, py + sin(i / 20.0 * TAU) * 4 * s))
		ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.6))
		var k = s * pul; var o = Vector2(px, by)
		var pin = PoolVector2Array()
		for i in 25:   # arc(0,-6,14, .85PI -> .15PI clockwise over the top), then the point at (0,18)
			var an = PI * 0.85 + (PI * 1.3) * i / 24.0
			pin.append(o + Vector2(cos(an) * 14, -6 + sin(an) * 14) * k)
		pin.append(o + Vector2(0, 18) * k)
		var ring = PoolVector2Array(pin); ring.append(pin[0])
		ci.draw_polyline(ring, Color(0, 0, 0), 3.5 * k, true)
		ci.draw_colored_polygon(pin, col)
		ci.draw_circle(o + Vector2(0, -6) * k, 5.5 * k, Color(1, 1, 1))
	else:
		# edge badge pointing the way, with distance
		var ux = cos(a); var uy = sin(a); var cxm = W / 2; var cym = H / 2; var f = 1e9
		if ux > 0: f = min(f, (W - mS - cxm) / ux)
		if ux < 0: f = min(f, (mS - cxm) / ux)
		if uy > 0: f = min(f, (H - mB - cym) / uy)
		if uy < 0: f = min(f, (mT - cym) / uy)
		var bx = cxm + ux * f; var by = cym + uy * f; var r = 24 * s * pul; var b = Vector2(bx, by)
		# canvas shadowBlur 16*s in the target colour: a few soft rings
		for i in 4:
			var gc = col; gc.a = 0.16 - i * 0.035
			ci.draw_circle(b, r + 4 * s + (i + 1) * 3 * s, gc)
		ci.draw_circle(b, r + 4 * s, Color(0x0b / 255.0, 0x0c / 255.0, 0x0e / 255.0, 0xe6 / 255.0))
		ci.draw_circle(b, r, col)
		ci.draw_arc(b, r, 0, TAU, 40, Color(0, 0, 0), 3 * s, true)
		var ar = PoolVector2Array()
		for p in [Vector2(r * 0.62, 0), Vector2(-r * 0.42, -r * 0.5), Vector2(-r * 0.16, 0), Vector2(-r * 0.42, r * 0.5)]: ar.append(b + p.rotated(a))
		ci.draw_colored_polygon(ar, Color("#16181b"))
		# tip arrow outside the badge
		var tp = b + Vector2(ux, uy) * (r + 8 * s)
		var tri = PoolVector2Array()
		for p in [Vector2(10 * s, 0), Vector2(-4 * s, -9 * s), Vector2(-4 * s, 9 * s)]: tri.append(tp + p.rotated(a))
		var tr2 = PoolVector2Array(tri); tr2.append(tri[0])
		ci.draw_polyline(tr2, Color(0, 0, 0), 2.5 * s, true)
		ci.draw_colored_polygon(tri, col)
		var m = int(round(d / 10))
		var lbl = ("%.1f km" % (m / 1000.0)) if m >= 1000 else "%d m" % m
		var ly = by + (-(r + 18 * s) if by > H / 2 else r + 18 * s)
		var tw = f_gps.get_string_size(lbl).x
		var pos = Vector2(bx - tw / 2, ly + (f_gps.get_ascent() - f_gps.get_descent()) / 2)
		R.G.outlined(ci, "title", int(round(13 * s)), pos, lbl, Color(1, 1, 1), Color(0, 0, 0), 1.5)

# ---------------------------------------------------------------- the city minimap (render()), screen space
func _mclip(ci, r, c):
	var q = r.clip(Rect2(0, 0, S0, S0))
	if q.size.x <= 0 or q.size.y <= 0: return
	var rad = 6.0
	var corner = (q.position.x < rad or q.end.x > S0 - rad) and (q.position.y < rad or q.end.y > S0 - rad)
	if not corner:
		ci.draw_rect(q, c); return
	var poly = PoolVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])
	for p in Geometry.intersect_polygons_2d(poly, mrr):
		if p.size() >= 3 and not Geometry.is_polygon_clockwise(p): _poly(ci, p, c)

func _min_in(p, m = 0.0): return p.x >= -m and p.y >= -m and p.x <= S0 + m and p.y <= S0 + m

func draw_minimap(ci):
	var me = R.me; var s = MS
	ci.draw_set_transform(Vector2(MX, MY), 0, Vector2.ONE)
	_rr(ci, Rect2(-8, -8, S0 + 16, S0 + 16), 10, Color(0, 0, 0, 0x88 / 255.0))
	_rr(ci, Rect2(0, 0, S0, S0), 6, Color(0x34 / 255.0, 0x38 / 255.0, 0x3d / 255.0, 0xee / 255.0))
	var off = Vector2(S0 / 2 - me.x * s, S0 / 2 - me.y * s)
	# blocks near the player (the window is 2,400 world px across)
	mstampN += 1
	var g0x = int(floor((me.x - 1200) / MCELL)); var g1x = int(floor((me.x + 1200) / MCELL))
	var g0y = int(floor((me.y - 1200) / MCELL)); var g1y = int(floor((me.y + 1200) / MCELL))
	var ids = []
	for gx in range(g0x, g1x + 1):
		for gy in range(g0y, g1y + 1):
			var key = gx * 1000 + gy
			if not mgrid.has(key): continue
			for i in mgrid[key]:
				if mstamp[i] != mstampN:
					mstamp[i] = mstampN; ids.append(i)
	ids.sort()
	for i in ids:
		var e = mb[i]
		_mclip(ci, Rect2(e[0].position + off, e[0].size), e[1])
	for q in L.rb:
		var p = Vector2(q.x * s, q.y * s) + off
		var rr = max(2, q.r * s)
		if _min_in(p, -rr): ci.draw_circle(p, rr, _hexa("#4f8a46cc"))
	if route != null:
		var yl = Color("#ffd84a")
		for k in range(1, route.size()):
			var a = Vector2(route[k - 1][0] * s, route[k - 1][1] * s) + off; var b = Vector2(route[k][0] * s, route[k][1] * s) + off
			var cl = _clipseg(a, b)
			if cl != null: ci.draw_line(cl[0], cl[1], yl, 2.5, true)
	for sp in _spots():
		_mclip(ci, Rect2(Vector2(_g(sp, "x") * s - 3, _g(sp, "y") * s - 3) + off, Vector2(6, 6)), Color(SPC.get(_g(sp, "k"), "#888888")))
	var mi = _mis()
	if mi != null:
		var mx = _g(mi, "x") * s; var my = _g(mi, "y") * s; var hw = S0 / 2 - 5
		mx = clamp(mx, me.x * s - hw, me.x * s + hw); my = clamp(my, me.y * s - hw, me.y * s + hw)
		var r = Rect2(Vector2(mx - 4, my - 4) + off, Vector2(8, 8))
		ci.draw_rect(r, Color("#ff3b2f") if _g(mi, "k") == "hit" else Color("#ffd84a"))
		ci.draw_rect(r, Color(0, 0, 0), false, 1.5)
	for q in _ring():
		var p = Vector2(_g(q, "x") * s, _g(q, "y") * s) + off
		if _min_in(p): ci.draw_circle(p, 3.5, Color("#ffd84a") if sin(R.t * 10) > 0 else Color(1, 1, 1))
	for c in R.cars:
		var p = Vector2(c.x * s, c.y * s) + off
		if not _min_in(p): continue
		var rad = 5.0 if c.player else (6.0 if _g(c, "rig", false) else (2.0 if _g(c, "civ", false) else 3.5))
		ci.draw_circle(p, rad, Color(c.col) if c.alive else Color("#444444"))
		if c.player: ci.draw_arc(p, 5, 0, TAU, 20, Color(1, 1, 1), 1.5, true)
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)

# segment clipped to the minimap square (Liang-Barsky)
func _clipseg(a, b):
	var t0 = 0.0; var t1 = 1.0; var d = b - a
	for e in [[-d.x, a.x], [d.x, S0 - a.x], [-d.y, a.y], [d.y, S0 - a.y]]:
		var p = e[0]; var q = e[1]
		if p == 0:
			if q < 0: return null
		else:
			var r = q / p
			if p < 0: t0 = max(t0, r)
			else: t1 = min(t1, r)
	if t0 > t1: return null
	return [a + d * t0, a + d * t1]

func _rr(ci, r, rad, c):
	var pts = PoolVector2Array()
	for q in 4:
		var cc = [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)][q]
		for i in 5:
			var a = -PI / 2 + q * PI / 2 + i / 4.0 * PI / 2
			pts.append(cc + Vector2(cos(a), sin(a)) * rad)
	_poly(ci, pts, c)

# Godot cannot triangulate polygons with repeated points or no area (clipped slivers): drop those points and shapes
func _poly(ci, pts, c):
	var q = PoolVector2Array()
	for p in pts:
		if q.size() == 0 or p.distance_squared_to(q[q.size() - 1]) > 0.0001: q.append(p)
	if q.size() > 1 and q[0].distance_squared_to(q[q.size() - 1]) <= 0.0001: q.remove(q.size() - 1)
	if q.size() < 3: return
	var ar = 0.0
	for i in q.size():
		var a = q[i]; var b = q[(i + 1) % q.size()]
		ar += a.x * b.y - b.x * a.y
	if abs(ar) < 0.5: return
	ci.draw_colored_polygon(q, c)
