extends Node2D
# Effects: bullets and tracers, skid marks, sparks, smoke, dust and the Blender fireball flipbook.
# Everything is pooled so the handheld never allocates mid-race.

var G; var R
var bullets = []          # [pos, vel, life, owner, dmg]
var skids = PoolVector2Array()
var skid_max = 900
var skid_i = 0
var parts = []            # {s: Sprite, v, life, max, grow, fade}
var pool = []
var flips = []
var flip_tex: Texture
var regions = {}
var skid_layer: Node2D

func setup(main, race):
	G = main; R = race
	flip_tex = load("res://assets/fx/explflip.png")
	for n in ["smk", "smkd", "spark", "dust", "muz2", "x1", "x2"]:
		var r = G.D.atlas[n]
		var at = AtlasTexture.new()
		at.atlas = G.atlas_tex
		at.region = Rect2(r[0], r[1], r[2], r[3])
		regions[n] = at
	for i in 70:
		var s = Sprite.new()
		s.visible = false
		add_child(s)
		pool.append(s)

func _get_sprite():
	if pool.size() > 0: return pool.pop_back()
	var oldest = parts.pop_front()
	return oldest.s

func _part(tex, pos, v, life, sc, grow, col = Color(1, 1, 1), rot = 0.0):
	var s = _get_sprite()
	s.texture = regions[tex]
	s.position = pos
	s.scale = Vector2(sc, sc)
	s.rotation = rot if rot != 0.0 else randf() * TAU
	s.modulate = col
	s.visible = true
	parts.append({"s": s, "v": v, "life": life, "max": life, "grow": grow, "a": col.a})

func smoke(pos, dark):
	_part("smkd" if dark else "smk", pos, Vector2(rand_range(-15, 15), rand_range(-15, 15)), 1.1, 0.22, 0.5, Color(1, 1, 1, 0.55 if dark else 0.4))

func dust(pos, col):
	col.a = 0.6
	_part("dust", pos, Vector2(rand_range(-20, 20), rand_range(-20, 20)), 0.5, 0.25, 0.6, col)

func sparks(pos, n):
	for i in n:
		var v = Vector2(rand_range(90, 260), 0).rotated(randf() * TAU)
		_part("spark", pos, v, 0.22, rand_range(0.18, 0.32), -0.4, Color(1, 0.9, 0.6), v.angle())

func explode(pos, size):
	var s = _get_sprite()
	s.texture = flip_tex
	s.hframes = 6; s.vframes = 6; s.frame = 0
	s.position = pos
	s.rotation = randf() * TAU
	s.scale = Vector2(1.9, 1.9) * size
	s.modulate = Color(1, 1, 1)
	s.visible = true
	flips.append({"s": s, "t": 0.0, "d": 0.95})
	for i in 6:
		_part("smkd", pos + Vector2(rand_range(-25, 25), rand_range(-25, 25)), Vector2(rand_range(-40, 40), rand_range(-40, 40)), 1.6, 0.45, 0.6, Color(1, 1, 1, 0.7))
	sparks(pos, 10)

func bullet(pos, vel, owner, dmg):
	if bullets.size() > 160: bullets.pop_front()
	bullets.append([pos, vel, 0.5, owner, dmg])

func skid_mark(a, b):
	if skids.size() < skid_max * 2:
		skids.append(a); skids.append(b)
	else:
		skids[skid_i * 2] = a; skids[skid_i * 2 + 1] = b
		skid_i = (skid_i + 1) % skid_max
	skid_layer.update()

func step(dt):
	# bullets
	var i = 0
	while i < bullets.size():
		var b = bullets[i]
		b[0] += b[1] * dt
		b[2] -= dt
		var hit = false
		for c in R.cars:
			if c == b[3] or not c.alive or c.ghost > 0: continue
			if b[0].distance_squared_to(c.position) < c.r * c.r:
				c.damage(b[4], b[3])
				c.vel += b[1].normalized() * 6.0
				sparks(b[0], 2)
				if b[3].player or c.player: G.sfx("hit%d" % (1 + randi() % 3), -10.0 if c.player else -8.0, rand_range(0.9, 1.1), 0.06)
				hit = true
				break
		if hit or b[2] <= 0:
			if not hit and b[2] > 0: sparks(b[0], 1)
			bullets.remove(i)
		else:
			i += 1
	# particles
	i = 0
	while i < parts.size():
		var p = parts[i]
		p.life -= dt
		if p.life <= 0:
			p.s.visible = false
			pool.append(p.s)
			parts.remove(i)
			continue
		p.s.position += p.v * dt
		p.v *= exp(-2.0 * dt)
		p.s.scale += Vector2(p.grow, p.grow) * dt
		p.s.modulate.a = p.a * (p.life / p.max)
		i += 1
	i = 0
	while i < flips.size():
		var f = flips[i]
		f.t += dt
		var k = f.t / f.d
		if k >= 1.0:
			f.s.visible = false
			f.s.hframes = 1; f.s.vframes = 1; f.s.frame = 0
			pool.append(f.s)
			flips.remove(i)
			continue
		f.s.frame = min(35, int(k * 36))
		f.s.modulate.a = 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
		i += 1
	update()

func _draw():
	for b in bullets:
		var tail = b[0] - b[1].normalized() * 22.0
		draw_line(tail, b[0], Color(1.0, 0.68, 0.13, 0.95) if b[3].player else Color(1.0, 0.85, 0.5, 0.8), 2.4)
