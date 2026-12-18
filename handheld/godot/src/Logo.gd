extends Control
# The Wreck Rally title lockup, drawn with the game's own Black Ops One font.
var G
func _ready():
	rect_size = Vector2(640, 260)
func _draw():
	var f = G.font("title", 76, 4, Color(1, 1, 1))
	var fs = G.font("title", 76)
	for k in 2:
		var txt = ["WRECK", "RALLY"][k]
		var tw = fs.get_string_size(txt).x
		var p = Vector2((640 - tw) * 0.5 + (k * 22 - 11), 112 + k * 74)
		draw_string(fs, p + Vector2(6, 7), txt, Color(0, 0, 0, 0.6))
		G.outlined(self, "title", 76, p, txt, Color("#e3261b"), Color(1, 1, 1), 4)
	var t = G.font("body", 18)
	var line = "An open city to wreck. Races to win. A machine gun on your minivan."
	draw_string(t, Vector2((640 - t.get_string_size(line).x) * 0.5, 238), line, Color(1, 1, 1, 0.9))
