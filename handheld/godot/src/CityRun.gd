extends Node2D
# Scrap City's per-visit run state, ported from the web game: the city parts of startRace(), mkCiv(), cityPut(),
# the update() city branch (districts, despawn, parkStream, worldUpdate, geyserUpdate, lampsKnock, furnStream, traffic
# top-up) and lightsDraw() (this node draws the traffic lights, in the web's place in render()).

const CIVCOL = ["#9aa3ad", "#c9c2a8", "#6f8fb0", "#b08a6f", "#7fa37a", "#d8d8d8"]
const JUNKCOL = ["#7a4a2a", "#6b6f73", "#8a5a2a", "#4a5a3a", "#5a3a2a", "#8a8f94"]
const AMBS2 = ["#454d70", "#363d5a"]    # web AMBS[2] (night: dry, rain); the city is locked to night
const ZA = {6: "#e0b070", 7: "#e8f4ff", 8: "#7a8ad8", 9: "#d86a40", 10: "#9a6ad8"}
const LCOL = ["#3fdc6a", "#ffc23a", "#ff3b2f"]

var R; var T; var G
var zone = null
var psT = 0.0; var fsT = 0.0; var wxT = 0.0
var ambFrom = null; var ambK = 1.0
var geys = []
var lamp_b = {}; var spot_b = {}; var furn_b = {}
# parkStream and furnStream visit only the spots and street items near the player (the web loops over all 4,234
# and 2,238; the far ones have nothing to do: a parked car is removed past 2,100, furniture past 1,400)     # web T.q('l', ...) buckets (600 px)

func setup(race):
	R = race; T = race.T; G = race.G
	# per-visit state on the shared (cached) city data
	for l in T.C.lamps: l.erase("down")
	for f in T.C.furn:
		f.erase("p"); f.erase("broken")
	for s in T.C.pspots:
		s.erase("car"); s.erase("gone"); s.erase("gT")
	for l in T.C.lamps: _bk(lamp_b, l)
	for q in T.C.pspots: _bk(spot_b, q)
	for q in T.C.furn: _bk(furn_b, q)

func _bk(B, o):
	var k = Vector2(floor(o.x / 600), floor(o.y / 600))
	if not B.has(k): B[k] = []
	B[k].append(o)

func _near(B, x, y, r):
	var o = []
	for j in range(floor((y - r) / 600), floor((y + r) / 600) + 1):
		for i in range(floor((x - r) / 600), floor((x + r) / 600) + 1):
			var b = B.get(Vector2(i, j))
			if b: o += b
	return o

func q_lamps(x0, y0, x1, y1):
	var o = []
	for j in range(floor(y0 / 600), floor(y1 / 600) + 1):
		for i in range(floor(x0 / 600), floor(x1 / 600) + 1):
			var b = lamp_b.get(Vector2(i, j))
			if b: o += b
	return o

# web mkCiv(small, ci0, col0)
func mkCiv(small = false, ci0 = null, col0 = null):
	var vt = 1.0 if small else randf(); var bus = vt < 0.09; var trk = not bus and vt < 0.18
	var ci = ci0 if ci0 != null else (6 if bus else (2 if trk else R.pick([0, 0, 5, 6, 1, 2])))
	var sp = G.R.CARS[ci]
	var d = {"cname": "", "civ": true, "slug": G.slug(sp.name),
		"col": R.pick(["#f2c230", "#2f6fb8", "#e8e2d4"]) if bus else (R.pick(["#e8e2d4", "#3f7a4a", "#b8452f", "#55595f"]) if trk else (col0 if col0 else R.pick(CIVCOL))),
		"l": 82 if bus else (70 if trk else sp.l), "w": 30 if bus else (29 if trk else sp.w),
		"spd": R.rnd(115, 145) if bus else (R.rnd(125, 160) if trk else R.rnd(150, 210)), "acc": 110 if bus or trk else 160,
		"grip": 8.0, "turn": 2.4 if bus else 3.0, "maxHp": 80 if bus else (62 if trk else 26), "ai": R.mkBrain(), "ci": ci}
	if bus or trk: d.cir = [-0.34, 0, 0.34]
	d.ai.peace = 1e9; d.ai.care = 1.3
	return R.mkCar(d)

# web cityPut(c, minD, maxD)
func cityPut(c, minD, maxD = 1800):
	var m = R.me; var p = T.lanePt({"x": m.x, "y": m.y, "d": minD, "max": maxD})
	c.x = p[0]; c.y = p[1]; c.a = p[2]; c.vx = 0.0; c.vy = 0.0; c.seg = 0
	c.ai.erase("wp"); c.ai.erase("dir")
	c.locate(true)
	if not R.cars.has(c): R.add_car(c)

