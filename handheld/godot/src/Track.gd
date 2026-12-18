extends Node2D
# Builds a Wreck Rally circuit from the web game's track definition (same points, widths and themes)
# and answers "where on the track is this point" for cars.

const GROUND = {"desert": "sand", "city": "conc", "snow": "snow", "night": "grass", "lava": "dirt",
	"pit": "dirt", "waste": "dirt", "ice": "snow", "scifi": "conc", "void": "conc"}

var def = {}
var th = {}
var P = PoolVector2Array()   # centreline samples
var Nrm = PoolVector2Array() # left normals
var N = 0
var hw = 110.0
var sh = 50.0
var lim = 160.0
var grip = 1.0
var bounds = Rect2()
var G   # Main

func build(main, d):
	G = main
	def = d
	th = G.D.themes[d.th]
	hw = float(d.hw)
	sh = float(d.sh)
	lim = hw + sh
	grip = float(d.get("grip", 1.0))
	_sample(d.pts)
	_ground()
	_strip(-lim, lim, _col(th.sh), "dirt", 0.55)
	_strip(-hw, hw, _col(th.road).lightened(0.25), "asph", 1.0)
	if th.has("kerb"):
		_kerbs(_col(th.kerb[0]), _col(th.kerb[1]))
	else:
		_strip(hw - 6, hw, _col(th.line), "", 1.0)
		_strip(-hw, -hw + 6, _col(th.line), "", 1.0)
	_dashes(_col(th.line))
	_strip(lim, lim + 14, Color(0, 0, 0, 0.35), "", 1.0)
	_strip(-lim - 14, -lim, Color(0, 0, 0, 0.35), "", 1.0)
	_strip(lim - 9, lim, _col(th.wall), "", 1.0)
	_strip(-lim, -lim + 9, _col(th.wall), "", 1.0)
	_start_line()
	_deco()

func _col(h): return Color(h)

# Closed Catmull-Rom through the web game's points, resampled every ~16 units.
func _sample(pts):
	var raw = []
	var n = pts.size()
	for i in n:
		var p0 = _v(pts[(i - 1 + n) % n]); var p1 = _v(pts[i]); var p2 = _v(pts[(i + 1) % n]); var p3 = _v(pts[(i + 2) % n])
		for k in 40:
			var t = k / 40.0
			var t2 = t * t; var t3 = t2 * t
			raw.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	var total = 0.0
	for i in raw.size(): total += raw[i].distance_to(raw[(i + 1) % raw.size()])
	N = int(total / 16.0)
	var step = total / N
	var acc = 0.0; var j = 0; var want = 0.0
	P.resize(0)
	for i in N:
		want = i * step
		while acc + raw[j].distance_to(raw[(j + 1) % raw.size()]) < want and j < raw.size() - 1:
			acc += raw[j].distance_to(raw[(j + 1) % raw.size()])
			j += 1
		var segl = raw[j].distance_to(raw[(j + 1) % raw.size()])
		P.append(raw[j].linear_interpolate(raw[(j + 1) % raw.size()], clamp((want - acc) / max(segl, 0.001), 0, 1)))
	Nrm.resize(0)
	var mn = P[0]; var mx = P[0]
	for i in N:
		var t = (P[(i + 1) % N] - P[(i - 1 + N) % N]).normalized()
		Nrm.append(Vector2(t.y, -t.x))
		mn = Vector2(min(mn.x, P[i].x), min(mn.y, P[i].y)); mx = Vector2(max(mx.x, P[i].x), max(mx.y, P[i].y))
	bounds = Rect2(mn, mx - mn).grow(lim + 700)

func _v(a): return Vector2(a[0], a[1])

func tangent(i): return (P[(i + 1) % N] - P[i]).normalized()

func _tex(name):
	var t = load("res://assets/tex/%s.png" % name)
	t.flags = Texture.FLAG_REPEAT | Texture.FLAG_FILTER
	return t

func _ground():
	var g = Polygon2D.new()
	var b = bounds
	g.polygon = PoolVector2Array([b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)])
	g.texture = _tex(GROUND[def.th])
	g.texture_scale = Vector2(1.6, 1.6)
	g.color = _col(th.bg).lightened(0.15)
	add_child(g)

# A ribbon between two side offsets along the whole loop, one mesh (one draw call).
func _strip(a, b, col, texname, uvs, every = 1, alt = Color(), use_alt = false):
	var v = PoolVector2Array(); var uv = PoolVector2Array(); var cl = PoolColorArray()
	for i in range(0, N, every):
		var i2 = (i + every) % N
		var q = [P[i] + Nrm[i] * a, P[i] + Nrm[i] * b, P[i2] + Nrm[i2] * b, P[i2] + Nrm[i2] * a]
		var c = alt if use_alt and (i / every) % 2 == 1 else col
		for k in [0, 1, 2, 0, 2, 3]:
			v.append(q[k]); uv.append(q[k] / (256.0 * uvs)); cl.append(c)
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = cl
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi = MeshInstance2D.new()
	mi.mesh = m
	if texname != "": mi.texture = _tex(texname)
	add_child(mi)
	return mi

