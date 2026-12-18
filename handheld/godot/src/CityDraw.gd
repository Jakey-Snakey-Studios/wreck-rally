extends Node2D
# Scrap City buildings, trees, lamp posts and cranes: the web's drawCity(vw,vh) with roofOf's roof canvases,
# plus the bits of buildCity it needs (unseeded outskirts ring, T.pool roofs, the 600 px draw buckets T.q,
# and the per-visit 68% neon loop).
# Usage: setup(R, C) once (R = Race, C = parsed city.json), then refresh() every frame. Draws in world coordinates.
# The race may set l["down"] (an angle) on a dict of `lamps` to knock a lamp over.

const Art = preload("res://src/CityArt.gd")

var R; var C
var night = true
var blds = []       # city buildings (C.blds dicts) + the outskirts ring (pool roofs)
var outskirts = []  # just the unseeded outskirts ring buildings
var trees = []; var lamps = []; var cranes = []
# draw buckets (web T.q)
const BC = 600
const E = 600
var bw = 0; var bh = 0; var bk = []; var qf = 0
# roofs
var pool = []             # [texture] 12 pool roofs
var pool_vp = []
var roof_n = 0            # T.roofN
var rf_b = 999            # T.rfB
var fr = 0                # T.fr
var neon_tex = {}         # neonSpr cache
var wall_tex = {}         # wallPat cache
var add_mat
# per-frame lists built in refresh()
var vis = []; var vis_t = []; var vis_l = []; var vis_c = []
var cam = Vector2()
var halo; var glow; var top

const C_TRUNK = Color("#4a3524")

func setup(R_, C_):
	R = R_; C = C_
	night = bool(C.get("night", true))
	trees = C.trees; lamps = C.lamps; cranes = C.cranes
	for b in C.blds: blds.append(b)
	var W_ = float(C.W); var H_ = float(C.H)
	# outskirts (buildCity): unseeded filler buildings 600 px round the map, pool roofs
	var RZ = [0, 1, 2, 0, 2, 1, 2, 2, 1, 0, 1]
	var HT = [[60, 130], [150, 400], [40, 70], [50, 95], [60, 120], [90, 220], [30, 70], [40, 90], [200, 520], [60, 160], [80, 260]]
	var CC = 230.0
	var y = -E * 1.0
	while y < H_ + E:
		var x = -E * 1.0
		while x < W_ + E:
			if not (x + CC > -40 and x < W_ + 40 and y + CC > -40 and y < H_ + 40):
				var w = rnd(150, 210); var h = rnd(150, 210); var z = int(randf() * 6)
				var bx = x + rnd(8, CC - w - 8); var by = y + rnd(8, CC - h - 8); var ht = rnd(70, 320)
				rnd(HT[z][0], HT[z][1])   # addB's default height roll (overridden by ht)
				var sd = int(randf() * 1e9)
				var neon = ""
				if z == 1 and randf() < .3 or z == 5 and randf() < .75: neon = pick(["#ff2e7e", "#2fd0ff", "#ffd23f", "#8e44d9", "#3dff8a"])
				var f = {"x": bx, "y": by, "w": w, "h": h, "ht": ht, "rz": RZ[z], "z": z, "seed": sd, "neon": neon,
					"wc1": "#1b1f30" if night else "#777", "wc2": "#131626" if night else "#666", "pool": 1}
				blds.append(f); outskirts.append(f)
			x += CC
		y += CC
	# neon on most buildings (per visit)
	for b in blds:
		if str(b.get("neon", "")) == "" and not b.get("canopy") and str(b.get("cont", "")) == "" and not b.get("roofOnly") and randf() < .68:
			b["neon"] = pick(Art.NEONC)
	# draw buckets
	bw = int(ceil((W_ + 2 * E) / BC)) + 1; bh = int(ceil((H_ + 2 * E) / BC)) + 1
	bk = []
	for _i in bw * bh: bk.append({"b": [], "t": [], "l": []})
	for f in blds: _put("b", f, f.x, f.y, f.x + f.w, f.y + f.h)
	for t in trees: _put("t", t, t.x, t.y, t.x, t.y)
	for l in lamps: _put("l", l, l.x, l.y, l.x, l.y)
	# layers: additive neon halos under the buildings, additive tree glows and the lamp/crane layer above them
	add_mat = CanvasItemMaterial.new(); add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo = Node2D.new(); halo.material = add_mat; halo.show_behind_parent = true; halo.connect("draw", self, "_d_halo", [halo]); add_child(halo)
	glow = Node2D.new(); glow.material = add_mat; glow.connect("draw", self, "_d_glow", [glow]); add_child(glow)
	top = Node2D.new(); top.connect("draw", self, "_d_top", [top]); add_child(top)
	# neonSpr for every colour in use (made once, not mid-drive)
	for b in blds:
		var n = str(b.get("neon", ""))
		if n != "": _neon(n)
	for k in 3:
		_wall(k, 0); _wall(k, 1)
	# T.pool
	for k in 12:
		var vp = _paint(Art.pool_roof(k, night), 220, 220)
		pool_vp.append(vp); pool.append(vp.get_texture())

