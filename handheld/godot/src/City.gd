extends Node2D
# Scrap City: the web game's buildCity() world, used by the race in place of a Track (web T with T.city = true).
# The layout and contents were baked from the web's own cityLayout()/buildCity() into assets/city/city.json, and every
# ground tile from its paintTile() into assets/city/g_<i>_<j>.webp. This node streams those tiles in like the web's
# cityTiles() and answers the world questions the race asks (collision hsh, lanes, zones, blocks).

# --- the Track interface the race and cars use (web T fields for the city) ---
var def = {"name": "Scrap City", "th": "city", "laps": 0}
var th = {}
var idx = -1
var P = PoolVector2Array(); var TN = PoolVector2Array(); var N = 16
var hw = 99999.0; var sh = 0.0; var lim = 99999.0
var grip = 1.0
var arena = true
var city = true
var night = true
var rain = false
var W = 0; var H = 0
var cx = 0.0; var cy = 0.0
var pads = []; var fences = []; var sc = null; var rail = null
var ramps = []    # web T.ramps, as [Vector2, angle, big, river] for Car._ramp_check

# --- city data ---
var C = {}        # city.json
var L = {}        # web cityLayout()
var cutV = {}; var cutH = {}
var lightSet = {}
var zones = []
var G
var R

const HS = 256
var hw_n = 0; var hh_n = 0
var hsh = {}     # cell index -> Array of colliders {x y w h} / {sw} / {c r} / {lo wt}

const TS = 1024
const GS = 0.7
var tw = 0; var tH = 0
var tiles = {}    # key -> {tex, i, j, f}
var act = []      # tiles drawn this frame (web T.act): only these take ground marks
var fr = 0

static func data(main):
	# parsed once per game session (about 2 MB of JSON)
	if not main.has_meta("city"):
		var f = File.new(); f.open("res://assets/city/city.json", File.READ)
		var d = parse_json(f.get_as_text()); f.close()
		main.set_meta("city", d)
	return main.get_meta("city")

func build(main, race):
	G = main; R = race
	C = data(G)
	L = C.L
	W = int(C.W); H = int(C.H)
	# 16 dummy points in a 40 px ring at the centre (the web uses them only to locate())
	for i in 16:
		var a = i / 16.0 * TAU
		P.append(Vector2(W / 2.0 + cos(a) * 40, H / 2.0 + sin(a) * 40)); TN.append(Vector2(-sin(a), cos(a)))
	cx = W / 2.0; cy = H / 2.0
	rain = randf() < 0.3
	grip = 0.86 if rain else 1.0
	th = G.D.themes["city"].duplicate(true)
	th.amb = "#363d5a" if rain else "#454d70"
	zones = C.zones
	for k in L.cutV: cutV[k] = true
	for k in L.cutH: cutH[k] = true
	for n in C.lights: lightSet[str(int(n.i)) + "," + str(int(n.j))] = n
	for r in C.ramps: ramps.append([Vector2(r.x, r.y), float(r.a), r.get("big", false), r.get("river", 0)])
	tw = int(ceil(W / float(TS))); tH = int(ceil(H / float(TS)))
	_hash()

# ------------------------------------------------------------------ web cityLayout() helpers
func eOK(i, j, d):
	var a = i + d[0]; var b = j + d[1]
	if a < 0 or b < 0 or a > L.NX or b > L.NY: return false
	if d[0]: return not cutH.has(str(j) + "," + str(i if d[0] > 0 else i - 1))
	return not cutV.has(str(i) + "," + str(j if d[1] > 0 else j - 1))

func deg(i, j):
	var n = 0
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if eOK(i, j, d): n += 1
	return n

func _cell(v, A, n):
	var k = 0
	while k < n - 1 and A[k + 1] <= v: k += 1
	return k

var own = null
func zoneAt(x, y):
	if own == null:
		own = []; own.resize(int(L.NX * L.NY))
		for k in L.blocks.size(): _own_block(k)
	var k = own[_cell(y, L.RY, int(L.NY)) * int(L.NX) + _cell(x, L.RX, int(L.NX))]
	return int(L.blocks[k].z) if k != null else 0

