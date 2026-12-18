extends Node
# Title screen: an AI race plays behind the logo (the web game's attract mode), with Race, How To Play, Settings, Quit.

var G
var race
var ui: CanvasLayer
var menu
var panel = ""      # "", "help", "settings"
var help_node: Control
var set_menu

func _enter_tree():
	G = get_parent()

func _ready():
	race = preload("res://src/Race.gd").new()
	add_child(race)
	race.setup(G, G.tracks_by_name[G.RACE_TRACKS[randi() % G.RACE_TRACKS.size()]], null, true)
	ui = CanvasLayer.new()
	add_child(ui)
	var dim = ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.05, 0.55)
	dim.rect_size = Vector2(640, 480)
	ui.add_child(dim)
	var logo = preload("res://src/Logo.gd").new()
	logo.G = G
	ui.add_child(logo)
	menu = preload("res://src/Menu.gd").new()
	menu.setup(G, ["Race", "How To Play", "Settings", "Quit"], 300, 36)
	menu.gap = 8
	menu.rect_position = Vector2(170, 256)
	menu.connect("chosen", self, "_on_main")
	ui.add_child(menu)
	var foot = Label.new()
	foot.text = "Jakey Snakey Studios  ·  Handheld Edition %s" % G.VERSION
	foot.add_font_override("font", G.font("light", 15))
	foot.add_color_override("font_color", Color(1, 1, 1, 0.55))
	foot.rect_position = Vector2(0, 452); foot.rect_size = Vector2(640, 20)
	foot.align = Label.ALIGN_CENTER
	ui.add_child(foot)
	help_node = _help()
	help_node.visible = false
	ui.add_child(help_node)
	set_menu = preload("res://src/Menu.gd").new()
	set_menu.setup(G, _set_items(), 420, 38, false)
	set_menu.align_center = false
	set_menu.font_size = 19
	set_menu.rect_position = Vector2(110, 140)
	set_menu.visible = false
	set_menu.connect("changed", self, "_on_set_change")
	set_menu.connect("chosen", self, "_on_set_choose")
	ui.add_child(set_menu)

func _on_main(i):
	match i:
		0: G.show_select()
		1: _open("help")
		2: _open("settings")
		3: G.quit_game()

func _open(p):
	panel = p
	menu.visible = p == ""
	help_node.visible = p == "help"
	set_menu.visible = p == "settings"
	if p == "settings":
		set_menu.index = 0
		set_menu.set_items(_set_items())

func _process(_d):
	if panel == "help" and (Input.is_action_just_pressed("back") or Input.is_action_just_pressed("accept")):
		G.sfx("click", -6.0); _open("")
	elif panel == "settings" and Input.is_action_just_pressed("back") and not Input.is_action_just_pressed("accept"):
		G.store(); G.sfx("click", -6.0); _open("")

func _set_items():
	var s = G.settings
	return ["Music Volume      < %d >" % s.music, "Sound Volume      < %d >" % s.sfx,
		"Auto Fire           < %s >" % ("On" if s.autofire else "Off"), "Show FPS            < %s >" % ("On" if s.fps else "Off"), "Back"]

func _on_set_change(i, dir):
	var s = G.settings
	match i:
		0: s.music = int(clamp(s.music + dir, 0, 10))
		1: s.sfx = int(clamp(s.sfx + dir, 0, 10))
		2: s.autofire = not s.autofire
		3: s.fps = not s.fps
	G.apply_volumes()
	G.sfx("click", -4.0)
	set_menu.set_items(_set_items())

func _on_set_choose(i):
	if i == 4:
		G.store(); _open("")
	else:
		_on_set_change(i, 1)

func _help():
	var c = Control.new()
	c.rect_size = Vector2(640, 480)
	var bg = ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.11, 0.94)
	bg.rect_position = Vector2(60, 118); bg.rect_size = Vector2(520, 330)
	c.add_child(bg)
	var h = Label.new()
	h.text = "How To Play"
	h.add_font_override("font", G.font("title", 28))
	h.add_color_override("font_color", Color("#ff3b2b"))
	h.rect_position = Vector2(84, 128)
	c.add_child(h)
	var rows = [["D-Pad / Stick", "Steer"], ["A", "Gas"], ["B", "Brake / Reverse"], ["Y or R1", "Fire (Auto Fire shoots cars ahead)"],
		["X or R2", "Turbo"], ["L1 (hold in a turn)", "Drift: let go for a boost"], ["Start", "Pause"], ["Select + Start", "Quit to the menu"]]
	for k in rows.size():
		for col in 2:
			var l = Label.new()
			l.text = rows[k][col]
			l.add_font_override("font", G.font("body", 18))
			l.add_color_override("font_color", Color("#ffc21a") if col == 0 else Color(1, 1, 1))
			l.rect_position = Vector2(84 + col * 190, 172 + k * 30)
			c.add_child(l)
	var tip = Label.new()
	tip.text = "Race them. Ram them. Wreck them."
	tip.add_font_override("font", G.font("light", 16))
	tip.add_color_override("font_color", Color(1, 1, 1, 0.6))
	tip.rect_position = Vector2(84, 416)
	c.add_child(tip)
	return c
