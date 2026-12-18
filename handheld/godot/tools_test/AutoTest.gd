extends Node
# Test driver (only runs with --autotest): title, then a Quick Race on autopilot, with screenshots and timings.
var G
var out = "/tmp/claude-0/s/634945047899/scratchpad/shots/"
func _ready():
	G = get_parent()
	Directory.new().make_dir_recursive(out)
	pause_mode = PAUSE_MODE_PROCESS
	var track = 0; var tier = 1
	for a in OS.get_cmdline_args():
		if a.begins_with("--track="): track = int(a.split("=")[1])
		if a.begins_with("--tier="): tier = int(a.split("=")[1])
		if a.begins_with("--med="): G.S.med[str(track)] = int(a.split("=")[1])   # preset a track medal (put after --track)
	yield(_wait(4.0), "completed")
	_shot("01_title")
	if "--city" in OS.get_cmdline_args():
		yield(_city(), "completed"); return
	G.show_quick(); yield(_wait(0.6), "completed"); _shot("01b_quick")
	var o = G.mkOffer(tier, 0, track, {"quick": 1})
	G.show_brief(o); yield(_wait(0.6), "completed"); _shot("01c_brief")
	G.autopilot = true
	o.mk = {}; o.job = o.jobOffer
	G.start_race(o)
	yield(_wait(1.5), "completed"); _shot("02_countdown")
	yield(_wait(6.0), "completed"); _shot("03_race")
	var t0 = OS.get_ticks_msec(); var f0 = Engine.get_frames_drawn()
	yield(_wait(8.0), "completed"); _shot("04_race")
	print("FPS_SAMPLE ", (Engine.get_frames_drawn() - f0) * 1000.0 / (OS.get_ticks_msec() - t0))
	var r = G.screen.race
	yield(_wait(6.0), "completed"); _shot("05_race")
	G.screen._pause(); yield(_wait(0.3), "completed"); _shot("06_pause"); G.screen._resume()
	var limit = 200.0
	while is_instance_valid(G.screen) and G.screen.has_method("_on_finished") and limit > 0:
		yield(_wait(1.0), "completed"); limit -= 1
		if int(limit) % 20 == 0: print("lap ", r.me.lap, " seg ", r.me.seg, " hp ", r.me.hp, " alive ", r.me.alive)
	yield(_wait(0.6), "completed"); _shot("07_results")
	print("AUTOTEST_DONE")
	get_tree().quit()
# Scrap City: drive on autopilot, sample FPS, open the pause menu and the City Map, then quit (Left Town)
func _city():
	G.autopilot = true
	G.start_race({"city": true, "tier": 0, "track": 1, "rivals": []})
	yield(_wait(1.5), "completed"); _shot("c02_countdown")
	yield(_wait(4.0), "completed"); _shot("c03_city")
	var r = G.screen.race
	for a in OS.get_cmdline_args():
		if a.begins_with("--hide="):
			for nm in a.split("=")[1].split(","):
				if nm == "hud": G.screen.hud.visible = false
				else: r.get(nm).visible = false
	for k in 6:
		var t0 = OS.get_ticks_msec(); var f0 = Engine.get_frames_drawn()
		yield(_wait(8.0), "completed"); _shot("c04_city_%d" % k)
		var n = 0; var pk = 0
		for c in r.cars:
			if c.civ and not c.parked: n += 1
			if c.parked: pk += 1
		print("FPS_SAMPLE ", (Engine.get_frames_drawn() - f0) * 1000.0 / (OS.get_ticks_msec() - t0), " cars ", r.cars.size(), " traffic ", n, " parked ", pk,
			" props ", r.props.size(), " act ", r.pact.size(), " peds ", r.peds.peds.size(), " pos ", int(r.me.x), ",", int(r.me.y), " hp ", int(r.me.hp), " kc ", r.kc, " heat ", r.heat)
	G.screen._pause(); yield(_wait(0.4), "completed"); _shot("c05_pause")
	G.screen._on_pause(1); yield(_wait(1.5), "completed"); _shot("c06_map")
	G.screen.cmap.emit_signal("closed"); yield(_wait(0.3), "completed")
	G.screen._on_pause(4); yield(_wait(1.0), "completed"); _shot("c07_results")
	print("AUTOTEST_DONE")
	get_tree().quit()

func _wait(s):
	var t = get_tree().create_timer(s, true)
	yield(t, "timeout")
func _shot(n):
	var img = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png(out + n + ".png")
	print("SHOT ", n)
