extends SceneTree
func _init():
	for f in ["SRand", "City", "CityRun", "CityNav", "CityMap", "Peds", "CityArt", "CityDraw", "Track", "Car", "World", "Fx", "Lights", "Race", "Hud", "Settings", "RaceScreen", "Title", "Main", "Menu", "Quick", "Brief", "Results", "Logo", "Ui"]:
		var s = load("res://src/%s.gd" % f)
		print(f, " ", "OK" if s and s.can_instance() else "FAIL")
	quit()
