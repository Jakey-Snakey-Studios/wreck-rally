extends Control
# Results: the finishing order, times, best laps and wrecks, then Race Again / Garage / Title.

var G
var res = {}
var menu

func _enter_tree():
	G = get_parent()
	rect_size = Vector2(640, 480)

func _ready():
	menu = preload("res://src/Menu.gd").new()
	menu.setup(G, ["Race Again", "Garage", "Title"], 190, 36)
	menu.rect_position = Vector2(225, 334)
	menu.gap = 6
	menu.connect("chosen", self, "_on_choose")
	add_child(menu)
	G.play_music("high-energy-rock")

func _on_choose(i):
	match i:
		0: G.start_race()
		1: G.show_select()
		2: G.show_title()

func _draw():
	draw_rect(Rect2(0, 0, 640, 480), Color("#1b1f24"))
	for k in range(-480, 640, 26):
		draw_line(Vector2(k, 480), Vector2(k + 480, 0), Color(1, 1, 1, 0.018), 9.0)
	draw_rect(Rect2(0, 0, 640, 58), Color("#141619"))
	draw_string(G.font("title", 32), Vector2(22, 42), "RESULTS", Color(1, 1, 1))
	var fb = G.font("body", 18)
	var tn = res.get("track", "")
	draw_string(fb, Vector2(618 - fb.get_string_size(tn).x, 38), tn, Color("#ffc21a"))
	draw_rect(Rect2(0, 58, 640, 3), Color("#e3261b"))
	var pos = res.get("pos", 6)
	var head = ["You Won", "Second Place", "Third Place", "Fourth Place", "Fifth Place", "Sixth Place"][clamp(pos - 1, 0, 5)]
	var ft = G.font("title", 30)
	draw_string(ft, Vector2(24, 98), head.to_upper(), Color("#ffc21a") if pos == 1 else Color("#e3261b"))
	if res.get("new_best", false):
		draw_string(fb, Vector2(400, 96), "New Best Lap", Color("#58d06a"))
	var fh = G.font("body", 15)
	var cols = [28, 70, 210, 330, 430, 530]
	var hdr = ["Pos", "Driver", "Car", "Time", "Best Lap", "Takedowns"]
	for k in hdr.size(): draw_string(fh, Vector2(cols[k], 128), hdr[k], Color(1, 1, 1, 0.5))
	var list = res.get("list", [])
	for k in list.size():
		var e = list[k]
		var y = 136 + k * 30
		draw_rect(Rect2(18, y, 604, 27), Color("#e3261b") if e.player else Color(1, 1, 1, 0.05))
		var vals = [str(k + 1), "You" if e.player else e.name, e.car, _fmt(e.time) if e.time >= 0 else "Racing", _fmt(e.best) if e.best > 0 else "-", str(e.kills)]
		for c in vals.size():
			draw_string(fb, Vector2(cols[c], y + 20), vals[c], Color(1, 1, 1))

static func _fmt(s):
	return "%d:%05.2f" % [int(s / 60), fmod(s, 60.0)]
