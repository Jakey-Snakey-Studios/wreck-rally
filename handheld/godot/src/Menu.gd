extends Control
# Vertical list of slanted Wreck Rally buttons, driven by the D-pad. The first item can be the big red hero.

signal chosen(i)
signal changed(i, dir)

var G
var items = []
var index = 0
var bw = 300.0
var bh = 40.0
var gap = 10.0
var hero = true
var align_center = true
var font_size = 22
var active = true
var skip = 1
var sub0 = ""     # small second line on item 0 (the title's feature button, web #tCity small)
var feat = false  # item 0 is the always-red feature button (web .btn.feat)

func _notification(what):
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_READY: skip = 1

func setup(main, list, width = 300.0, height = 40.0, is_hero = true):
	G = main; items = list; bw = width; bh = height; hero = is_hero
	rect_size = Vector2(bw, items.size() * (bh + gap))
	update()

func set_items(list):
	items = list
	update()

func _process(_d):
	if not active or not is_visible_in_tree(): return
	if skip > 0:
		skip -= 1
		return
	if Input.is_action_just_pressed("down"):
		index = (index + 1) % items.size(); G.sfx("click", -6.0); update()
	elif Input.is_action_just_pressed("up"):
		index = (index - 1 + items.size()) % items.size(); G.sfx("click", -6.0); update()
	elif Input.is_action_just_pressed("left"):
		emit_signal("changed", index, -1); update()
	elif Input.is_action_just_pressed("right"):
		emit_signal("changed", index, 1); update()
	elif Input.is_action_just_pressed("accept"):
		G.sfx("pick", -4.0)
		emit_signal("chosen", index)

static func slant(ci, r, col, col2, s = 12.0):
	var p = PoolVector2Array([r.position + Vector2(s, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(s, 0), Vector2(r.position.x, r.end.y)])
	ci.draw_colored_polygon(p, col2)
	var top = PoolVector2Array([p[0], p[1], Vector2(r.end.x - s * 0.5, r.position.y + r.size.y * 0.5), Vector2(r.position.x + s * 0.5, r.position.y + r.size.y * 0.5)])
	ci.draw_colored_polygon(top, col)

func _draw():
	var f = G.font("title", font_size)
	for i in items.size():
		var r = Rect2(Vector2(0, i * (bh + gap)), Vector2(bw, bh))
		var on = i == index
		if feat and i == 0:
			slant(self, r, Color("#ff4a2e"), Color("#c41c12"))
			if on:   # the yellow inset ring
				var s0 = 12.0; var ring = PoolVector2Array([r.position + Vector2(s0, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(s0, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(s0, 0)])
				draw_polyline(ring, Color("#ffd23f"), 2.0, true)
		elif on and hero and i == 0:
			slant(self, r, Color("#ff4a33"), Color("#d42a1e"))
		elif on:
			slant(self, r, Color("#ffcf3a"), Color("#e8a21a"))
		else:
			slant(self, r, Color("#3a4149"), Color("#2b3138"))
		var txt = str(items[i])
		var tw = f.get_string_size(txt).x
		var x = (bw - tw) * 0.5 if align_center else 22.0
		var col = Color("#1a1a1a") if on and not ((hero or feat) and i == 0) else Color(1, 1, 1)
		var yo = -6.0 if i == 0 and sub0 != "" else 0.0
		draw_string(f, Vector2(x + 2, r.position.y + bh * 0.5 + font_size * 0.36 + 2 + yo), txt, Color(0, 0, 0, 0.35))
		draw_string(f, Vector2(x, r.position.y + bh * 0.5 + font_size * 0.36 + yo), txt, col)
		if i == 0 and sub0 != "":
			var fs = G.font("body", 11); var sw = fs.get_string_size(sub0).x
			draw_string(fs, Vector2((bw - sw) * 0.5 if align_center else 22.0, r.position.y + bh - 7), sub0, Color(1, 1, 1, 0.9))