func _own_block(k):
	# rebuild the web's block-owner grid from the blocks (a block covers the grid cells inside its rectangle)
	var b = L.blocks[k]
	for j in L.NY:
		var yc = L.RY[j] + L.RWY[j] + 1
		if yc < b.y or yc > b.y + b.h: continue
		for i in L.NX:
			var xc = L.RX[i] + L.RWX[i] + 1
			if xc >= b.x and xc <= b.x + b.w: own[j * int(L.NX) + i] = k

static func laneOf(w): return clamp(w * 0.25, 34, 74)

# web lanePt(far): a random lane point, optionally between far.d and far.max from (far.x, far.y)
func lanePt(far = null):
	var pool = L.segs
	if far != null and far.has("max"):
		var m2 = pow(far.max + 300, 2); var f = []
		for s in L.segs:
			var mx = (s.a + s.b) / 2.0 if s.hz else s.c; var my = s.c if s.hz else (s.a + s.b) / 2.0
			if pow(mx - far.x, 2) + pow(my - far.y, 2) < m2: f.append(s)
		if f.size(): pool = f
	for k in 40:
		var s = pool[int(randf() * pool.size())]
		if s.b - s.a < 160: continue
		var t = s.a + R.rnd(70, s.b - s.a - 70); var dir = 1 if randf() < 0.5 else -1; var lo = laneOf(s.w) + R.rnd(-12, 12)
		var p = [t, s.c + dir * lo, 0.0 if dir > 0 else PI] if s.hz else [s.c - dir * lo, t, PI / 2 if dir > 0 else -PI / 2]
		if far == null: return p
		var d2 = pow(p[0] - far.x, 2) + pow(p[1] - far.y, 2)
		if d2 > far.d * far.d and (not far.has("max") or d2 < far.max * far.max): return p
	var s0 = pool[0]
	return [(s0.a + s0.b) / 2.0, s0.c + 40, 0.0]

# ------------------------------------------------------------------ web collision + surface hsh (T.hq)
func _add(o, x0, y0, x1, y1):
	for j in range(max(0, floor((y0 - 40) / HS)), min(hh_n - 1, floor((y1 + 40) / HS)) + 1):
		for i in range(max(0, floor((x0 - 40) / HS)), min(hw_n - 1, floor((x1 + 40) / HS)) + 1):
			var k = int(j * hw_n + i)
			if not hsh.has(k): hsh[k] = []
			hsh[k].append(o)

func _hash():
	hw_n = int(ceil(W / float(HS))) + 1; hh_n = int(ceil(H / float(HS))) + 1
	var SW = 30
	for b in C.blocks:
		if b.kind == "bld" and b.get("lawn", false):
			_add({"sw": 2, "x": b.x + SW, "y": b.y + SW, "w": b.w - 2 * SW, "h": b.h - 2 * SW}, b.x, b.y, b.x + b.w, b.y + b.h)
		var sw = {"bld": 1, "plaza": 1, "park": 2, "vacant": 2, "site": 2}.get(b.kind, 0)
		if sw: _add({"sw": sw, "x": b.x, "y": b.y, "w": b.w, "h": b.h}, b.x, b.y, b.x + b.w, b.y + b.h)
	for b in C.blocks:
		for fi in b.get("fp", []):
			var f = C.blds[int(fi)]
			_add({"x": f.x, "y": f.y, "w": f.w, "h": f.h}, f.x, f.y, f.x + f.w, f.y + f.h)
	# roundabout centres and fountains (the web skips these only when Smash Zones is on)
	for q in L.rb + C.fount:
		var o = {"c": 1, "x": q.x, "y": q.y, "r": q.r + 3}
		_add(o, q.x - o.r, q.y - o.r, q.x + o.r, q.y + o.r)
	var rv = L.river; var xs = [rv.x0]
	for i in L.bridges:
		xs.append(L.RX[int(i)] + 6); xs.append(L.RX[int(i)] + L.RWX[int(i)] - 6)
	xs.append(rv.x1)
	for k in range(0, xs.size(), 2):
		var o = {"lo": 1, "wt": 1, "x": xs[k], "y": rv.y + 4, "w": xs[k + 1] - xs[k], "h": rv.h - 8}
		_add(o, o.x, o.y, o.x + o.w, o.y + o.h)

const EMPTY = []
func hq(x, y):
	var i = int(floor(x / HS)); var j = int(floor(y / HS))
	if i < 0 or j < 0 or i >= hw_n or j >= hh_n: return EMPTY
	return hsh.get(j * hw_n + i, EMPTY)

