extends SceneTree
# Scrap City navigation test: route to a waypoint ~3,000 px away, the world-space route, the HUD minimap + GPS,
# and the City Map screen. Run with the x11 binary under xvfb-run; screenshots go to OUT.

const OUT = "/tmp/claude-0/s/634945047899/scratchpad/city/shots_nav_"

class FakeG extends Node:   # Main's font / outlined, without loading Main.gd (it preloads the whole game)
	var S = {}; var fonts = {}
	func font(kind, size, outline = 0, ocol = Color(0, 0, 0)):
		var key = "%s_%d_%d_%s" % [kind, size, outline, ocol.to_html()]
		if fonts.has(key): return fonts[key]
		var df = DynamicFont.new()
		df.font_data = load("res://assets/fonts/%s.ttf" % {"title": "blackopsone-400", "body": "rajdhani-700", "light": "rajdhani-600"}[kind])
		df.size = size; df.use_filter = true
		if outline > 0:
			df.outline_size = outline; df.outline_color = ocol
		fonts[key] = df
		return df
	func outlined(ci, kind, size, pos, txt, fill, line, width):
		var f = font(kind, size)
		for k in 8: ci.draw_string(f, pos + Vector2(width, 0).rotated(k * PI / 4.0), txt, line)
		ci.draw_string(f, pos, txt, fill)
	func sfx(name, v = 0.0, p = 1.0, g = 0.0): print("G.SFX: ", name)
	func _inputs():
		var map = {"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN], "accept": [KEY_SPACE, KEY_ENTER],
			"back": [KEY_F, KEY_ESCAPE], "mine": [KEY_M], "rocket": [KEY_R], "tab_l": [KEY_C], "tab_r": [KEY_N]}
		for a in map:
			if not InputMap.has_action(a): InputMap.add_action(a)
			for k in map[a]:
				var e = InputEventKey.new(); e.scancode = k; InputMap.action_add_event(a, e)

class FakeCar:
	var x = 0.0; var y = 0.0; var a = 0.0; var vx = 0.0; var vy = 0.0
	var alive = true; var player = false; var col = "#e3261b"; var civ = false

class FakeR extends Node2D:
	var G; var T = null; var me; var cars = []; var cam_x = 0.0; var cam_y = 0.0; var cam_z = 1.0; var t = 0.0
	var mis = null; var ring = null; var nav
	func say(s, d = 1.4, cls = "", prio = 1): print("SAY: ", s, " ", d, " ", cls, " ", prio)
	func sfx(name, v = 1.0, rate = 1.0, gap = 0.05): print("SFX: ", name)
	func pop(px, py, s, c, small = false): print("POP: ", s)
	func apply_camera():
		scale = Vector2(cam_z, cam_z); position = Vector2(320 - cam_x * cam_z, 240 - cam_y * cam_z)

class Ground extends Node2D:   # test only: the blocks as plain rectangles so the route can be checked against the streets
	var L
	func _draw():
		draw_rect(Rect2(0, 0, L.W, L.H), Color("#2b2e32"))
		for b in L.blocks: draw_rect(Rect2(b.x, b.y, b.w, b.h), Color("#5d6167") if b.kind != "water" else Color("#24506e"))

class Hud extends Control:
	var nav
	func _draw():
		nav.draw_gps(self); nav.draw_minimap(self)

var R; var nav; var hud; var C

func _init():
	call_deferred("run")

func shot(n):
	for i in 3: yield(self, "idle_frame")
	var img = root.get_texture().get_data(); img.flip_y()
	img.save_png(OUT + n + ".png"); print("SHOT ", n)

func frame(dt):
	R.t += dt; nav.step(dt); R.apply_camera(); nav.refresh(); hud.update()

