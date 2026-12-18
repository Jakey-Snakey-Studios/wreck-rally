extends SceneTree
# compile check + route parity with the web routeUpdate (compare with the node reference output)
class FR extends Node2D:
	var me = {"x": 0.0, "y": 0.0}; var t = 0.0; var T = null
	var G
	func say(a, b = 1, c = "", d = 1): pass
	func sfx(a, b = 1.0, c = 1.0, d = 0.0): pass
class FG extends Node:
	func font(k, s, o = 0, c = Color()): return DynamicFont.new()
func _init():
	for p in ["res://src/CityNav.gd", "res://src/CityMap.gd"]:
		print(p, " ", "OK" if load(p) != null else "FAIL")
	var f = File.new(); f.open("res://assets/city/city.json", File.READ); var C = JSON.parse(f.get_as_text()).result; f.close()
	var R = FR.new(); R.G = FG.new()
	var nav = load("res://src/CityNav.gd").new(); nav.setup(R, C)
	for q in [[16578,3359,18978,5063],[16578,3359,500,16000],[30000,15000,12000,1000],[2000,2000,33000,16000],[16000,9000,16000,2000]]:
		R.me = {"x": float(q[0]), "y": float(q[1])}; nav.wpt = {"x": q[2], "y": q[3]}
		var t0 = OS.get_ticks_usec(); nav.route_update(); var us = OS.get_ticks_usec() - t0
		var s = []
		for p in nav.route: s.append("[%d,%d]" % [p[0], p[1]])
		print("[" + PoolStringArray(s).join(",") + "]"); printerr("us ", us)
	quit()
