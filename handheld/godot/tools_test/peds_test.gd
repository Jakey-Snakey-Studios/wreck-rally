extends SceneTree
# Peds.gd test: fake Race + one fake car driving through pedestrians; screenshots to the scratchpad.
const OUT = "/tmp/claude-0/s/634945047899/scratchpad/city/shots_peds_"

class FakeCar:
	var x = 0.0; var y = 0.0; var vx = 0.0; var vy = 0.0; var a = 0.0
	var alive = true; var player = true; var r = 10.0; var l = 42.0; var w = 23.0

class FakeRace extends Node2D:
	var cam_x = 0.0; var cam_y = 0.0; var cam_z = 2.0; var t = 0.0
	var cars = []; var me = null; var pedK = 0; var heat = 0; var heatT = 3.0
	var T = {"rain": false, "night": true}
	var blocks = []
	var npop = 0; var nsfx = 0
	func pop(px, py, s, c, small = false):
		npop += 1; print("pop ", s, " ", c, " small=", small, " t=", stepify(t, 0.01))
	func sfx(name, v = 1.0, rate = 1.0, gap = 0.05):
		nsfx += 1; print("sfx ", name, " v=", stepify(v, 0.01), " rate=", stepify(rate, 0.01))
	func say(s, d = 1.0, cls = "", prio = 0): print("say ", s)
	func apply_camera():
		scale = Vector2(cam_z, cam_z)
		position = Vector2(320 - cam_x * cam_z, 240 - cam_y * cam_z)
	func _draw():
		draw_rect(Rect2(cam_x - 2000, cam_y - 2000, 4000, 4000), Color("#2b2f3a"))
		for b in blocks: draw_rect(Rect2(b.x, b.y, b.w, b.h), Color("#4a4f5c"))
		var c = me
		draw_set_transform(Vector2(c.x, c.y), c.a, Vector2.ONE)
		draw_rect(Rect2(-c.l / 2, -c.w / 2, c.l, c.w), Color("#d0412a"))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

var R; var P; var frame = 0; var shots = [90, 124, 160, 200, 230, 260]

func _initialize():
	var f = File.new(); f.open("res://assets/city/city.json", File.READ)
	var C = JSON.parse(f.get_as_text()).result; f.close()
	# keep only one ped block plus neighbours so the car meets peds
	var b0 = C.pedB[0]
	var sel = []
	for b in C.pedB:
		if abs(b.x - b0.x) < 900 and abs(b.y - b0.y) < 1200: sel.append(b)
	print("blocks used: ", sel.size(), " of ", C.pedB.size())
	R = FakeRace.new(); R.blocks = [b0]
	var car = FakeCar.new(); car.x = b0.x - 300; car.y = b0.y + 15; car.a = 0.0; car.vx = 420
	R.me = car; R.cars = [car]
	get_root().add_child(R)
	P = load("res://src/Peds.gd").new()
	R.add_child(P)
	P.setup(R, {"pedB": [b0]})
	# web first-2s rule: at t<2 the near block spawns; force a few extra spawns by repeated steps
	R.cam_x = car.x; R.cam_y = car.y + 200

func _idle(dt):
	if P == null:
		quit(); return true
	var d = 1.0 / 60
	var c = R.me
	R.t += d
	if R.t > 0.6:
		c.x += c.vx * d; c.y += c.vy * d
	if frame >= 120 and frame <= 170 and frame % 10 == 0:
		# drop the car right behind a walking ped (exercises the hit path; normally they dodge)
		for p in P.peds:
			if p.st == 0 and abs(p.x - c.x) < 700 and abs(p.y - c.y) < 400:
				c.x = p.x - 6; c.y = p.y; c.vx = 420; c.vy = 0; c.a = 0.0
				break
	P.step(d)
	R.cam_x = c.x + 60; R.cam_y = c.y + 40
	if frame >= 225:
		for p in P.peds:
			if p.st == 2:
				R.cam_x = p.x; R.cam_y = p.y; R.cam_z = 4.0
				break
	R.apply_camera(); R.update(); P.refresh()
	frame += 1
	if frame in shots:
		var img = get_root().get_texture().get_data(); img.flip_y()
		img.save_png(OUT + str(frame) + ".png")
		var st = [0, 0, 0]
		for p in P.peds: st[p.st] += 1
		print("frame ", frame, " t=", stepify(R.t, 0.01), " peds=", P.peds.size(), " st=", st, " pedK=", R.pedK, " heat=", R.heat)
	if frame >= 270:
		print("pops=", R.npop, " sfx=", R.nsfx, " pedK=", R.pedK, " heat=", R.heat, " heatT=", R.heatT)
		quit()
	return false
