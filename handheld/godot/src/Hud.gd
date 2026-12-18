extends Control
# The race HUD at the web game's phone size (screen height under 520, HUD scale k = .72):
# speed streaks and vignette (speedFx), takedown bars, white flash, the canvas HUD (hudCv: speedo, damage diagram,
# weapon chips, position tower), the minimap, and the DOM HUD (place and lap box, health bar, cash, centre message).

var G; var R
const W = 640.0; const H = 480.0; const K = 0.72
var f_pos; var f_lap; var f_cash; var f_msg; var f_sp; var f_kmh; var f_tw; var f_chip; var f_fps
var mini = PoolVector2Array(); var mini_s = 1.0; var mini_wall = Color(); var mini_arena = false

func _ready():
	rect_size = Vector2(W, H)
	f_pos = G.font("title", 20); f_lap = G.font("title", 12); f_cash = G.font("title", 15); f_msg = G.font("title", 29)
	f_sp = G.font("title", int(round(17 * K))); f_kmh = G.font("title", int(round(8 * K))); f_tw = G.font("title", int(round(11.5 * K)))
	f_chip = G.font("title", int(round(13 * K))); f_fps = G.font("body", 14)
	var T = R.T
	mini_s = 84.0 / max(T.W, T.H)
	for i in range(0, T.N, 3): mini.append(T.P[i] * mini_s)
	if mini.size(): mini.append(mini[0])

func _process(_d): update()

func _skew(pos):   # the web HUD's italic / skewX(-16deg) look
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-0.287, 1), pos))

