extends Node2D
# Tyre marks under the cars: one draw call for the whole ring buffer.
var fx
func _draw():
	if fx and fx.skids.size() > 1:
		draw_multiline(fx.skids, Color(0.07, 0.06, 0.05, 0.32), 4.0)
