extends Control
# Race HUD for a 640x480 screen: place, lap, time, minimap, health and turbo, centre messages.

var G; var R
var msg = ""; var msg_col = Color(1, 1, 1); var msg_t = 0.0
var big_txt = ""; var big_col = Color(1, 1, 1); var big_t = 0.0
var mini = PoolVector2Array()
var mini_sc = 1.0; var mini_off = Vector2()
const MINI = Rect2(512, 10, 118, 92)

func _ready():
	rect_size = Vector2(640, 480)
	var T = R.track
	var mn = T.P[0]; var mx = T.P[0]
	for p in T.P:
		mn = Vector2(min(mn.x, p.x), min(mn.y, p.y)); mx = Vector2(max(mx.x, p.x), max(mx.y, p.y))
	mini_sc = min((MINI.size.x - 14) / (mx.x - mn.x), (MINI.size.y - 14) / (mx.y - mn.y))
	mini_off = MINI.position + MINI.size * 0.5 - (mn + mx) * 0.5 * mini_sc
	for i in range(0, T.N, 3): mini.append(T.P[i] * mini_sc + mini_off)
	mini.append(mini[0])

func message(t, c):
	msg = t; msg_col = c; msg_t = 1.6

func big(t, c):
	big_txt = t; big_col = c; big_t = 0.9

func _process(dt):
	msg_t -= dt; big_t -= dt
	update()

func _panel(r):
	draw_rect(r, Color(0.05, 0.06, 0.07, 0.62))

func _draw():
	var me = R.me
	if me == null: return
	var ft = G.font("title", 34)
	var fb = G.font("body", 18)
	# place and lap
	_panel(Rect2(8, 8, 150, 76))
	var pos = R.position_of(me)
	var ptxt = R.ordinal(pos)
	draw_string(ft, Vector2(18, 46), ptxt, Color("#ffc21a") if pos == 1 else Color(1, 1, 1))
	draw_string(fb, Vector2(20 + ft.get_string_size(ptxt).x, 44), "/ %d" % R.cars.size(), Color(1, 1, 1, 0.6))
	var lap = clamp(me.lap + 1, 1, R.laps)
	draw_string(fb, Vector2(18, 74), "Lap %d/%d" % [lap, R.laps], Color(1, 1, 1))
	var tt = max(0.0, R.t) if R.state != "count" else 0.0
	draw_string(fb, Vector2(92, 74), "%d:%04.1f" % [int(tt / 60), fmod(tt, 60.0)], Color(1, 1, 1, 0.8))
	# minimap
	_panel(MINI)
	draw_polyline(mini, Color(1, 1, 1, 0.55), 3.0, true)
	for c in R.cars:
		var p = c.position * mini_sc + mini_off
		var col = Color("#ffc21a") if c.player else (Color("#e3261b") if c.alive else Color(0.4, 0.4, 0.4))
		draw_circle(p, 4.0 if c.player else 3.0, col)
	# health and turbo
	_panel(Rect2(8, 420, 230, 52))
	var fs = G.font("body", 15)
	draw_string(fs, Vector2(16, 438), "Armor", Color(1, 1, 1, 0.8))
	draw_rect(Rect2(70, 428, 158, 12), Color("#2b3138"))
	var h = me.hp / me.max_hp
	draw_rect(Rect2(70, 428, 158 * clamp(h, 0, 1), 12), Color("#e3261b") if h < 0.3 else Color("#58d06a"))
	draw_string(fs, Vector2(16, 462), "Turbo", Color(1, 1, 1, 0.8))
	draw_rect(Rect2(70, 452, 158, 12), Color("#2b3138"))
	draw_rect(Rect2(70, 452, 158 * clamp(me.turbo / me.tmax, 0, 1), 12), Color("#3fd0ff"))
	if me.drift > 0.55:
		var lv = me._dl(me.drift)
		var dc = [Color(), Color("#7fd0ff"), Color("#ffb020"), Color("#c86bff")][lv]
		var dt = ["", "Mini", "Super", "Ultra"][lv]
		draw_string(fb, Vector2(250, 462), dt + " Boost Ready", dc)
	# messages
	if msg_t > 0:
		var w = G.font("title", 30).get_string_size(msg).x
		var c = msg_col; c.a = clamp(msg_t * 2.0, 0, 1)
		G.outlined(self, "title", 30, Vector2((640 - w) * 0.5, 150), msg, c, Color(0, 0, 0, c.a), 3)
	if big_t > 0:
		var w2 = G.font("title", 96).get_string_size(big_txt).x
		var c2 = big_col; c2.a = clamp(big_t * 2.5, 0, 1)
		G.outlined(self, "title", 96, Vector2((640 - w2) * 0.5, 270), big_txt, c2, Color(0, 0, 0, c2.a), 5)
	if G.settings.fps:
		draw_string(fs, Vector2(560, 470), "%d FPS" % Engine.get_frames_per_second(), Color(1, 1, 1, 0.7))