func rnd(a, b): return a + randf() * (b - a)
func pick(arr): return arr[int(randf() * arr.size())]

func _put(key, o, x0, y0, x1, y1):
	for j in range(max(0, floor((y0 + E) / BC)), min(bh - 1, floor((y1 + E) / BC)) + 1):
		for i in range(max(0, floor((x0 + E) / BC)), min(bw - 1, floor((x1 + E) / BC)) + 1):
			bk[j * bw + i][key].append(o)

func q(key, x0, y0, x1, y1):   # web T.q
	qf += 1
	var r = []
	for j in range(max(0, floor((y0 + E) / BC)), min(bh - 1, floor((y1 + E) / BC)) + 1):
		for i in range(max(0, floor((x0 + E) / BC)), min(bw - 1, floor((x1 + E) / BC)) + 1):
			for o in bk[j * bw + i][key]:
				if o.get("_q", -1) != qf:
					o["_q"] = qf; r.append(o)
	return r

# ---------------------------------------------------------------- roof canvases (one Viewport each, rendered once)
func _paint(cv, w, h):
	var vp = Viewport.new()
	vp.size = Vector2(max(1, int(w)), max(1, int(h)))
	vp.transparent_bg = true; vp.usage = Viewport.USAGE_2D; vp.disable_3d = true; vp.hdr = false
	vp.render_target_v_flip = true; vp.render_target_update_mode = Viewport.UPDATE_ONCE
	vp.gui_disable_input = true
	for L in cv.layers:
		var n = Art.new(); n.ops = L.ops
		if L.add: n.material = add_mat
		vp.add_child(n)
	add_child(vp)
	vp.get_texture().flags = Texture.FLAG_FILTER
	vp.set_meta("fr", fr)
	return vp

func _pool_tex(b): return pool[int(b.seed) % pool.size()]

func _roof_of(b):   # web roofOf: the texture to draw this frame, or null = draw b._cv's ops directly (containers, canopies)
	var cc = b.get("canopy") or str(b.get("cont", "")) != ""
	if b.has("_vp"):
		var vp = b["_vp"]
		if fr > vp.get_meta("fr"):
			if b.has("_cv"): b.erase("_cv")
			return vp.get_texture()
		return null if cc else _pool_tex(b)   # painted this frame: shows from the next frame
	if b.get("pool"): return _pool_tex(b)
	var over = rf_b <= 0
	rf_b -= 1
	if over:
		if not cc: return _pool_tex(b)
		# the web paints containers/canopies even over budget: draw their canvas ops live until a viewport is free
		if not b.has("_cv"): b["_cv"] = Art.roof_of(b, night, R.G)
		return null
	roof_n += 1
	var cv = b["_cv"] if b.has("_cv") else Art.roof_of(b, night, R.G)
	if cc: b["_cv"] = cv
	b["_vp"] = _paint(cv, b.w, b.h)
	if roof_n > 320:
		roof_n = 0
		for o in blds:
			if o.has("_vp") and (o.x - cam.x) * (o.x - cam.x) + (o.y - cam.y) * (o.y - cam.y) > 2600 * 2600:
				o["_vp"].queue_free(); o.erase("_vp")
		for o in blds:
			if o.has("_vp"): roof_n += 1
	return null if cc else _pool_tex(b)