# web roadPt()
func roadPt():
	var m = R.me
	var p = T.lanePt({"x": m.x, "y": m.y, "d": 0, "max": 2600}) if m else T.lanePt()
	return Vector2(p[0], p[1])

# the city parts of startRace(): traffic, pumps, block props, then placement
func start_cars():
	for j in 18: R.cars.append(mkCiv())
	for q in T.C.pumps:
		var p = R.mkProp("pump", q.x, q.y); p.a = 0.0; R.props.append(p)
	for b in T.C.blocks:
		for q in b.get("cones", []): R.props.append(R.mkProp(q[2], q[0], q[1]))

func place(c):
	var L = T.L; var x0 = (L.NXc[L.BX] + L.NXc[L.BX + 1]) / 2.0
	if c.player:
		c.x = x0; c.y = L.NYc[L.BY] + 70; c.a = 0.0
	else:
		var p = T.lanePt({"x": x0, "y": L.NYc[L.BY], "d": 400, "max": 1800})
		c.x = p[0]; c.y = p[1]; c.a = p[2]
	c.seg = 0; c.locate(true)

# web mixC
static func mixC(a, b, k):
	var A = Color(a); var B = Color(b)
	return "#" + Color(round(lerp(A.r * 255, B.r * 255, k)) / 255.0, round(lerp(A.g * 255, B.g * 255, k)) / 255.0, round(lerp(A.b * 255, B.b * 255, k)) / 255.0).to_html(false)

# ------------------------------------------------------------------ the update() city branch (after the countdown)
func step(dt):
	var m = R.me
	var zn = T.zoneAt(m.x, m.y)
	if zn != zone:
		if zone != null and (zn >= 6 or zone >= 6):
			ambFrom = T.th.amb; ambK = 0.0
		zone = zn; R.zone = zn
		var disc = G.S.get("disc", [])
		if not disc.has(zn) and R.t > 2:
			disc.append(zn); G.S.disc = disc; G.S.money += 500; R.cg("New Districts", 500, true); G.store()
			R.say(T.zones[zn], 1.6, "good", 1); R.pop(m.x, m.y - 50, "NEW DISTRICT +$500", "#8fdc6a"); R.sfx("cash", 0.55, R.rnd(0.95, 1.05), 0.1)
		else: R.say(T.zones[zn], 1.6, "", 1)
	# heat decay (heat itself is raised by civ wrecks and ped hits)
	R.heatT += dt
	if R.heatT > (32 if R.heat >= 4 else 25) and R.heat > 0:
		R.heat -= 1; R.heatT = 0.0
		if R.heat == 3: R.say("They Called Off The Chopper", 1.2, "good", 2)
	# despawn
	var keep = []
	for c in R.cars:
		var k = true
		if not (c.player or c.spot != null or c.keep or c.racer):
			var d2 = pow(c.x - m.x, 2) + pow(c.y - m.y, 2)
			k = d2 < pow(2300 if c.civ else 3200, 2) if c.alive else d2 < 1400 * 1400
		if k: keep.append(c)
		else: R.drop_car(c)
	R.cars = keep
	psT -= dt
	if psT <= 0:
		psT = 0.4; parkStream()
	R.peds.step(dt)
	worldUpdate(dt)
	geyserUpdate(dt)
	lampsKnock()
	if R.nav: R.nav.step(dt)
	fsT -= dt
	if fsT <= 0:
		fsT = 0.5; furnStream()
	var n = 0
	for c in R.cars:
		if c.civ and c.alive and not c.parked: n += 1
	if n < 18: cityPut(mkCiv(), 700, 1700)

# web parkStream() (every 0.4 s)
func parkStream():
	var m = R.me; var vw = 320 / R.cam_z + 120; var vh = 240 / R.cam_z + 120
	for s in _near(spot_b, m.x, m.y, 2700):
		var d2 = pow(s.x - m.x, 2) + pow(s.y - m.y, 2)
		var off = abs(s.x - R.cam_x) > vw or abs(s.y - R.cam_y) > vh
		if s.get("gone", false) and s.get("gT") != null and R.t - s.gT > 40 and off:
			s.gone = false; s.gT = null
		var c = s.get("car")
		if c != null:
			if not c.alive:
				s.gone = true; s.gT = R.t; c.spot = null; s.car = null
			elif d2 > 2100 * 2100 or not R.cars.has(c):
				if R.cars.has(c) and c.parked:
					R.cars.erase(c); R.drop_car(c)
				s.car = null
		elif not s.get("gone", false) and d2 < 1600 * 1600 and off and randf() < 0.6:
			var nc = mkCiv(true, null, R.pick(JUNKCOL) if s.get("junk", false) else null); nc.parked = true; nc.x = s.x; nc.y = s.y; nc.a = s.a; nc.seg = 0; nc.spot = s; s.car = nc
			if s.get("junk", false):
				nc.junk = true; nc.maxHp = 10.0; nc.hp = 10.0
				nc.dent = [R.rnd(0.1, 0.5), R.rnd(0.1, 0.5), R.rnd(0.1, 0.5), R.rnd(0.1, 0.5)]
			R.add_car(nc)

