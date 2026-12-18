extends Node
# A race with its HUD, pause menu and the hand-off to the results screen.

var G
var race
var ui: CanvasLayer
var hud
var pause_menu
var pause_bg: ColorRect
var paused = false
var tdef; var pcar

func setup(t, c, _demo):
	tdef = t; pcar = c

func _enter_tree():
	G = get_parent()

func _ready():
	pause_mode = Node.PAUSE_MODE_PROCESS
	race = preload("res://src/Race.gd").new()
	race.pause_mode = Node.PAUSE_MODE_STOP
	add_child(race)
	race.setup(G, tdef, pcar, false)
	race.connect("finished", self, "_on_finished")
	ui = CanvasLayer.new()
	add_child(ui)
	hud = preload("res://src/Hud.gd").new()
	hud.G = G; hud.R = race
	hud.pause_mode = Node.PAUSE_MODE_STOP
	ui.add_child(hud)
	race.hud = hud
	pause_bg = ColorRect.new()
	pause_bg.color = Color(0, 0, 0, 0.6)
	pause_bg.rect_size = Vector2(640, 480)
	pause_bg.visible = false
	ui.add_child(pause_bg)
	var pl = Label.new()
	pl.text = "Paused"
	pl.add_font_override("font", G.font("title", 40))
	pl.rect_position = Vector2(0, 110); pl.rect_size = Vector2(640, 50)
	pl.align = Label.ALIGN_CENTER
	pause_bg.add_child(pl)
	pause_menu = preload("res://src/Menu.gd").new()
	pause_menu.setup(G, ["Resume", "Restart Race", "Quit To Title"], 300, 40)
	pause_menu.rect_position = Vector2(170, 190)
	pause_menu.pause_mode = Node.PAUSE_MODE_PROCESS
	pause_menu.connect("chosen", self, "_on_pause")
	pause_bg.add_child(pause_menu)
	G.play_music(G.MUSIC[1 + randi() % (G.MUSIC.size() - 1)])

func _process(_d):
	if Input.is_action_just_pressed("pause") and race.state != "done":
		_set_paused(not paused)
	elif paused and Input.is_action_just_pressed("back"):
		_set_paused(false)

func _set_paused(p):
	paused = p
	get_tree().paused = p
	pause_bg.visible = p
	pause_menu.index = 0
	if race.engine: race.engine.stream_paused = p
	if race.skid_player: race.skid_player.stream_paused = p
	G.sfx("click", -4.0)

func _on_pause(i):
	_set_paused(false)
	match i:
		1: G.start_race()
		2: G.show_title()

func _on_finished(res):
	var best = G.save.best.get(res.track, 0.0)
	for e in res.list:
		if e.player and e.best > 0 and (best == 0.0 or e.best < best):
			G.save.best[res.track] = e.best
			res["new_best"] = true
	G.save.races += 1
	if res.pos == 1: G.save.wins += 1
	G.store()
	G.show_results(res)

func _exit_tree():
	get_tree().paused = false