func _roof_draw(b, tex, r, m = Color(1, 1, 1)):
	if tex:
		draw_texture_rect(tex, r, false, m)
		return
	var cv = b["_cv"]   # live ops (normal blend only for containers/canopies)
	var sx = r.size.x / max(1, int(b.w)); var sy = r.size.y / max(1, int(b.h))
	draw_set_transform(r.position, 0, Vector2(sx, sy))
	for L in cv.layers:
		for o in L.ops:
			match o[0]:
				0: draw_rect(o[1], Color(o[2].r, o[2].g, o[2].b, o[2].a * m.a))
				1: draw_circle(o[1], o[2], o[3])
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _neon(c):
	if not neon_tex.has(c): neon_tex[c] = Art.neon_spr(c)
	return neon_tex[c]

func _wall(k, dk):
	var key = k * 2 + dk
	if not wall_tex.has(key): wall_tex[key] = Art.wall_pat(k, dk)
	return wall_tex[key]

# ---------------------------------------------------------------- per frame
func refresh():
	fr += 1
	rf_b = 999 if fr < 5 else 4
	cam = Vector2(R.cam_x, R.cam_y)
	var X = cam.x; var Y = cam.y
	var vw = 320.0 / R.cam_z + 90; var vh = 240.0 / R.cam_z + 90
	vis = q("b", X - vw - 200, Y - vh - 200, X + vw + 200, Y + vh + 200)
	vis.sort_custom(self, "_by_ht")
	for b in vis: b["_tex"] = _roof_of(b)
	vis_t = q("t", X - vw - 60, Y - vh - 60, X + vw + 60, Y + vh + 60)
	vis_l = q("l", X - vw - 30, Y - vh - 30, X + vw + 30, Y + vh + 30)
	vis_c = []
	for c in cranes:
		if abs(c.x - X) > vw + 400 or abs(c.y - Y) > vh + 400: continue
		c["a"] = c.a + c.s * .016
		vis_c.append(c)
	update(); halo.update(); glow.update(); top.update()

func _by_ht(a, b): return a.ht < b.ht

# Lighting pass: building neon lights for the race's light map (web: [b.x+b.w/2, b.y+b.h+14, 95, b.neon, .55]).
func neon_lights(x0, y0, x1, y1):
	var r = []
	for b in q("b", x0, y0, x1, y1):
		var n = str(b.get("neon", ""))
		if n != "": r.append([b.x + b.w / 2.0, b.y + b.h + 14, n])
	return r

func _ln(ci, a, b, c, w):   # thick line (butt caps) as a quad: Godot 3.5's own thick lines fail triangulation when short
	var d = b - a; var l = d.length()
	if l < 0.01: return
	var n = Vector2(-d.y, d.x) * (w * 0.5 / l)
	ci.draw_primitive(PoolVector2Array([a + n, b + n, b - n, a - n]), PoolColorArray([c]), PoolVector2Array())

func _pr(x, y, f): return Vector2(cam.x + (x - cam.x) * f, cam.y + (y - cam.y) * f)

func _d_halo(ci):
	if not night: return
	var m = Color(1, 1, 1, .7)
	for b in vis:
		var n = str(b.get("neon", ""))
		if n == "" or b.get("roofOnly"): continue
		ci.draw_texture_rect(_neon(n), Rect2(b.x - 110, b.y - 110, b.w + 220, b.h + 220), false, m)

