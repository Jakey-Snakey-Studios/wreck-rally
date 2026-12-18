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
	_demo([0, 2, 3][randi() % 3])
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
	menu.setup(G, ["Scrap City", "Quick Race", "How To Play", "Settings", "Close Game"], 300, 36)
	menu.gap = 6; menu.feat = true; menu.sub0 = "Free Roam · Wreck Traffic · Outrun The Law"
	menu.rect_position = Vector2(170, 240)
	menu.connect("chosen", self, "_on_main")
	ui.add_child(menu)
	var foot = Label.new()
	foot.text = "© 2026 Jakey Snakey Studios  ·  Handheld Edition %s" % G.VERSION
	foot.add_font_override("font", G.font("light", 15))
	foot.add_color_override("font_color", Color(1, 1, 1, 0.55))
	foot.rect_position = Vector2(0, 452); foot.rect_size = Vector2(640, 20)
	foot.align = Label.ALIGN_CENTER
	ui.add_child(foot)
	help_node = _help()
	help_node.visible = false
	ui.add_child(help_node)
	set_menu = preload("res://src/Settings.gd").new(); set_menu.G = G; set_menu.visible = false
	set_menu.connect("closed", self, "_open", [""])
	ui.add_child(set_menu)

# web toTitle(): an AI race on a random track, then the next track every 75 seconds or when one car is left
func _demo(track):
	if race: race.queue_free()
	race = preload("res://src/Race.gd").new()
	add_child(race); move_child(race, 0)
	race.setup(G, {"demo": true, "tier": 1, "track": track, "rivals": [1, 5, 9]})
	race.connect("finished", self, "_demo", [(track + 1) % 5])

func _on_main(i):
	match i:
		0: G.start_race({"city": true, "tier": min(2, int(G.R.CT[G.S.car]) >> 1), "track": 1, "rivals": []})   # web #tCity
		1: G.show_quick()
		2: _open("help")
		3: _open("settings")
		4: G.quit_game()

func _open(p):
	panel = p
	menu.visible = p == ""
	help_node.visible = p == "help"
	if p == "settings": set_menu.open()

func _process(dt):
	if race and is_instance_valid(race):
		race.frame(min(dt, 1 / 20.0)); race.apply_camera()
	if panel == "help" and (Input.is_action_just_pressed("back") or Input.is_action_just_pressed("accept")):
		G.sfx("click", -6.0); _open("")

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
	var rows = [["D-Pad / Stick", "Steer"], ["R2", "Gas"], ["L2", "Brake / Reverse"], ["A", "Fire"], ["R1", "Turbo"], ["L1", "Handbrake / Drift"],
		["B", "Special"], ["X", "Mine"], ["Y", "Rocket"], ["L3 / R3", "Blast"], ["Start", "Pause"]]
	for k in rows.size():
		for col in 2:
			var l = Label.new()
			l.text = rows[k][col]
			l.add_font_override("font", G.font("body", 17))
			l.add_color_override("font_color", Color("#ffc21a") if col == 0 else Color(1, 1, 1))
			l.rect_position = Vector2(84 + col * 190, 166 + k * 22)
			c.add_child(l)
	var tip = Label.new()
	tip.text = "Sounds and scenery by Kenney (kenney.nl), public domain."
	tip.add_font_override("font", G.font("light", 16))
	tip.add_color_override("font_color", Color(1, 1, 1, 0.6))
	tip.rect_position = Vector2(84, 416)
	c.add_child(tip)
	return c
