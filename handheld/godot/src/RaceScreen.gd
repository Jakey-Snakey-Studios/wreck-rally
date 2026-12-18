extends Node
# A race with its HUD and pause menu, then the hand-off to the After Action Report.
# Pause menu as in the web game: Resume, Restart Race, Settings, Quit, Close Game.

var G
var o = {}
var race
var ui: CanvasLayer
var hud
var pause_menu; var pause_bg: ColorRect; var pause_title: Label; var set_menu
var paused = false
var items = []; var cmap = null

func _enter_tree():
	G = get_parent()

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	race = preload("res://src/Race.gd").new()
	add_child(race)
	race.setup(G, o)
	race.connect("finished", self, "_on_finished")
	ui = CanvasLayer.new()
	add_child(ui)
	hud = preload("res://src/Hud.gd").new()
	hud.G = G; hud.R = race
	ui.add_child(hud)
	pause_bg = ColorRect.new(); pause_bg.color = Color(0.086, 0.094, 0.106, 0.82); pause_bg.rect_size = Vector2(640, 480); pause_bg.visible = false
	ui.add_child(pause_bg)
	pause_title = Label.new(); pause_title.text = "Paused"; pause_title.add_font_override("font", G.font("title", 34))
	pause_title.rect_position = Vector2(0, 92); pause_title.rect_size = Vector2(640, 40); pause_title.align = Label.ALIGN_CENTER
	pause_bg.add_child(pause_title)
	pause_menu = preload("res://src/Menu.gd").new()
	var city = o.get("city", false)
	items = ["Resume", "City Map", "Restart Race", "Settings", "Quit To Menu", "Close Game"] if city else ["Resume", "Restart Race", "Settings", "Quit To Menu", "Close Game"]
	pause_menu.setup(G, items, 300, 38 if not city else 34)
	pause_menu.gap = 8 if not city else 6; pause_menu.rect_position = Vector2(170, 150 if not city else 140)
	pause_menu.connect("chosen", self, "_on_pause")
	pause_bg.add_child(pause_menu)
	set_menu = preload("res://src/Settings.gd").new(); set_menu.G = G; set_menu.visible = false
	set_menu.connect("closed", self, "_settings_closed")
	ui.add_child(set_menu)
	var e = AudioStreamPlayer.new(); e.stream = G.stream("engine"); e.bus = "SFX"; e.volume_db = -14.0; add_child(e); e.play(); race.eng = e
	var sk = AudioStreamPlayer.new(); sk.stream = G.stream("skid"); sk.bus = "SFX"; sk.volume_db = -80.0; add_child(sk); sk.play(); race.skp = sk
	if o.get("city", false): G.play_music(["thrash-metal", "burning-up"][randi() % 2])   # web music(1): role 'city'
	else: G.play_music(G.MUSIC[randi() % G.MUSIC.size()])

func _process(dt):
	if paused:
		if Input.is_action_just_pressed("back") and not set_menu.visible and cmap == null: _resume()
		return
	if Input.is_action_just_pressed("pause") and not race.done:
		_pause(); return
	var inp = race.input
	inp.st = (1.0 if Input.is_action_pressed("right") else 0.0) - (1.0 if Input.is_action_pressed("left") else 0.0)
	inp.gas = Input.is_action_pressed("gas"); inp.brk = Input.is_action_pressed("brake")
	inp.tb = Input.is_action_pressed("turbo"); inp.fire = Input.is_action_pressed("fire")
	inp.mine = Input.is_action_pressed("mine"); inp.rk = Input.is_action_pressed("rocket"); inp.sp = Input.is_action_pressed("special")
	inp.hb = Input.is_action_pressed("handbrake")
	if Input.is_action_just_pressed("blast"): inp.aoe = true
	if G.autopilot: race.autopilot()
	race.frame(min(dt, 1 / 20.0))
	race.apply_camera()

func _pause():
	paused = true; pause_bg.visible = true; pause_menu.index = 0; pause_menu.update()
	race.pause_audio(true)

func _resume():
	paused = false; pause_bg.visible = false; set_menu.visible = false
	race.pause_audio(false)

func _on_pause(i):
	match items[i]:
		"Resume": _resume()
		"City Map":
			pause_menu.active = false; pause_bg.visible = false
			cmap = preload("res://src/CityMap.gd").new(); ui.add_child(cmap); cmap.open(race, race.nav)
			cmap.connect("closed", self, "_map_closed")
		"Restart Race": G.start_race(o)
		"Settings":
			pause_menu.active = false; set_menu.open()
		"Quit To Menu":
			if o.get("city", false):   # web: Quit To Garage in the city banks the visit (Left Town)
				race.endKind = "left"; race.done = true; _on_finished()
			else: G.show_quick()
		"Close Game": G.quit_game()

func _map_closed():   # Done closes the map; the game stays paused
	cmap.queue_free(); cmap = null
	pause_bg.visible = true; pause_menu.active = true

func _settings_closed():
	pause_menu.active = true

func _on_finished():
	G.show_results(preload("res://src/Results.gd").compute(G, race, o))