func _wall_poly(b, dk, pts, ax, ay, bx_, by_, ox, oy):
	var iscont = str(b.get("cont", "")) != ""
	if iscont:
		draw_primitive(pts, PoolColorArray([Color(0, 0, 0, (0x77 if dk else 0x55) / 255.0)]), PoolVector2Array())
		return
	if not night or b.ht < 45:
		draw_primitive(pts, PoolColorArray([Art.col(b.wc2 if dk else b.wc1)]), PoolVector2Array())
		return
	var s = int(b.seed)
	var tex = _wall(2 if s % 7 == 0 else (1 if s % 3 == 0 else 0), dk)
	# pattern matrix [ax, ay, bx/n, by/n, ox, oy] (n = ht*.9): world = (ax*u + bx/n*v + ox, ay*u + by/n*v + oy)
	var n = b.ht * .9
	var a = ax; var c = bx_ / n; var bb = ay; var d = by_ / n
	var det = a * d - c * bb
	if abs(det) < 1e-6: return
	var uvs = PoolVector2Array()
	for p in pts:
		var px = p.x - ox; var py = p.y - oy
		var u = (d * px - c * py) / det; var v = (-bb * px + a * py) / det
		uvs.append(Vector2(u / 96.0, v / 96.0))
	draw_primitive(pts, PoolColorArray([Color(1, 1, 1)]), uvs, tex)

func _draw():
	var X = cam.x; var Y = cam.y
	for b in vis:
		var tex = b["_tex"]
		if b.get("roofOnly"):
			_roof_draw(b, tex, Rect2(b.x - 6, b.y - 10, b.w + 12, b.h + 12), Color(1, 1, 1, .82))
			continue
		var f = 1 + b.ht / 1600.0
		var x0 = X + (b.x - X) * f; var y0 = Y + (b.y - Y) * f; var x1 = X + (b.x + b.w - X) * f; var y1 = Y + (b.y + b.h - Y) * f
		if X < b.x:
			_wall_poly(b, 0, PoolVector2Array([Vector2(b.x, b.y), Vector2(b.x, b.y + b.h), Vector2(x0, y1), Vector2(x0, y0)]), 0, 1, x0 - b.x, y0 - b.y, b.x, b.y)
		elif X > b.x + b.w:
			_wall_poly(b, 0, PoolVector2Array([Vector2(b.x + b.w, b.y), Vector2(b.x + b.w, b.y + b.h), Vector2(x1, y1), Vector2(x1, y0)]), 0, 1, x1 - b.x - b.w, y0 - b.y, b.x + b.w, b.y)
		if Y < b.y:
			_wall_poly(b, 1, PoolVector2Array([Vector2(b.x, b.y), Vector2(b.x + b.w, b.y), Vector2(x1, y0), Vector2(x0, y0)]), 1, 0, x0 - b.x, y0 - b.y, b.x, b.y)
		elif Y > b.y + b.h:
			_wall_poly(b, 1, PoolVector2Array([Vector2(b.x, b.y + b.h), Vector2(b.x + b.w, b.y + b.h), Vector2(x1, y1), Vector2(x0, y1)]), 1, 0, x0 - b.x, y1 - b.y - b.h, b.x, b.y + b.h)
		_roof_draw(b, tex, Rect2(x0, y0, x1 - x0, y1 - y0))
	# trees (glowing parts of the scifi / void theme trees go to the additive layer)
	for t in vis_t:
		var f = 1 + t.ht / 1600.0; var p = _pr(t.x, t.y, f); var r = t.r; var k = t.get("k", "")
		var base = Vector2(t.x, t.y)
		if k == null or k == "":
			_ln(self, base, p, C_TRUNK, 5)
			draw_circle(p, r, Color("#0f2a1c") if night else Color("#1f5a2a"))
			draw_circle(p - Vector2(r * .2, r * .2), r * .68, Color("#173a26") if night else Color("#2f7a3a"))
			draw_circle(p - Vector2(r * .35, r * .35), r * .3, Color("#1f4a30") if night else Color("#4a9a52"))
		elif k == "waste" or k == "hell":
			var lc = Color("#1a0c08") if k == "hell" else C_TRUNK
			_ln(self, base, p, lc, 4)
			for i in 5:
				var a = i / 5.0 * TAU + t.x * .01
				_ln(self, p, p + Vector2(cos(a), sin(a)) * r, lc, 4)
			if k == "hell": draw_circle(p, 3, Color("#ff6a1a"))
		elif k == "ice":
			_ln(self, base, p, C_TRUNK, 5)
			draw_circle(p, r, Color("#0f2a24") if night else Color("#1d4f3a"))
			draw_circle(p - Vector2(r * .2, r * .2), r * .62, Color("#c8d8e8") if night else Color("#f4f8fa"))
			draw_circle(p + Vector2(r * .3, r * .3), r * .3, Color("#173a30") if night else Color("#2a6a4c"))
		elif k == "scifi":
			_ln(self, base, p, Color("#1c2438"), 6)
			draw_circle(p, r * .7, Color("#10203a"))
		elif k == "void":
			for i in 4:
				var a = i * 1.57 + t.x * .003
				var pts = PoolVector2Array([p + Vector2(cos(a + 1.57), sin(a + 1.57)) * 3, p + Vector2(cos(a), sin(a)) * r * 1.3, p - Vector2(cos(a + 1.57), sin(a + 1.57)) * 3])
				draw_primitive(pts, PoolColorArray([Color(["#8a4aff", "#c084ff", "#5a2ad0", "#e0c8ff"][i])]), PoolVector2Array())

