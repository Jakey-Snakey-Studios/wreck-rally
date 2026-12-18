extends Node
# Wreck Rally, handheld edition (R36S / ArkOS / PortMaster, 640x480).
# Root of the game: data, rules, input, audio, settings, the save and screen flow.

const VERSION = "0.3.0"
const MUSIC = ["high-energy-rock", "action-rock", "fast-and-strong", "battle"]

var D = {}            # data.json: cars, tracks, themes, atlas, built tracks, baked track tiles, rules
var R = {}            # the web game's rule tables (DRV, DX, AIT, TIERS, WORLDS, WS, CARS ...)
var car_sprites = {}
var atlas_tex: Texture
var fonts = {}
var settings = {"music": 7, "sfx": 8, "autofire": true, "fps": false}
# the parts of the web save (S) that this version uses; a fresh save matches a fresh web save
var S = {"car": 0, "name": "", "money": 0, "races": 0, "wins": 0, "wrecks": 0, "rep": 0, "xp": 0, "lvl": 1, "open": 0,
	"grudge": {}, "disc": [], "med": {}, "bpN": {}, "bpDone": {}, "qr": {"w": 0, "t": 0, "d": 1}}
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
	R = D.rules
	f.open("res://assets/cars/sprites.json", File.READ)
	car_sprites = parse_json(f.get_as_text())
	f.close()
	atlas_tex = load("res://assets/fx/atlas.png")
	_inputs()
	_audio()
	_load()
	show_title()
	for a in OS.get_cmdline_args():
		if a.begins_with("--autotest"):
			var t = load("res://tools_test/AutoTest.gd").new()
			add_child(t)

# ---------------------------------------------------------------- rules helpers (web names)
func save_car(): return S.car
func carSp(ci): return R.SPTR[R.CARS[ci].tr]          # the car's special weapon
func player_name():                                    # web PN()
	var n = str(S.name).strip_edges()
	return n if n != "" else "Driver"
func slug(name): return name.to_lower().replace(" ", "_").replace("'", "")
# web pStats() on a car with no upgrades, mastery or skills yet
func pStats(ci):
	var c = R.CARS[ci]
	return {"spd": float(c.spd), "acc": float(c.acc), "grip": float(c.grip), "turn": 2.7, "hp": float(c.hp)}
func raceLaps(ti): return max(1, int(D.tracks[ti].get("laps", 3)) - 1)
func fmt(n):
	n = int(round(n)); var s = str(abs(n)); var out = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out; s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + "$" + s + out

# web mkOffer()
func mkOffer(t, w, track, extra = {}):
	var pool = []
	for i in 6: pool.append(int(min(2, t)) * 3 + i)
	pool.shuffle()
	var gl = []; var rest = []
	for p in pool:
		if S.grudge.get(str(p), 0) > 0: gl.append(p)
		else: rest.append(p)
	pool = gl + rest
	var riv = pool.slice(0, int(R.TIERS[t].n) - 1)
	riv.sort(); riv.invert()
	var pm = R.WORLDS[w].pm
	var o = {"tier": t, "world": w, "track": track, "rivals": riv, "fav": riv[0], "bounty": riv[randi() % riv.size()],
		"bountyCash": round(400.0 * (t + 1) * (t + 1) * pm / 50) * 50,
		"jobOffer": {"k": ["pac", "cour", "carn"][randi() % 3], "pay": round(500.0 * (t + 1) * (t + 1) * pm / 50) * 50}}
	for k in extra: o[k] = extra[k]
	return o

# web spr(): an atlas frame drawn centred at p, w wide (height from the frame unless given), turned by ang
func atl_draw(ci, name, p, w, ang = 0.0, al = 1.0, h = null):
	var r = D.atlas.get(name)
	if r == null: return false
	if h == null: h = w * r[3] / r[2]
	ci.draw_set_transform(p, ang, Vector2.ONE)
	ci.draw_texture_rect_region(atlas_tex, Rect2(-w / 2, -h / 2, w, h), Rect2(r[0], r[1], r[2], r[3]), Color(1, 1, 1, al))
	ci.draw_set_transform(Vector2(), 0, Vector2.ONE)
	return true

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
# gptokeyb turns the R36S buttons into keys (see wreckrally.gptk). The buttons follow the web game's own gamepad layout:
# A fire, B special, X mine, Y rocket, L1 handbrake, R1 turbo, L2 brake, R2 gas, Start/Select pause, stick clicks blast.
# The web game's keyboard keys work too (arrows, Space, Shift, M, R, F, G, C, P, Esc).
func _inputs():
	var map = {
		"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
		"gas": [KEY_UP, KEY_W], "brake": [KEY_DOWN, KEY_S], "fire": [KEY_SPACE], "turbo": [KEY_SHIFT, KEY_N],
		"mine": [KEY_M], "rocket": [KEY_R], "special": [KEY_F], "blast": [KEY_G], "handbrake": [KEY_C],
		"accept": [KEY_SPACE, KEY_ENTER], "back": [KEY_F, KEY_ESCAPE], "pause": [KEY_ENTER, KEY_P, KEY_ESCAPE],
		"tab_l": [KEY_C], "tab_r": [KEY_N]}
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
	for i in 16:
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

# web pfx(): one recorded effect at gain v (capped at 1.6), playback rate, and at most once per gap seconds
func pfx(name, v = 1.0, rate = 1.0, gap = 0.05):
	if v <= 0.01: return false
	var now = OS.get_ticks_msec() / 1000.0
	if sfx_last.has(name) and now - sfx_last[name] < gap: return true
	sfx_last[name] = now
	var best = null
	for p in sfx_pool:
		if not p.playing:
			best = p
			break
	if best == null: best = sfx_pool[randi() % sfx_pool.size()]
	best.stream = stream(name)
	best.volume_db = linear2db(min(1.6, v))
	best.pitch_scale = max(0.05, rate)
	best.play()
	return true

# ---------------------------------------------------------------- saves
func _load():
	var c = ConfigFile.new()
	if c.load("user://wreckrally.cfg") == OK:
		for k in settings: settings[k] = c.get_value("settings", k, settings[k])
		if c.get_value("meta", "v", 1) >= 2:
			for k in S: S[k] = c.get_value("save", k, S[k])
	apply_volumes()

func store():
	var c = ConfigFile.new()
	c.set_value("meta", "v", 2)
	for k in settings: c.set_value("settings", k, settings[k])
	for k in S: c.set_value("save", k, S[k])
	c.save("user://wreckrally.cfg")

# ---------------------------------------------------------------- screens
func _swap(node):
	if screen: screen.queue_free()
	screen = node
	add_child(node)

func show_title():
	_swap(preload("res://src/Title.gd").new())
	play_music("high-energy-rock")

func show_quick():
	_swap(preload("res://src/Quick.gd").new())

func show_brief(o):
	var s = preload("res://src/Brief.gd").new(); s.o = o
	_swap(s)

func start_race(o):
	var s = preload("res://src/RaceScreen.gd").new()
	s.o = o
	_swap(s)

func show_results(res):
	var s = preload("res://src/Results.gd").new()
	s.res = res
	_swap(s)

func quit_game():
	store()
	get_tree().quit()