func _rrect(r, rad, c):
	rad = min(rad, min(r.size.x, r.size.y) / 2 - 0.5)
	if rad < 0.5: draw_rect(r, c); return
	var pts = PoolVector2Array()
	for q in 4:
		var cc = [Vector2(r.end.x - rad, r.position.y + rad), Vector2(r.end.x - rad, r.end.y - rad), Vector2(r.position.x + rad, r.end.y - rad), Vector2(r.position.x + rad, r.position.y + rad)][q]
		for i in 5:
			var a = -PI / 2 + q * PI / 2 + i / 4.0 * PI / 2
			pts.append(cc + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(pts, c)

func _txt(f, p, s, c, align = 0):
	var w = f.get_string_size(s).x
	draw_string(f, Vector2(p.x - w * align, p.y + f.get_ascent() / 2 - 1), s, c)

func _draw():
	var me = R.me; var o = R.o
	if R.demo: return
	var sp = Vector2(me.vx, me.vy).length()
	if not R.done:
		_speedFx(me, sp)
	if R.td != null and R.td.t > 0:
		draw_rect(Rect2(0, 0, W, H * 0.11), Color(0, 0, 0)); draw_rect(Rect2(0, H * 0.89, W, H * 0.11), Color(0, 0, 0))
	if R.flash > 0: draw_rect(Rect2(0, 0, W, H), Color(1, 1, 1, clamp(R.flash / 0.1, 0, 1) * 0.5))
	if R.done: return
	_hudCv(me, o, sp)
	_minimap(me)
	_dom(me, o)
	if G.settings.fps: _txt(f_fps, Vector2(W - 8, H - 14), "%d FPS" % Engine.get_frames_per_second(), Color(1, 1, 1, 0.7), 1)

# ---------------------------------------------------------------- web speedFx()
func _speedFx(me, sp):
	var nit = me.tbOn or me.dboost > 0
	var f = clamp((sp / me.spd - 0.55) / 0.5, 0, 1.1) + (0.6 if nit else 0.0)
	if not f > 0 or sp < 1: return
	var ux = me.vx / sp; var uy = me.vy / sp; var n = int(round(8 + 20 * min(1, f))); var D = max(W, H)
	# vignette: transparent inside .32 of the short side, colour at .72 of the long side
	var vc = Color(1, 120 / 255.0, 30 / 255.0, 0.22 * min(1, f)) if nit else Color(0, 0, 0, 0.28 * min(1, f))
	var r0 = min(W, H) * 0.32; var r1 = D * 0.72; var steps = 6
	for s in steps:
		var a0 = float(s) / steps; var a1 = float(s + 1) / steps
		var ra = lerp(r0, r1, a0); var rb = lerp(r0, r1, a1)
		var c0 = Color(vc.r, vc.g, vc.b, vc.a * a0); var c1 = Color(vc.r, vc.g, vc.b, vc.a * a1)
		for i in 32:
			var an0 = i / 32.0 * TAU; var an1 = (i + 1) / 32.0 * TAU; var c = Vector2(W / 2, H / 2)
			var u0 = Vector2(cos(an0), sin(an0)); var u1 = Vector2(cos(an1), sin(an1))
			draw_polygon(PoolVector2Array([c + u0 * ra, c + u1 * ra, c + u1 * rb, c + u0 * rb]), PoolColorArray([c0, c0, c1, c1]))
	var cs = [Color("#ffe7b0"), Color("#ffb020"), Color(1, 1, 1)] if nit else [Color(1, 1, 1)]
	for i in n:
		var a = R.rnd(TAU); var d = D * R.rnd(0.3, 0.62); var px = W / 2 + cos(a) * d; var py = H / 2 + sin(a) * d * 0.72; var l = R.rnd(40, 140) * min(1.3, f)
		var c = cs[i % cs.size()]; c.a = min(0.6, f * 0.42) * R.rnd(0.5, 1)
		draw_line(Vector2(px, py), Vector2(px - ux * l, py - uy * l), c, R.rnd(1, 3.2 if nit else 2.2))
	if nit: draw_rect(Rect2(0, 0, W, H), Color(1, 0.69, 0.125, 0.08 + 0.05 * sin(R.t * 40)))

# ---------------------------------------------------------------- web hudCv()
func _hudCv(me, o, sp):
	var k = K; var r = 38 * k; var x = W / 2; var y = H - r - 8; var A0 = PI * 0.75; var AS = PI * 1.5
	draw_circle(Vector2(x, y), r + 6, Color(0, 0, 0, 0.73))
	draw_arc(Vector2(x, y), r - 3, A0, A0 + AS, 40, Color("#3a4047"), 6 * k)
	var f = clamp(sp / (me.spd * 1.38), 0, 1)
	if f > 0: draw_arc(Vector2(x, y), r - 3, A0, A0 + AS * f, 40, Color("#ff5a3a") if f > 0.8 else Color("#e3261b"), 6 * k)
	var tf = clamp(me.turbo / me.tmax, 0, 1)
	if tf > 0: draw_arc(Vector2(x, y), r - 11 * k, A0, A0 + AS * tf, 32, Color("#7fc8ff"), 3 * k)
	var na = A0 + AS * f
	draw_line(Vector2(x, y), Vector2(x + cos(na) * (r - 9), y + sin(na) * (r - 9)), Color(1, 1, 1), 2.5)
	_txt(f_sp, Vector2(x, y + r * 0.42), str(int(round(sp * 0.42))), Color(1, 1, 1), 0.5)
	_txt(f_kmh, Vector2(x, y + r * 0.74), "KM/H", Color("#a3abb3"), 0.5)
	# damage diagram
	var dx = x - r - 30 * k; var dy = y + 2; var w = 18 * k; var h = 32 * k; var d = me.dent
	_rrect(Rect2(dx - w / 2 - 9, dy - h / 2 - 8, w + 18, h + 16), 6, Color(0, 0, 0, 0.73))
	draw_rect(Rect2(dx - w / 2, dy - h / 2, w, h * 0.22), _zc(d[0])); draw_rect(Rect2(dx - w / 2, dy + h * 0.28, w, h * 0.22), _zc(d[2]))
	draw_rect(Rect2(dx - w / 2, dy - h * 0.26, w * 0.3, h * 0.52), _zc(d[3])); draw_rect(Rect2(dx + w * 0.2, dy - h * 0.26, w * 0.3, h * 0.52), _zc(d[1]))
	draw_rect(Rect2(dx - w * 0.18, dy - h * 0.26, w * 0.36, h * 0.52), Color("#16181b"))
	for q in [[-1, -1, 0], [1, -1, 1], [-1, 1, 2], [1, 1, 3]]:
		draw_rect(Rect2(dx + q[0] * (w / 2 + 3) - 2, dy + q[1] * h * 0.3 - 4 * k, 4, 8 * k), Color("#cfd4da") if me.wh[q[2]] else Color("#e3261b"))
	_resHub(me, x, y, r, k)
	# position tower: on phones, the leader and the cars either side of you
	var L = R.standings()
	if R.city:   # the city tower lists only cars that matter (cops, targets, racers, angry gangs) plus you, when there are any
		var Lc = []
		for c in R.cars:
			if (c.alive and (c.cop or c.racer or (c.gang and R.gh.get(c.gz, 0) >= 2))) or c == me: Lc.append(c)
		L = Lc if Lc.size() > 1 else []
		if R.nav: R.nav.draw_gps(self)
	var rh = 17 * k; var tw = 112 * k; var tx = W - 12 - tw; var ty = 80.0
	var mi = L.find(me); var n = 0
	for i in L.size():
		if not (i == 0 or abs(i - mi) <= 1): continue
		var c = L[i]; var yy = ty + n * rh; var al = 1.0 if c.alive else 0.45
		draw_rect(Rect2(tx, yy, tw, rh - 2), Color(0.76, 0.106, 0.07, al) if c.player else Color(0, 0, 0, 0.67 * al))
		var cc = Color(c.col); cc.a = al
		draw_rect(Rect2(tx + 18 * k, yy + 3, 8 * k, rh - 8), cc)
		_txt(f_tw, Vector2(tx + 5 * k, yy + rh / 2), str(i + 1), Color(1, 1, 1, al))
		_txt(f_tw, Vector2(tx + 31 * k, yy + rh / 2), c.cname.split(" ")[0].substr(0, 9), Color(1, 1, 1, al))
		n += 1

func _zc(v): return Color("#8fdc6a") if v < 0.25 else (Color("#ffc23a") if v < 0.6 else Color("#e3261b"))

# web resHub(): weapon chips beside the speedo
func _resHub(me, x, y, r, k):
	var it = []
	it.append(["ammo", ("HOT" if me.hot > 0 else "∞") if me.ammo == INF else str(int(me.ammo)), Color("#ffd23f") if me.ammo > 0 else Color("#e3261b")])
	if me.rk > 0: it.append(["rk", str(me.rk), Color("#ff6a5a")])
	if me.mines > 0: it.append(["mine", str(me.mines), Color("#ffd23f")])
	if me.spT != "" and me.spN > 0:
		var s = ""
		if me.spMax: s = "ON" if me.flT > 0 else (str(int(ceil(me.spCD))) + "s" if me.spCD > 0 else "GO")
		elif me.spT == "flame": s = "%.1f" % max(0, me.spN)
		else: s = str(int(me.spN))
		it.append(["sp", s, Color("#c084ff")])
	it.append(["nitro", clamp(me.turbo / me.tmax, 0, 1), Color("#ff8a2a")])
	var cw = 44 * k; var ch = 30 * k; var g = 4 * k; var px = x + r + 14 * k; var py = y - ch / 2
	for q in it:
		_rrect(Rect2(px, py, cw, ch), 6, Color(0, 0, 0, 0.73))
		var ix = px + 11 * k; var iy = py + ch / 2; var c = q[2]
		if q[0] == "ammo":
			for i in [-1, 0, 1]:
				draw_rect(Rect2(ix + i * 4 * k - 1.5 * k, iy - 5 * k, 3 * k, 10 * k), c)
				draw_circle(Vector2(ix + i * 4 * k, iy - 5 * k), 1.5 * k, c)
		elif q[0] == "rk":
			draw_colored_polygon(PoolVector2Array([Vector2(ix, iy - 8 * k), Vector2(ix + 4 * k, iy - 2 * k), Vector2(ix + 4 * k, iy + 6 * k), Vector2(ix - 4 * k, iy + 6 * k), Vector2(ix - 4 * k, iy - 2 * k)]), c)
		elif q[0] == "mine":
			draw_circle(Vector2(ix, iy), 4.5 * k, c)
			for a in 8:
				var t = a / 8.0 * TAU
				draw_line(Vector2(ix + cos(t) * 4 * k, iy + sin(t) * 4 * k), Vector2(ix + cos(t) * 7.5 * k, iy + sin(t) * 7.5 * k), c, 1.6 * k)
		elif q[0] == "sp":
			draw_colored_polygon(PoolVector2Array([Vector2(ix + 2 * k, iy - 8 * k), Vector2(ix - 4 * k, iy + 1 * k), Vector2(ix, iy + 1 * k), Vector2(ix - 2 * k, iy + 8 * k), Vector2(ix + 4 * k, iy - 1 * k), Vector2(ix, iy - 1 * k)]), c)
		else:
			draw_polyline(PoolVector2Array([Vector2(ix - 5 * k, iy - 5 * k), Vector2(ix, iy), Vector2(ix - 5 * k, iy + 5 * k)]), c, 2.4 * k)
			draw_polyline(PoolVector2Array([Vector2(ix + 1 * k, iy - 5 * k), Vector2(ix + 6 * k, iy), Vector2(ix + 1 * k, iy + 5 * k)]), c, 2.4 * k)
		if q[0] == "nitro":
			var bx = px + 21 * k; var bw = cw - 26 * k
			draw_rect(Rect2(bx, iy - 4 * k, bw, 8 * k), Color("#2a2d33"))
			draw_rect(Rect2(bx, iy - 4 * k, bw * q[1], 8 * k), Color("#ffe070") if me.tbOn else c)
		else:
			_txt(f_chip, Vector2(px + 21 * k, iy + 1), q[1], Color(1, 1, 1))
		px += cw + g

# ---------------------------------------------------------------- the minimap (render())
func _minimap(me):
	if R.city:
		if R.nav: R.nav.draw_minimap(self)
		return
	var T = R.T; var s = mini_s; var x0 = 16.0; var y0 = 74.0
	_rrect(Rect2(x0 - 8, y0 - 8, T.W * s + 16, T.H * s + 16), 10, Color(0, 0, 0, 0.53))
	draw_set_transform(Vector2(x0, y0), 0, Vector2.ONE)
	if T.arena: draw_arc(Vector2(T.cx, T.cy) * s, T.lim * s, 0, TAU, 48, Color(1, 1, 1, 0.67), 2.0)
	elif mini.size() > 1: draw_polyline(mini, Color(1, 1, 1, 0.67), 4.0, true)
	for c in R.cars:
		var p = Vector2(c.x, c.y) * s
		draw_circle(p, 5 if c.player else 3.5, Color(c.col) if c.alive else Color("#444444"))
		if c.player: draw_arc(p, 5, 0, TAU, 16, Color(1, 1, 1), 1.5)
	draw_set_transform(Vector2(), 0, Vector2.ONE)

# ---------------------------------------------------------------- the DOM HUD (hud()) and #msg
func _dom(me, o):
	var rt = int(max(0, R.t - 3.4)); var tm = "%d:%02d" % [rt / 60, rt % 60]
	var ps; var lap
	if R.city:   # web hud(): heat in #pos, Free Roam in #lap
		ps = "All Good"
		if R.heat:
			ps = "Tank Time " if R.heat >= 5 else ("Chopper " if R.heat >= 4 else "Mad ")
			for i in R.heat: ps += "!"
		lap = "Free Roam · " + tm
	else:
		var st = R.standings(); var p = st.find(me) + 1
		ps = str(p) + ["st", "nd", "rd", "th"][min(p, 4) - 1]
		lap = "Lap %d/%d · %s" % [min(R.laps, me.lap + 1), R.laps, tm]
	var bw = max(f_pos.get_string_size(ps).x, f_lap.get_string_size(lap).x) + 28
	draw_colored_polygon(PoolVector2Array([Vector2(12, 10), Vector2(12 + bw, 10), Vector2(12 + bw - 10, 50), Vector2(12, 50)]), Color(0, 0, 0, 0.67))
	_skew(Vector2(22, 26)); _txt(f_pos, Vector2(), ps, Color("#f1ece1"))
	draw_set_transform(Vector2(), 0, Vector2.ONE)
	_txt(f_lap, Vector2(22, 41), lap, Color("#a3abb3"))
	# health bar (skewed, segmented) and cash, centred
	var hw = 240.0; var hx = W / 2 - hw / 2; var hy = 14.0
	var hp = max(0, round(me.hp / me.maxHp * 100))
	_skew(Vector2(hx, hy))
	draw_rect(Rect2(0, 0, hw, 11), Color(0, 0, 0, 0.67))
	var fill = (hw - 3) * hp / 100.0; var hc = Color("#8fdc6a") if hp > 50 else (Color("#ffc23a") if hp > 25 else Color("#e3261b"))
	var sx = 0.0
	while sx < fill:
		draw_rect(Rect2(1.5 + sx, 1.5, min(9, fill - sx), 8), hc); sx += 11
	draw_rect(Rect2(0, 0, hw, 11), Color(1, 1, 1, 0.33), false, 1.5)
	draw_set_transform(Vector2(), 0, Vector2.ONE)
	var cash = G.fmt(R.cash + R.kc + R.bank - R.sm if R.city else R.cash + R.kc)
	_txt(f_cash, Vector2(W / 2 + 1, 36 + 2), cash, Color(0, 0, 0), 0.5)
	_txt(f_cash, Vector2(W / 2, 36), cash, Color("#8fdc6a"), 0.5)
	# centre message
	if R.msg != "" and R.msg_t > 0:
		var m = R.msg.to_upper(); var mw = f_msg.get_string_size(m).x + 40; var my = H * 0.13 + 20
		var bx = W / 2 - mw / 2
		draw_polygon(PoolVector2Array([Vector2(bx, my - 18), Vector2(bx + mw * 0.18, my - 18), Vector2(bx + mw * 0.18, my + 20), Vector2(bx, my + 20)]),
			PoolColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.67), Color(0, 0, 0, 0.67), Color(0, 0, 0, 0)]))
		draw_rect(Rect2(bx + mw * 0.18, my - 18, mw * 0.64, 38), Color(0, 0, 0, 0.67))
		draw_polygon(PoolVector2Array([Vector2(bx + mw * 0.82, my - 18), Vector2(bx + mw, my - 18), Vector2(bx + mw, my + 20), Vector2(bx + mw * 0.82, my + 20)]),
			PoolColorArray([Color(0, 0, 0, 0.67), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.67)]))
		var col = Color("#ff6a5a") if R.msg_cls == "bad" else (Color("#ffd84a") if R.msg_cls == "good" else Color(1, 1, 1))
		var sh = Color(0, 0, 0) if R.msg_cls != "" else Color("#96140c")
		_skew(Vector2(W / 2, my + 4)); _txt(f_msg, Vector2(0, 0), m, sh, 0.5)
		_skew(Vector2(W / 2, my)); _txt(f_msg, Vector2(0, 0), m, col, 0.5)
		draw_set_transform(Vector2(), 0, Vector2.ONE)
