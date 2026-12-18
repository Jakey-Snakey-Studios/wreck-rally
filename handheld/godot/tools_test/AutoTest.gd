extends Node
# Test driver (only runs with --autotest): walks every screen, races on autopilot, saves screenshots and timings.
var G
var out = "/tmp/claude-0/s/634945047899/scratchpad/shots/"
func _ready():
	G = get_parent()
	Directory.new().make_dir_recursive(out)
	pause_mode = PAUSE_MODE_PROCESS
	var track = 0
	for a in OS.get_cmdline_args():
		if a.begins_with("--track="): track = int(a.split("=")[1])
	yield(_wait(3.0), "completed")
	_shot("01_title")
	G.show_select(); yield(_wait(0.5), "completed"); _shot("02_garage_car")
	G.pick_car = 3; G.screen.step = 1; G.screen.update()
	G.pick_track = track
	yield(_wait(0.4), "completed"); _shot("03_garage_track")
	G.autopilot = true
	G.start_race()
	yield(_wait(1.5), "completed"); _shot("04_countdown")
	yield(_wait(5.0), "completed"); _shot("05_race")
	var t0 = OS.get_ticks_msec(); var f0 = Engine.get_frames_drawn()
	yield(_wait(10.0), "completed"); _shot("06_race")
	print("FPS_SAMPLE ", (Engine.get_frames_drawn() - f0) * 1000.0 / (OS.get_ticks_msec() - t0))
	var r = G.screen.race
	r.me.damage(999, r.cars[0]); yield(_wait(0.35), "completed"); _shot("07_wreck")
	yield(_wait(4.0), "completed")
	G.screen._set_paused(true); yield(_wait(0.3), "completed"); _shot("08_pause"); G.screen._set_paused(false)
	var limit = 240.0
	while is_instance_valid(G.screen) and G.screen.has_method("_on_finished") and limit > 0:
		yield(_wait(1.0), "completed"); limit -= 1
		if int(limit) % 30 == 0: print("lap ", r.me.lap, " pos ", r.position_of(r.me), " seg ", r.me.seg, " hp ", r.me.hp)
	yield(_wait(0.6), "completed"); _shot("09_results")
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