# web furnStream() (every 0.5 s)
func furnStream():
	var m = R.me
	for f in _near(furn_b, m.x, m.y, 2000):
		var d2 = pow(f.x - m.x, 2) + pow(f.y - m.y, 2)
		var p = f.get("p")
		if p != null:
			if p.dead:
				f.p = null; f.broken = true
			elif d2 > 1400 * 1400:
				p.dead = true; f.p = null
		elif not f.get("broken", false) and d2 < 1050 * 1050:
			var np = R.mkProp(f.k, f.x, f.y); np.a = f.a; np.f = f; f.p = np; R.props.append(np)

# web worldUpdate(): the city is locked to night, so only the weather toggles and the ambient mix run
func worldUpdate(dt):
	wxT += dt
	if wxT > 120:
		wxT = 0.0
		if randf() < 0.4:
			T.rain = not T.rain; T.grip = 0.86 if T.rain else 1.0
			R.say("Rain Rolling In" if T.rain else "Rain Clearing Up", 1.3, "", 1); ambFrom = T.th.amb; ambK = 0.0
	var base = AMBS2[1 if T.rain else 0]
	var target = mixC(base, ZA[zone], 0.5) if zone != null and zone >= 6 else base
	if ambK < 1:
		ambK = min(1, ambK + dt / 8); T.th.amb = mixC(ambFrom, target, ambK)
	else: T.th.amb = target

# web geyserUpdate()
func geyserUpdate(dt):
	if geys.empty(): return
	for g in geys:
		g.t -= dt
		for k in 3: R.part(5, g.x + R.rnd(-4, 4), g.y + R.rnd(-4, 4), R.rnd(-50, 50), R.rnd(-50, 50), R.rnd(0.4, 0.8), R.rnd(4, 8), R.pick(["#bfe6ff", "#7fc8ff", "#ffffff"]))
		for c in R.cars:
			if c.alive and pow(c.x - g.x, 2) + pow(c.y - g.y, 2) < 26 * 26:
				c.vx += (c.x - g.x) * 4 * dt; c.vy += (c.y - g.y) * 4 * dt; c.av += R.rnd(-2, 2) * dt
	var k = []
	for g in geys:
		if g.t > 0: k.append(g)
	geys = k

# web lampsKnock()
func lampsKnock():
	var m = R.me; var sp = Vector2(m.vx, m.vy).length()
	if sp < 100 or not m.alive: return
	for l in q_lamps(m.x - 60, m.y - 60, m.x + 60, m.y + 60):
		if l.has("down"): continue
		if pow(l.x - m.x, 2) + pow(l.y - m.y, 2) < pow(m.r + 6, 2):
			l.down = atan2(m.vy, m.vx) + R.rnd(-0.4, 0.4); R.sparks(l.x, l.y, 10); R.sfx_wall(0.6); R.cam_sh(3); m.vx *= 0.86; m.vy *= 0.86

# web lightState()
func lightState(n, axis):
	var tt = fmod(R.t + n.off, 12.0)
	if axis == 0: return 0 if tt < 5 else (1 if tt < 6 else 2)
	return 0 if (tt >= 6 and tt < 11) else (1 if tt >= 11 else 2)

func refresh(): update()

# web lightsDraw()
func _draw():
	var L = T.L; var vw = 320 / R.cam_z; var vh = 240 / R.cam_z
	for n in T.C.lights:
		if abs(n.x - R.cam_x) > vw + 60 or abs(n.y - R.cam_y) > vh + 60: continue
		var rw = L.RWX[n.i] / 2.0 + 10; var rh = L.RWY[n.j] / 2.0 + 10
		for q in [[1, -1, 0], [-1, 1, 0], [-1, -1, 1], [1, 1, 1]]:
			var st = lightState(n, q[2]); var p = Vector2(n.x + q[0] * rw, n.y + q[1] * rh)
			draw_rect(Rect2(p.x - 5, p.y - 5, 10, 10), Color("#14100c"))
			draw_circle(p, 3.4, Color(LCOL[st]))
