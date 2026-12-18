extends SceneTree
func _init():
	var R = load("res://src/SRand.gd")
	for sd in [1, 1007919, 4242, -5, 123456789]:
		var g = R.new(sd); var o = []
		for i in 4: o.append("%.9f" % g.random())
		print(sd, " ", o)
	quit()
