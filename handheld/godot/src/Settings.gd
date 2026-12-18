extends Control
# Settings panel: Music Volume, Sound Volume, Auto Fire (the web game's S.set.auto) and an FPS counter.

signal closed
var G
var menu

func _ready():
	rect_size = Vector2(640, 480)
	var bg = ColorRect.new(); bg.color = Color(0.086, 0.094, 0.106, 0.94); bg.rect_size = Vector2(640, 480); add_child(bg)
	var h = Label.new(); h.text = "Settings"; h.add_font_override("font", G.font("title", 34))
	h.rect_position = Vector2(0, 80); h.rect_size = Vector2(640, 40); h.align = Label.ALIGN_CENTER; add_child(h)
	menu = preload("res://src/Menu.gd").new()
	menu.setup(G, _items(), 420, 38, false)
	menu.align_center = false; menu.font_size = 19; menu.rect_position = Vector2(110, 140)
	menu.connect("changed", self, "_change"); menu.connect("chosen", self, "_choose")
	add_child(menu)

func open():
	visible = true; menu.index = 0; menu.set_items(_items())

func _items():
	var s = G.settings
	return ["Music Volume      < %d >" % s.music, "Sound Volume      < %d >" % s.sfx,
		"Auto Fire           < %s >" % ("On" if s.autofire else "Off"), "Show FPS            < %s >" % ("On" if s.fps else "Off"), "Back"]

func _process(_d):
	if visible and Input.is_action_just_pressed("back") and not Input.is_action_just_pressed("accept"): _close()

func _change(i, dir):
	var s = G.settings
	match i:
		0: s.music = int(clamp(s.music + dir, 0, 10))
		1: s.sfx = int(clamp(s.sfx + dir, 0, 10))
		2: s.autofire = not s.autofire
		3: s.fps = not s.fps
		_: return
	G.apply_volumes(); G.sfx("click", -4.0)
	menu.set_items(_items())

func _choose(i):
	if i == 4: _close()
	else: _change(i, 1)

func _close():
	G.store(); visible = false; emit_signal("closed")
