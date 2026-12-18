extends SceneTree
# Renders CityDraw over the baked ground tiles at a few camera spots and saves screenshots.
# xvfb-run -a Godot_v3.5.2-stable_x11.64 --path . -s res://tools_test/citydraw_test.gd
const OUT = "/tmp/claude-0/s/634945047899/scratchpad/city/shots_draw_%s.png"

var R; var cd; var ground
var tiles = {}

func _mk(src):
	var s = GDScript.new(); s.source_code = src; s.reload(); return s

func _initialize():
	var gs = _mk("extends Reference\nvar fonts={}\nfunc font(kind,size,outline=0):\n\tvar k=str(kind)+str(size)\n\tif fonts.has(k): return fonts[k]\n\tvar df=DynamicFont.new()\n\tdf.font_data=load('res://assets/fonts/blackopsone-400.ttf' if kind=='title' else 'res://assets/fonts/rajdhani-700.ttf')\n\tdf.size=size\n\tdf.use_filter=true\n\tfonts[k]=df\n\treturn df\n")
	var rs = _mk("extends Node2D\nvar cam_x=0.0\nvar cam_y=0.0\nvar cam_z=0.9\nvar G\nfunc apply_camera():\n\tscale=Vector2(cam_z,cam_z)\n\tposition=Vector2(320-cam_x*cam_z,240-cam_y*cam_z)\n")
	R = Node2D.new(); R.set_script(rs); R.G = gs.new()
	get_root().add_child(R)
	ground = Node2D.new(); ground.connect("draw", self, "_d_ground"); R.add_child(ground)
	var f = File.new(); f.open("res://assets/city/city.json", File.READ)
	var C = JSON.parse(f.get_as_text()).result; f.close()
	cd = load("res://src/CityDraw.gd").new(); R.add_child(cd)
	var t0 = OS.get_ticks_msec()
	cd.setup(R, C)
	print("setup ms ", OS.get_ticks_msec() - t0, " blds ", cd.blds.size(), " outskirts ", cd.outskirts.size())
	call_deferred("_run")

func _d_ground():
	var i0 = int(floor((R.cam_x - 500) / 1024.0)); var i1 = int(floor((R.cam_x + 500) / 1024.0))
	var j0 = int(floor((R.cam_y - 400) / 1024.0)); var j1 = int(floor((R.cam_y + 400) / 1024.0))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k = "g_%d_%d" % [i, j]
			if not tiles.has(k):
				var p = "res://assets/city/%s.webp" % k
				tiles[k] = load(p) if ResourceLoader.exists(p) else null
			if tiles[k]: ground.draw_texture_rect(tiles[k], Rect2(i * 1024 - 8, j * 1024 - 8, 1040, 1040), false)
			else: ground.draw_rect(Rect2(i * 1024, j * 1024, 1024, 1024), Color("#55595f"))

func _shot(name, x, y, z, frames):
	R.cam_x = x; R.cam_y = y; R.cam_z = z
	var tt = 0
	for _i in frames:
		R.apply_camera()
		var t0 = OS.get_ticks_usec()
		cd.refresh(); ground.update()
		tt += OS.get_ticks_usec() - t0
		yield(self, "idle_frame")
	yield(self, "idle_frame")
	var img = get_root().get_texture().get_data(); img.flip_y()
	img.save_png(OUT % name)
	print(name, " vis ", cd.vis.size(), " trees ", cd.vis_t.size(), " lamps ", cd.vis_l.size(), " cranes ", cd.vis_c.size(), " avg refresh us ", tt / frames, " roofs ", cd.roof_n)

func _run():
	var spots = [["downtown", 16578, 3359, 0.9], ["downtown_far", 16578, 3359, 0.5], ["park", 0, 0, 0.9], ["yard", 15681, 7119, 0.7], ["edge", 300, 300, 0.6]]
	# find a park block and a themed (z>=6) spot
	for b in cd.C.blocks:
		if b.kind == "park" and spots[2][1] == 0:
			spots[2][1] = b.x + b.w / 2; spots[2][2] = b.y + b.h / 2
	for t in cd.C.trees:
		if t.get("k", "") == "scifi":
			spots.append(["scifi", t.x, t.y, 0.9]); break
	for t in cd.C.trees:
		if t.get("k", "") == "ice":
			spots.append(["ice", t.x, t.y, 0.9]); break
	for s in spots:
		var st = _shot(s[0], s[1], s[2], s[3], 30)
		while st is GDScriptFunctionState and st.is_valid(): st = yield(st, "completed")
	# knock over the lamps near the start and redraw
	var n = 0
	for l in cd.lamps:
		if abs(l.x - 16578) < 300 and abs(l.y - 3359) < 250:
			l["down"] = 0.6 + n; n += 1
	var st = _shot("lamps_down", 16578, 3359, 0.9, 3)
	while st is GDScriptFunctionState and st.is_valid(): st = yield(st, "completed")
	# a container yard seen for the first time mid-drive (over budget: containers drawn live, roofs from the pool)
	var yc = null
	for c in cd.cranes:
		if c.ht == 380 and abs(c.x - 15681) > 5000: yc = c
	st = _shot("yard_live", yc.x, yc.y, 0.7, 1)
	while st is GDScriptFunctionState and st.is_valid(): st = yield(st, "completed")
	# drive across the map: roof budget + eviction (more than 320 roofs)
	var t0 = OS.get_ticks_msec(); var worst = 0
	for i in 400:
		R.cam_x = 2000 + i * 70; R.cam_y = 3000 + (i % 50) * 200
		R.apply_camera()
		var rn = cd.roof_n; var a = OS.get_ticks_usec(); cd.refresh(); var d = OS.get_ticks_usec() - a; worst = max(worst, d)
		if d > 15000: print("  slow frame ", i, " us ", d, " roofs ", rn, "->", cd.roof_n, " vis ", cd.vis.size())
		yield(self, "idle_frame")
	var live = 0
	for b in cd.blds:
		if b.has("_vp"): live += 1
	print("sweep ms ", OS.get_ticks_msec() - t0, " worst refresh us ", worst, " live roofs ", live, " roof_n ", cd.roof_n, " vp children ", cd.get_child_count())
	# steady state at one spot
	R.cam_x = 16578; R.cam_y = 3359; R.apply_camera()
	for i in 10:
		cd.refresh(); yield(self, "idle_frame")
	var tt = 0
	for i in 60:
		var a = OS.get_ticks_usec(); cd.refresh(); tt += OS.get_ticks_usec() - a
		yield(self, "idle_frame")
	print("steady refresh us ", tt / 60)
	quit()
