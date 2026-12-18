extends Node2D
# A Wreck Rally circuit. Geometry (samples, tangents, boost pads, jump ramps, shortcut, railway) comes from the
# web game's own buildTrack()/trackFeatures() run in Node (tools/build_tracks.js); the ground art is the web game's
# own painted canvas, baked in Chromium (tools/bake_tracks.js) and loaded as tiles.

var def = {}
var th = {}
var idx = 0
var P = PoolVector2Array()    # centreline samples (web T.pts x,y)
var TN = PoolVector2Array()   # unit tangents (web tx,ty)
var N = 0
var hw = 110.0
var sh = 50.0
var lim = 160.0
var grip = 1.0
var arena = false
var city = false
var W = 0; var H = 0
var cx = 0.0; var cy = 0.0
var pads = []     # [Vector2, angle]
var ramps = []
var fences = []
var sc = null     # shortcut {a, b, w}
var rail = null   # {p, a, S, lc, br}
var G

func build(main, i):
	G = main
	idx = i
	def = G.D.tracks[i]
	th = G.D.themes[def.th]
	var b = G.D.built[i]
	hw = float(def.hw); sh = float(def.sh); lim = hw + sh
	grip = float(def.get("grip", 1.0))
	arena = def.has("arena")
	N = int(b.N); W = int(b.W); H = int(b.H); cx = float(b.cx); cy = float(b.cy)
	P.resize(0); TN.resize(0)
	for q in b.pts:
		P.append(Vector2(q[0], q[1])); TN.append(Vector2(q[2], q[3]))
	for q in b.pads: pads.append([Vector2(q[0], q[1]), float(q[2])])
	for q in b.ramps: ramps.append([Vector2(q[0], q[1]), float(q[2])])
	for q in b.fences: fences.append([Vector2(q[0], q[1]), float(q[2])])
	if b.sc != null: sc = {"a": Vector2(b.sc.a[0], b.sc.a[1]), "b": Vector2(b.sc.b[0], b.sc.b[1]), "w": float(b.sc.w)}
	if b.rail != null: rail = {"p": Vector2(b.rail.x, b.rail.y), "a": float(b.rail.a), "S": float(b.rail.S), "lc": b.rail.lc, "br": b.rail.br}
	_tiles()

func _tiles():
	var info = G.D.trk[str(idx)]
	for t in info.tiles:
		var s = Sprite.new()
		s.texture = load("res://assets/trk/t%d_%d_%d.png" % [idx, t[0], t[1]])
		s.centered = false
		s.position = Vector2(t[0], t[1])
		add_child(s)

# Web lateral offset: x = p.x - p.ty*lat, y = p.y + p.tx*lat
func lat_pt(i, lat):
	var k = (i % N + N) % N
	return Vector2(P[k].x - TN[k].y * lat, P[k].y + TN[k].x * lat)

func ang(i): return atan2(TN[i].y, TN[i].x)

# web inSC(): inside the dirt shortcut
func in_sc(p):
	if sc == null: return false
	var ab = sc.b - sc.a
	var t = clamp((p - sc.a).dot(ab) / ab.length_squared(), 0, 1)
	return (p - sc.a - ab * t).length_squared() < pow(sc.w / 2.0, 2)
