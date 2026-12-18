extends "res://src/Ui.gd"
# Garage > Race > Arcade > Quick Race, as in the web game: World (W1 to W6, open worlds only), Track, Rivals (Easy, Medium, Hard).
# Race starts preRace(mkOffer(qr.d, qr.w, WORLDS[qr.w].tracks[qr.t], {quick: 1})), the Mission Briefing.

var row = 3   # 0 World, 1 Track, 2 Rivals, 3 Race
var qr

func _enter_tree():
	G = get_parent()

func _ready():
	qr = G.S.qr
	qr.w = int(min(qr.w, G.S.open))
	G.play_music("high-energy-rock")

func _process(_d):
	var n = nav()
	if n == -1: row = (row + 3) % 4
	elif n == 1: row = (row + 1) % 4
	elif n == 2 or n == -2:
		var d = 1 if n == 2 else -1
		if row == 0:
			var w = int(clamp(qr.w + d, 0, G.S.open))
			if w != qr.w:
				qr.w = w; qr.t = 0
		elif row == 1: qr.t = (qr.t + d + 3) % G.R.WORLDS[qr.w].tracks.size()
		elif row == 2: qr.d = int(clamp(qr.d + d, 0, 2))
	elif n == 3:
		if row == 3:
			G.sfx("pick", -4.0); G.store()
			G.show_brief(G.mkOffer(qr.d, qr.w, G.R.WORLDS[qr.w].tracks[qr.t], {"quick": 1})); return
		row = 3
	elif n == 4:
		G.sfx("click", -6.0); G.store(); G.show_title(); return
	if n != 0: G.sfx("click", -6.0)
	update()

func _draw():
	draw_rect(Rect2(0, 0, 640, 480), BG)
	draw_rect(Rect2(0, 0, 640, 46), Color(0, 0, 0, 0.35))
	txt(f("title", 24), Vector2(16, 32), "Quick Race", INK)
	var cs = G.fmt(G.S.money); var fc = f("title", 13)
	chip(Vector2(624 - fc.get_string_size(cs).x - 16, 12), cs, CASH)
	var trk = G.R.WORLDS[qr.w].tracks[qr.t]
	panel(Rect2(12, 58, 300, 360))
	track_map(Rect2(20, 66, 284, 220), trk)
	var td = G.D.tracks[trk]
	txt(f("title", 20), Vector2(24, 316), td.name, INK)
	txt(f("body", 16), Vector2(24, 338), "%s · %d Laps" % [G.R.WORLDS[qr.w].n, G.raceLaps(trk)], MUT)
	var sub = wrap(f("body", 15), G.R.WORLDS[qr.w].sub, 270)
	for i in sub.size(): txt(f("body", 15), Vector2(24, 362 + i * 17), sub[i], MUT)
	panel(Rect2(324, 58, 304, 360))
	txt(f("title", 20), Vector2(338, 88), "Quick Race", INK)
	var y = 108.0
	var rows = [["World", [], qr.w], ["Track", [], qr.t], ["Rivals", ["Easy", "Medium", "Hard"], qr.d]]
	for i in 6: rows[0][1].append("W%d" % (i + 1))
	for t in G.R.WORLDS[qr.w].tracks: rows[1][1].append(G.D.tracks[t].name)
	for ri in 3:
		var on = row == ri
		txt(f("body", 16), Vector2(338, y + 16), rows[ri][0], GOLD if on else MUT)
		var x = 338.0; var yy = y + 24
		var fb = f("body", 15)
		for k in rows[ri][1].size():
			var s = rows[ri][1][k]; var w = fb.get_string_size(s).x + 14
			if x + w > 618:
				x = 338.0; yy += 26
			var dis = ri == 0 and k > G.S.open
			var sel = k == rows[ri][2]
			draw_rect(Rect2(x, yy, w, 22), RED if sel else (Color(0.15, 0.16, 0.18) if dis else PAN2))
			if sel and on: draw_rect(Rect2(x, yy, w, 22), GOLD, false, 2.0)
			txt(fb, Vector2(x + 7, yy + 16), s, MUT if dis else INK)
			x += w + 5
		y = yy + 34
	var note = wrap(f("body", 15), "Half prize money. No ladder points. Just vibes.", 276)
	for i in note.size(): txt(f("body", 15), Vector2(338, y + 10 + i * 17), note[i], MUT)
	button(Rect2(470, 370, 146, 36), "Race", row == 3, true)
	txt(f("body", 14), Vector2(320, 452), "D-Pad Choose  ·  A Select  ·  B Back", Color(1, 1, 1, 0.45), 0.5)
