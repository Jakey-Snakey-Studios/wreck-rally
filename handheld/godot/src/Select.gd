extends Control
# Garage: pick a car (left/right), then a track. Mirrors the web game's Garage screen styling.

var G
var step = 0          # 0 car, 1 track
var skip = 1
var tex_cache = {}
var track_lines = {}

func _enter_tree():
	G = get_parent()
	rect_size = Vector2(640, 480)

func _process(_d):
	if skip > 0:
		skip -= 1
		return
	var n = G.PLAYER_CARS.size() if step == 0 else G.RACE_TRACKS.size()
	if Input.is_action_just_pressed("left") or Input.is_action_just_pressed("right"):
		var d = 1 if Input.is_action_just_pressed("right") else -1
		if step == 0: G.pick_car = (G.pick_car + d + n) % n
		else: G.pick_track = (G.pick_track + d + n) % n
		G.sfx("click", -6.0)
		update()
	elif Input.is_action_just_pressed("accept"):
		G.sfx("pick", -4.0)
		if step == 0:
			step = 1; update()
		else:
			G.store()
			G.start_race()
	elif Input.is_action_just_pressed("back"):
		G.sfx("click", -6.0)
		if step == 1:
			step = 0; update()
		else:
			G.show_title()

func _tex(path):
	if not tex_cache.has(path): tex_cache[path] = load(path)
	return tex_cache[path]

func _draw():
	draw_rect(Rect2(0, 0, 640, 480), Color("#1b1f24"))
	for k in range(-480, 640, 26):
		draw_line(Vector2(k, 480), Vector2(k + 480, 0), Color(1, 1, 1, 0.018), 9.0)
	draw_rect(Rect2(0, 0, 640, 58), Color("#141619"))
	var ft = G.font("title", 32)
	draw_string(ft, Vector2(22, 42), "GARAGE", Color(1, 1, 1))
	draw_rect(Rect2(0, 58, 640, 3), Color("#e3261b"))
	var fb = G.font("body", 18)
	var stp = "Pick Your Car" if step == 0 else "Pick A Track"
	draw_string(fb, Vector2(618 - fb.get_string_size(stp).x, 38), stp, Color("#ffc21a"))
	if step == 0: _draw_car()
	else: _draw_track()
	var hint = "A  Choose        B  Back        < >  Browse"
	var fh = G.font("light", 16)
	draw_string(fh, Vector2((640 - fh.get_string_size(hint).x) * 0.5, 466), hint, Color(1, 1, 1, 0.6))

func _arrows(y):
	var f = G.font("title", 34)
	draw_string(f, Vector2(14, y), "<", Color(1, 1, 1, 0.8))
	draw_string(f, Vector2(606, y), ">", Color(1, 1, 1, 0.8))

func _draw_car():
	var c = G.cars_by_name[G.PLAYER_CARS[G.pick_car]]
	var img = _tex("res://assets/garage/%s.png" % c.slug)
	var sz = img.get_size()
	var sc = min(300.0 / sz.x, 190.0 / sz.y)
	var r = Rect2(Vector2(170 - sz.x * sc * 0.5, 190 - sz.y * sc * 0.5), sz * sc)
	draw_rect(Rect2(40, 250, 260, 14), Color(0, 0, 0, 0.35))
	draw_texture_rect(img, r, false)
	_arrows(205)
	var ft = G.font("title", 30)
	draw_string(ft, Vector2(330, 112), c.name.to_upper(), Color("#e3261b"))
	var fl = G.font("light", 17)
	draw_string(fl, Vector2(330, 138), c.get("blurb", ""), Color(1, 1, 1, 0.8))
	var stats = [["Speed", (c.spd - 300.0) / 230.0], ["Accel", (c.acc - 230.0) / 190.0], ["Grip", (c.grip - 6.5) / 3.0], ["Armor", (c.hp - 70.0) / 240.0]]
	var fb = G.font("body", 18)
	for k in stats.size():
		var y = 170 + k * 34
		draw_string(fb, Vector2(330, y + 15), stats[k][0], Color(1, 1, 1))
		draw_rect(Rect2(410, y + 2, 200, 14), Color("#2b3138"))
		draw_rect(Rect2(410, y + 2, 200 * clamp(stats[k][1], 0.05, 1.0), 14), Color("#ffc21a"))
	var fs = G.font("light", 16)
	draw_string(fs, Vector2(330, 318), "Car %d of %d" % [G.pick_car + 1, G.PLAYER_CARS.size()], Color(1, 1, 1, 0.5))
	# the other cars as a strip of top-down sprites
	for k in G.PLAYER_CARS.size():
		var d = G.cars_by_name[G.PLAYER_CARS[k]]
		var t = _tex("res://assets/cars/%s.png" % d.slug)
		var s = t.get_size() * 0.5
		var cx = 70 + k * 100
		if k == G.pick_car: draw_rect(Rect2(cx - 44, 352, 88, 70), Color("#e3261b"), false, 3.0)
		draw_texture_rect(t, Rect2(Vector2(cx - s.x * 0.5, 387 - s.y * 0.5), s), false, Color(1, 1, 1, 1.0 if k == G.pick_car else 0.55))