# web inBlock(): inside a building footprint
func inBlock(x, y):
	for o in hq(x, y):
		if not o.has("lo") and not o.has("c") and not o.has("sw") and x > o.x and x < o.x + o.w and y > o.y and y < o.y + o.h: return true
	return false

# surface under a point: 0 road, 1 sidewalk, 2 grass/dirt
func surf(x, y):
	for o in hq(x, y):
		if o.has("sw") and x > o.x and x < o.x + o.w and y > o.y and y < o.y + o.h: return o.sw
	return 0

func wet(x, y):
	for o in hq(x, y):
		if o.has("wt") and x > o.x and x < o.x + o.w and y > o.y and y < o.y + o.h: return true
	return false

# web cityWall(c)
func wall(c):
	var ca = cos(c.a); var sa = sin(c.a); var r = c.r
	for s in c.cir:
		var px = c.x + ca * c.l * s; var py = c.y + sa * c.l * s
		if px < r + 12: _hit(c, px, py, -1, 0, r + 12 - px, s, ca, sa)
		elif px > W - r - 12: _hit(c, px, py, 1, 0, px - (W - r - 12), s, ca, sa)
		if py < r + 12: _hit(c, px, py, 0, -1, r + 12 - py, s, ca, sa)
		elif py > H - r - 12: _hit(c, px, py, 0, 1, py - (H - r - 12), s, ca, sa)
		for o in hq(px, py):
			if o.has("sw") or (o.has("lo") and not o.has("wt")) or (c.air > 0 and o.has("wt")): continue
			px = c.x + ca * c.l * s; py = c.y + sa * c.l * s
			if o.has("c"):
				var dx = px - o.x; var dy = py - o.y; var d = sqrt(dx * dx + dy * dy)
				if d == 0: d = 1.0
				if d < o.r + r: _hit(c, px, py, -dx / d, -dy / d, o.r + r - d, s, ca, sa)
				continue
			var qx = clamp(px, o.x, o.x + o.w); var qy = clamp(py, o.y, o.y + o.h); var dx = px - qx; var dy = py - qy; var dd2 = dx * dx + dy * dy
			if dd2 >= r * r: continue
			if dd2 > 0:
				var d = sqrt(dd2); _hit(c, px, py, -dx / d, -dy / d, r - d, s, ca, sa)
			else:
				var l = px - o.x; var rt = o.x + o.w - px; var tt = py - o.y; var bt = o.y + o.h - py; var m = min(min(l, rt), min(tt, bt))
				if m == l: _hit(c, px, py, 1, 0, l + r, s, ca, sa)
				elif m == rt: _hit(c, px, py, -1, 0, rt + r, s, ca, sa)
				elif m == tt: _hit(c, px, py, 0, 1, tt + r, s, ca, sa)
				else: _hit(c, px, py, 0, -1, bt + r, s, ca, sa)

func _hit(c, px, py, nx, ny, pen, s, ca, sa):
	var r = c.r
	c.x -= nx * pen; c.y -= ny * pen
	var vn = c.vx * nx + c.vy * ny
	if vn <= 0: return
	c.vx -= 1.3 * vn * nx; c.vy -= 1.3 * vn * ny
	var tv = -c.vx * ny + c.vy * nx
	c.vx -= -ny * tv * 0.06; c.vy -= nx * tv * 0.06
	c.av += clamp((ca * c.l * s * -ny * vn - sa * c.l * s * -nx * vn) / 2500.0, -3, 3)
	if vn > 130 and c.lastHit != null and is_instance_valid(c.lastHit) and c.lastHit.player and c != c.lastHit and R.t - (c.lhT if c.lhT != null else -9.0) < 1.8:
		c.wallT = R.t; R.hurt(c, (vn - 90) * 0.05, c.lastHit, -1)
	if vn > 90:
		R.hurt(c, (vn - 90) * 0.036 * (0.5 if c.trait == "wall" else 1.0), null, R.zone_of(c, px + nx * r, py + ny * r))
		R.sparks(px + nx * r, py + ny * r, 8)
		var v = R.vol(c.x, c.y)
		if v > 0.1: R.sfx_wall(v * clamp(vn / 300.0, 0.3, 1))
	elif vn > 25 and c.player and randf() < 0.4: R.sparks(px + nx * r, py + ny * r, 2)

