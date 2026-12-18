extends Node
# Wreck Rally, handheld edition (R36S / ArkOS / PortMaster, 640x480).
# Root of the game: data, input, audio, settings, saves and screen flow.

const VERSION = "0.1.0"
const PLAYER_CARS = ["Rustbucket", "Stinger", "Bulldog", "Fang", "Rattler", "Juggernaut"]
const RACE_TRACKS = ["Dust Bowl", "Frostbite", "Bone Yard", "Refinery Row"]
const MUSIC = ["high-energy-rock", "action-rock", "fast-and-strong", "battle"]

var D = {}            # data.json: cars, tracks, themes, atlas
var cars_by_name = {}
var tracks_by_name = {}
var atlas_tex: Texture
var fonts = {}
var settings = {"music": 7, "sfx": 8, "autofire": true, "fps": false}
var save = {"best": {}, "wins": 0, "races": 0}
var pick_car = 0
var pick_track = 0
var screen = null
var music_player: AudioStreamPlayer
var music_name = ""
var sfx_pool = []
var sfx_cache = {}
var sfx_last = {}
var autopilot = false

func _ready():
	randomize()
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	var f = File.new()
	f.open("res://assets/data.json", File.READ)
	D = parse_json(f.get_as_text())
	f.close()
	for c in D.cars: cars_by_name[c.name] = c
	for t in D.tracks: tracks_by_name[t.name] = t
	atlas_tex = load("res://assets/fx/atlas.png")
	_inputs()
	_audio()
	_load()
	show_title()
	for a in OS.get_cmdline_args():
		if a.begins_with("--autotest"):
			var t = load("res://tools_test/AutoTest.gd").new()
			add_child(t)

# ---------------------------------------------------------------- fonts
func font(kind, size, outline = 0, ocol = Color(0, 0, 0)):
	var key = "%s_%d_%d_%s" % [kind, size, outline, ocol.to_html()]
	if fonts.has(key): return fonts[key]
	var df = DynamicFont.new()
	df.font_data = load("res://assets/fonts/%s.ttf" % {"title": "blackopsone-400", "body": "rajdhani-700", "light": "rajdhani-600"}[kind])
	df.size = size
	df.use_filter = true
	if outline > 0:
		df.outline_size = outline
		df.outline_color = ocol
	fonts[key] = df
	return df

# Text with an outline: the outlined font drawn in the outline colour, then the plain font on top.
func outlined(ci, kind, size, pos, txt, fill, line, width):
	var f = font(kind, size)
	for k in 8:
		ci.draw_string(f, pos + Vector2(width, 0).rotated(k * PI / 4.0), txt, line)
	ci.draw_string(f, pos, txt, fill)

# ---------------------------------------------------------------- input
# gptokeyb turns the R36S buttons into keys (see wreckrally.gptk), so the game reads the keyboard.
# The same keys work on a PC keyboard for testing.
func _inputs():
	var map = {
		"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
		"gas": [KEY_X], "brake": [KEY_Z], "fire": [KEY_SPACE], "turbo": [KEY_C], "drift": [KEY_V, KEY_SHIFT],
		"accept": [KEY_X, KEY_ENTER], "back": [KEY_Z, KEY_ESCAPE], "pause": [KEY_ENTER], "select": [KEY_ESCAPE]}
	for a in map:
		if not InputMap.has_action(a): InputMap.add_action(a)
		for k in map[a]:
			var e = InputEventKey.new()
			e.scancode = k
			InputMap.action_add_event(a, e)

# ---------------------------------------------------------------- audio
func _audio():
	for b in ["Music", "SFX"]:
		AudioServer.add_bus()
		var i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	for i in 14:
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		sfx_pool.append(p)

func apply_volumes():
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear2db(max(0.0001, settings.music / 10.0)) - 4.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear2db(max(0.0001, settings.sfx / 10.0)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), settings.music == 0)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), settings.sfx == 0)

func play_music(name):
	if name == music_name and music_player.playing: return
	music_name = name
	var s = load("res://assets/music/%s.ogg" % name)
	s.loop = true
	music_player.stream = s
	music_player.play()

func stop_music():
	music_player.stop()
	music_name = ""

func stream(name):
	if not sfx_cache.has(name): sfx_cache[name] = load("res://assets/sfx/%s.ogg" % name)
	return sfx_cache[name]

# Plays a recorded effect. gap: minimum seconds between repeats of the same sound.
func sfx(name, vol_db = 0.0, pitch = 1.0, gap = 0.0):
	var now = OS.get_ticks_msec() / 1000.0
	if gap > 0 and sfx_last.has(name) and now - sfx_last[name] < gap: return
	sfx_last[name] = now
	var best = null
	for p in sfx_pool:
		if not p.playing:
			best = p
			break
	if best == null: best = sfx_pool[randi() % sfx_pool.size()]
	best.stream = stream(name)
	best.volume_db = vol_db
	best.pitch_scale = pitch
	best.play()

# ---------------------------------------------------------------- saves
func _load():
	var c = ConfigFile.new()
	if c.load("user://wreckrally.cfg") == OK:
		for k in settings: settings[k] = c.get_value("settings", k, settings[k])
		for k in save: save[k] = c.get_value("save", k, save[k])
		pick_car = c.get_value("save", "car", 0)
		pick_track = c.get_value("save", "track", 0)
	apply_volumes()

func store():
	var c = ConfigFile.new()
	for k in settings: c.set_value("settings", k, settings[k])
	for k in save: c.set_value("save", k, save[k])
	c.set_value("save", "car", pick_car)
	c.set_value("save", "track", pick_track)
	c.save("user://wreckrally.cfg")

# ---------------------------------------------------------------- screens
func _swap(node):
	if screen: screen.queue_free()
	screen = node
	add_child(node)

func show_title():
	var s = preload("res://src/Title.gd").new()
	_swap(s)
	play_music("high-energy-rock")

func show_select():
	_swap(preload("res://src/Select.gd").new())

func start_race():
	var s = preload("res://src/RaceScreen.gd").new()
	s.setup(tracks_by_name[RACE_TRACKS[pick_track]], cars_by_name[PLAYER_CARS[pick_car]], false)
	_swap(s)

func show_results(res):
	var s = preload("res://src/Results.gd").new()
	s.res = res
	_swap(s)

func quit_game():
	store()
	get_tree().quit()