func run():
	var G = FakeG.new(); root.add_child(G); G._inputs()
	var f = File.new(); f.open("res://assets/city/city.json", File.READ)
	C = JSON.parse(f.get_as_text()).result; f.close()
	R = FakeR.new(); R.G = G; root.add_child(R)
	var gnd = Ground.new(); gnd.L = C.L; R.add_child(gnd)
	var me = FakeCar.new(); me.x = 16578.0; me.y = 3359.0; me.player = true; me.a = -0.4
	R.me = me; R.cars = [me]
	for k in 12:
		var c = FakeCar.new(); c.civ = k % 3 != 0; c.col = ["#3fa7ff", "#ffd23f", "#9a9a9a"][k % 3]
		c.x = me.x + (k - 6) * 120.0; c.y = me.y + (k % 4 - 2) * 150.0; R.cars.append(c)
	R.cam_x = me.x; R.cam_y = me.y; R.cam_z = 1.0
	nav = load("res://src/CityNav.gd").new(); R.add_child(nav); nav.setup(R, C); R.nav = nav
	var cl = CanvasLayer.new(); root.add_child(cl)
	hud = Hud.new(); hud.nav = nav; hud.rect_size = Vector2(640, 480); cl.add_child(hud)
	# waypoint ~3,000 px away, on the nearest street point (as the City Map sets it)
	nav.wpt = _road(me.x + 2400, me.y + 1800)
	print("wpt ", nav.wpt, " dist ", Vector2(nav.wpt.x - me.x, nav.wpt.y - me.y).length())
	var t0 = OS.get_ticks_usec(); nav.route_update(); print("route_update us ", OS.get_ticks_usec() - t0)
	print("route ", nav.route)
	for i in 3: frame(0.016)
	yield(shot("1_route"), "completed")
	R.t = 0.55; frame(0.016)
	yield(shot("1b_route_t"), "completed")
	# zoomed out to see the whole route
	R.cam_z = 0.25; R.cam_x = me.x + 1200; R.cam_y = me.y + 900; frame(0.016)
	yield(shot("2_route_far"), "completed")
	# waypoint on screen: the pin
	R.cam_z = 1.0; R.cam_x = me.x; R.cam_y = me.y
	nav.wpt = _road(me.x + 200, me.y - 60); nav.route_update(); frame(0.016)
	yield(shot("3_pin"), "completed")
	# arrival
	nav.wpt = {"x": me.x + 50, "y": me.y}; nav.route_update(); print("after arrival wpt ", nav.wpt, " route ", nav.route)
	# a job and ringing phones (later part): job wins over phones, phones blink on the minimap
	R.mis = {"x": me.x - 2600, "y": me.y + 900, "k": "hit"}
	R.ring = [C.phones[0], {"x": me.x + 300, "y": me.y + 200}]
	R.T = null; C["spots"] = [{"x": me.x + 500, "y": me.y - 300, "k": "fix"}, {"x": me.x - 400, "y": me.y + 100, "k": "plates"}]
	nav.rtT = 0; frame(0.016)
	yield(shot("4_job"), "completed")
	R.mis = null; nav.rtT = 0; frame(0.016)
	yield(shot("5_phone"), "completed")
	R.ring = null; C.erase("spots")
	nav.wpt = _road(me.x + 2400, me.y + 1800); nav.route_update(); frame(0.016)
	# the City Map
	var cm = load("res://src/CityMap.gd").new(); cl.add_child(cm); cm.open(R, nav)
	var t1 = OS.get_ticks_usec(); yield(shot("6_map"), "completed"); print("map frame us ", OS.get_ticks_usec() - t1)
	cm._press("in"); cm._press("in")
	yield(shot("7_map_zoom"), "completed")
	cm._press("find")
	yield(shot("8_map_find"), "completed")
	cm.z = 8; cm._clampV(); cm.cur = Vector2(cm.cw / 2 + 120, cm.ch / 2 - 40); cm._setRoute(cm.cur); cm.mapc.update(); cm.xc.update()
	yield(shot("9_map_route_z8"), "completed")
	print("map wpt ", nav.wpt, " hint ", cm.hint)
	G.S["turf"] = [1]
	cm._press("clear"); cm.z = 2.2; cm._clampV(); cm.mapc.update()
	yield(shot("10_map_clear_turf"), "completed")
	# pan with the D-pad at zoom 4: the layer moves, and is redrawn when it runs out
	cm._press("find"); cm.z = 4; cm._clampV(); cm._redraw()
	Input.action_press("right"); Input.action_press("down")
	var t2 = OS.get_ticks_usec()
	for i in 90: yield(self, "idle_frame")
	print("pan 90 frames ms ", (OS.get_ticks_usec() - t2) / 1000)
	Input.action_release("right"); Input.action_release("down")
	yield(shot("11_map_pan"), "completed")
	print("view ", cm.vx, ",", cm.vy, " cur ", cm.cur, " layer ", cm.wl.position)
	quit()

func _road(x, y):
	var best = null; var bd = 1e18
	for sg in C.L.segs:
		var qx = clamp(x, sg.a, sg.b) if sg.hz else sg.c
		var qy = sg.c if sg.hz else clamp(y, sg.a, sg.b)
		var d = pow(qx - x, 2) + pow(qy - y, 2)
		if d < bd:
			bd = d; best = {"x": qx, "y": qy}
	return best