func _d_glow(ci):
	for t in vis_t:
		var k = t.get("k", "")
		if k != "scifi" and k != "void": continue
		var p = _pr(t.x, t.y, 1 + t.ht / 1600.0); var r = t.r
		if k == "scifi":
			ci.draw_circle(p, r * 1.1, Color(47 / 255.0, 208 / 255.0, 1, .35))
			ci.draw_circle(p, r * .3, Color("#bff4ff"))
		else:
			ci.draw_circle(p, r * 1.3, Color(192 / 255.0, 132 / 255.0, 1, .25))

func _d_top(ci):
	var lp = Color("#22252a"); var fl = Color("#3a3f46"); var bulb = Color("#ffe9b0") if night else fl
	for l in vis_l:
		if l.has("down") and l.down != null:
			var dv = Vector2(cos(l.down), sin(l.down))
			_ln(ci, Vector2(l.x, l.y), Vector2(l.x, l.y) + dv * 40, lp, 3)
			ci.draw_circle(Vector2(l.x, l.y) + dv * 42, 4.5, fl)
			continue
		var p = _pr(l.x, l.y, 1 + 55 / 1600.0)
		_ln(ci, Vector2(l.x, l.y), p, lp, 3)
		ci.draw_circle(p, 4.5, bulb)
	var yel = Color("#c9a12a")
	for c in vis_c:
		var p = _pr(c.x, c.y, 1 + c.ht / 1600.0); var dv = Vector2(cos(c.a), sin(c.a))
		_ln(ci, Vector2(c.x, c.y), p, yel, 9)
		var back = p - dv * c.arm * .3; var tip = p + dv * c.arm
		_ln(ci, back, tip, yel, 7)
		_ln(ci, back, tip, Color("#8a6a12"), 2)
		ci.draw_rect(Rect2(back.x - 9, back.y - 9, 18, 18), Color("#55595f"))
		ci.draw_rect(Rect2(p.x - 7, p.y - 7, 14, 14), Color("#e8e2d4"))
		var hk = p + dv * c.arm * .8
		ci.draw_rect(Rect2(hk.x - 14, hk.y - 6, 28, 12), Color("#b8452f"))