func _kerbs(c1, c2):
	_strip(hw - 10, hw, c1, "", 1.0, 2, c2, true)
	_strip(-hw, -hw + 10, c1, "", 1.0, 2, c2, true)

func _dashes(col):
	var v = PoolVector2Array(); var cl = PoolColorArray()
	col.a = 0.55
	for i in range(0, N - 2, 6):
		var q = [P[i] + Nrm[i] * -2.5, P[i] + Nrm[i] * 2.5, P[i + 2] + Nrm[i + 2] * 2.5, P[i + 2] + Nrm[i + 2] * -2.5]
		for k in [0, 1, 2, 0, 2, 3]:
			v.append(q[k]); cl.append(col)
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = cl
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi = MeshInstance2D.new()
	mi.mesh = m
	add_child(mi)

func _start_line():
	var n = 10
	var cw = hw * 2.0 / n
	var t = tangent(0)
	for row in 2:
		for k in n:
			var o = -hw + k * cw
			var p = Polygon2D.new()
			var base = P[0] + t * (row * cw)
			p.polygon = PoolVector2Array([base + Nrm[0] * o, base + Nrm[0] * (o + cw), base + Nrm[0] * (o + cw) + t * cw, base + Nrm[0] * o + t * cw])
			p.color = Color(0.95, 0.95, 0.95) if (k + row) % 2 == 0 else Color(0.08, 0.08, 0.08)
			add_child(p)
	# Grandstand and banners by the start, from the web game's atlas.
	# A grandstand each side, pushed out until none of its corners is near the road (start lines can sit on bends).
	for side in [-1, 1]:
		var s = atlas_sprite("tribF", 1.3)
		var half = Vector2(224, 112) * 1.3 * 0.5
		for out in range(105, 420, 25):
			var pos = P[N - 8] + Nrm[N - 8] * side * (lim + out)
			var ok = true
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(0, 0)]:
				var cp = pos + (corner * half).rotated(t.angle())
				for i in range(0, N, 2):
					if cp.distance_squared_to(P[i]) < (lim + 12) * (lim + 12):
						ok = false
						break
				if not ok: break
			if ok:
				s.position = pos
				s.rotation = t.angle() + (PI if side < 0 else 0.0)
				add_child(s)
				break
	for k in range(-14, 18, 4):
		var i = (k + N) % N
		for side in [-1, 1]:
			var b = atlas_sprite("barR" if (k / 4) % 2 == 0 else "barW", 0.5)
			b.position = P[i] + Nrm[i] * side * (lim + 22)
			b.rotation = tangent(i).angle()
			add_child(b)

func atlas_sprite(name, sc = 1.0):
	var r = G.D.atlas[name]
	var at = AtlasTexture.new()
	at.atlas = G.atlas_tex
	at.region = Rect2(r[0], r[1], r[2], r[3])
	var s = Sprite.new()
	s.texture = at
	s.scale = Vector2(sc, sc)
	return s

func _deco():
	var kinds = {"cactus": ["treeS"], "rock": ["rock1", "rock2", "rock3"], "pine": ["treeL", "treeS"], "tree": ["treeL", "treeS"],
		"wreck": ["tiresR", "tiresW"], "skull": ["rock3"], "tires": ["tiresR", "tiresW"], "lava": ["scorch"], "iceb": ["rock2"], "bldg": ["rock1"]}
	var rng = RandomNumberGenerator.new()
	rng.seed = hash(def.name)
	var placed = 0; var tries = 0
	while placed < 170 and tries < 2000:
		tries += 1
		var p = Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
		var clear = true
		for i in range(0, N, 6):
			if p.distance_squared_to(P[i]) < (lim + 95) * (lim + 95):
				clear = false
				break
		if not clear or p.distance_squared_to(P[0]) < 520 * 520: continue
		var d = th.deco[rng.randi() % th.deco.size()]
		var opts = kinds.get(d, ["rock1"])
		var s = atlas_sprite(opts[rng.randi() % opts.size()], rng.randf_range(0.7, 1.3))
		s.position = p
		s.rotation = rng.randf() * TAU
		add_child(s)
		placed += 1

# Nearest centreline sample. hint < 0: search everything; else search a window around hint.
# Returns {i, d}: sample index and signed side offset (left normal positive).
func nearest(p, hint):
	var best = 0; var bd = 1e20
	if hint < 0:
		for i in range(0, N, 2):
			var dd = p.distance_squared_to(P[i])
			if dd < bd:
				bd = dd
				best = i
		hint = best
	for k in range(-16, 32):
		var i = (hint + k + N) % N
		var dd = p.distance_squared_to(P[i])
		if dd < bd:
			bd = dd
			best = i
	return {"i": best, "d": (p - P[best]).dot(Nrm[best])}