func _poly(tdef):
	if track_lines.has(tdef.name): return track_lines[tdef.name]
	var pts = tdef.pts
	var n = pts.size()
	var out = PoolVector2Array()
	for i in n:
		var p0 = _v(pts[(i - 1 + n) % n]); var p1 = _v(pts[i]); var p2 = _v(pts[(i + 1) % n]); var p3 = _v(pts[(i + 2) % n])
		for k in 10:
			var t = k / 10.0
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	out.append(out[0])
	track_lines[tdef.name] = out
	return out

func _v(a): return Vector2(a[0], a[1])

func _draw_track():
	var t = G.tracks_by_name[G.RACE_TRACKS[G.pick_track]]
	var th = G.D.themes[t.th]
	var box = Rect2(40, 84, 330, 250)
	draw_rect(box, Color(th.bg))
	draw_rect(box, Color(0, 0, 0, 0.15))
	var pl = _poly(t)
	var mn = pl[0]; var mx = pl[0]
	for p in pl:
		mn = Vector2(min(mn.x, p.x), min(mn.y, p.y)); mx = Vector2(max(mx.x, p.x), max(mx.y, p.y))
	var sc = min((box.size.x - 50) / (mx.x - mn.x), (box.size.y - 50) / (mx.y - mn.y))
	var off = box.position + box.size * 0.5 - (mn + mx) * 0.5 * sc
	var q = PoolVector2Array()
	for p in pl: q.append(p * sc + off)
	draw_polyline(q, Color(th.wall), t.hw * 2.0 * sc + 8, true)
	draw_polyline(q, Color(th.road).lightened(0.2), t.hw * 2.0 * sc, true)
	draw_circle(q[0], 6, Color(1, 1, 1))
	_arrows(225)
	var ft = G.font("title", 28)
	draw_string(ft, Vector2(390, 118), t.name.to_upper(), Color("#e3261b"))
	var fb = G.font("body", 18)
	var best = G.save.best.get(t.name, 0.0)
	var rows = [["Laps", str(t.laps)], ["Terrain", t.th.capitalize()], ["Grip", "Icy" if t.get("grip", 1.0) < 1.0 else "Normal"],
		["Best Lap", _fmt(best) if best > 0 else "None Yet"]]
	for k in rows.size():
		draw_string(fb, Vector2(390, 160 + k * 30), rows[k][0], Color(1, 1, 1, 0.6))
		draw_string(fb, Vector2(490, 160 + k * 30), rows[k][1], Color(1, 1, 1))
	var car = G.PLAYER_CARS[G.pick_car]
	draw_string(G.font("light", 16), Vector2(390, 300), "Driving: " + car, Color("#ffc21a"))
	var fs = G.font("light", 16)
	draw_string(fs, Vector2(40, 360), "Track %d of %d" % [G.pick_track + 1, G.RACE_TRACKS.size()], Color(1, 1, 1, 0.5))
	draw_string(G.font("body", 18), Vector2(40, 410), "Five rivals. Three laps. Anything goes.", Color(1, 1, 1, 0.85))

static func _fmt(s):
	return "%d:%05.2f" % [int(s / 60), fmod(s, 60.0)]