# ------------------------------------------------------------------ ground (web render city ground + cityTiles())
func tiles_step():
	# web cityTiles(vw,vh): load the tiles in view (all of them in the first 5 frames, then one a frame), prefetch one
	# ahead in the direction of travel, keep at most 26
	fr += 1; act = []
	var vw = 320.0 / R.cam_z; var vh = 240.0 / R.cam_z
	var gen = 0
	var i0 = int(max(0, floor((R.cam_x - vw) / TS))); var i1 = int(min(tw - 1, floor((R.cam_x + vw) / TS)))
	var j0 = int(max(0, floor((R.cam_y - vh) / TS))); var j1 = int(min(tH - 1, floor((R.cam_y + vh) / TS)))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var key = j * tw + i
			var t = tiles.get(key)
			if t == null and gen < (99 if fr < 5 else 1):
				t = _load(i, j); tiles[key] = t; gen += 1
			if t != null:
				t.f = fr; act.append(t)
	if not gen and R.me != null:
		var ux = R.cam_x + sign(R.me.vx) * (vw + TS * 0.6); var uy = R.cam_y + sign(R.me.vy) * (vh + TS * 0.6)
		for pp in [[ux, R.cam_y], [R.cam_x, uy], [ux, uy]]:
			var i = int(floor(pp[0] / TS)); var j = int(floor(pp[1] / TS))
			if i < 0 or j < 0 or i >= tw or j >= tH: continue
			var key = j * tw + i
			if not tiles.has(key):
				var t = _load(i, j); t.f = fr; tiles[key] = t
				break
	if tiles.size() > 26:
		var arr = tiles.keys()
		arr.sort_custom(self, "_older")
		for k in range(tiles.size() - 26):
			var t = tiles[arr[k]]
			if R.world: R.world.drop_area(Rect2(t.i * TS - 8, t.j * TS - 8, TS + 16, TS + 16))
			tiles.erase(arr[k])
	update()

func _older(a, b): return tiles[a].f < tiles[b].f

func _load(i, j):
	return {"tex": load("res://assets/city/g_%d_%d.webp" % [i, j]), "i": i, "j": j, "f": fr}

# the ground marks layer (World) paints only onto tiles on screen this frame, as the web's T.g does
func paint_ok(r):
	for t in act:
		if r.intersects(Rect2(t.i * TS - 8, t.j * TS - 8, TS + 16, TS + 16)): return true
	return false

func _draw():
	var vw = 320.0 / R.cam_z; var vh = 240.0 / R.cam_z
	var x0 = R.cam_x - vw; var y0 = R.cam_y - vh; var x1 = R.cam_x + vw; var y1 = R.cam_y + vh
	# outskirts ground beyond the map edge, with lines every 230
	draw_rect(Rect2(x0, y0, x1 - x0, y1 - y0), Color("#55595f"))
	var lc = Color("#46494e")
	var gx = floor((x0 + 2000) / 230.0) * 230 - 2000
	while gx <= x1:
		draw_line(Vector2(gx, y0), Vector2(gx, y1), lc, 8.0); gx += 230
	var gy = floor((y0 + 2000) / 230.0) * 230 - 2000
	while gy <= y1:
		draw_line(Vector2(x0, gy), Vector2(x1, gy), lc, 8.0); gy += 230
	var i0 = int(max(0, floor(x0 / TS))); var i1 = int(min(tw - 1, floor(x1 / TS)))
	var j0 = int(max(0, floor(y0 / TS))); var j1 = int(min(tH - 1, floor(y1 / TS)))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var t = tiles.get(j * tw + i)
			if t != null: draw_texture_rect(t.tex, Rect2(i * TS - 8, j * TS - 8, TS + 16, TS + 16), false)
			else: draw_rect(Rect2(i * TS, j * TS, TS, TS), Color("#2b2e32"))

# track interface stubs used by shared code
func lat_pt(i, lat):
	var k = (i % N + N) % N
	return Vector2(P[k].x - TN[k].y * lat, P[k].y + TN[k].x * lat)
func ang(i): return atan2(TN[i].y, TN[i].x)
func in_sc(_p): return false
