extends Node2D
# Scrap City art helpers (web: roofCv, canopy, contCv, roofNight, themeRoof, roofOf's tint + neon tubes, neonSpr, wallPat).
# Two roles:
#  - as a node: one paint layer inside a roof Viewport; it replays the recorded ops list once (the viewport renders once).
#  - as a library (static funcs): records a roof's canvas drawing into a Cv (a list of layers, a new layer each time the
#    compositing switches between normal and 'lighter'), using SRand for the web's seeded() parts so the art matches number for number.

const SRand = preload("res://src/SRand.gd")
const TAU_ = PI * 2

const RNT = ["rgba(10,14,44,.6)", "rgba(34,12,48,.58)", "rgba(6,30,40,.58)", "rgba(40,16,10,.55)", "rgba(14,20,52,.6)", "rgba(30,8,44,.58)",
	"rgba(6,30,40,.58)", "rgba(20,22,50,.56)", "rgba(6,10,36,.62)", "rgba(44,12,8,.55)", "rgba(24,8,52,.6)"]
const NEONC = ["#ff2e7e", "#2fd0ff", "#3dff8a", "#c084ff", "#ffd23f", "#ff7a1a"]
const ZTH = {6: "waste", 7: "ice", 8: "scifi", 9: "hell", 10: "void"}
const ROOFT = {6: ["rgba(176,130,70,.5)", 0], 7: ["rgba(250,252,255,.7)", 0], 8: ["rgba(12,20,50,.55)", 1], 9: ["rgba(70,14,6,.55)", 2], 10: ["rgba(40,14,80,.55)", 1]}

# ---------------------------------------------------------------- paint layer (node role)
var ops = []

func _draw():
	for o in ops:
		match o[0]:
			0: draw_rect(o[1], o[2])
			1:
				if o[2] > 0.5: draw_circle(o[1], o[2], o[3])
			2:
				draw_set_transform(o[2], 0, Vector2(o[5], o[5]))
				draw_string(o[1], Vector2.ZERO, o[3], o[4])
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
			3:
				if o[2] > 0.5 and o[4] > 0: draw_arc(o[1], o[2], 0, TAU_, 48, o[3], o[4])

# ---------------------------------------------------------------- web colour strings
static func col(s): return Cv.parse(s)

# ---------------------------------------------------------------- unseeded rng with SRand's interface (web M.random/rnd/pick)
class URand:
	func random(): return randf()
	func rnd(a = 1.0, b = null): return randf() * a if b == null else a + randf() * (b - a)
	func pick(arr): return arr[int(randf() * arr.size())]

# ---------------------------------------------------------------- canvas recorder
class Cv:
	var layers = []   # [{add: bool, ops: []}]
	var add = false   # globalCompositeOperation == 'lighter'
	var alpha = 1.0   # globalAlpha
	func _ops():
		if layers.empty() or layers[-1].add != add: layers.append({"add": add, "ops": []})
		return layers[-1].ops
	func _c(c):
		var k = c if c is Color else col_(c)
		k.a *= alpha
		return k
	static func parse(s):
		if s is Color: return s
		s = str(s)
		if s.begins_with("rgba(") or s.begins_with("rgb("):
			var p = s.substr(s.find("(") + 1, s.find(")") - s.find("(") - 1).split(",")
			return Color(float(p[0]) / 255.0, float(p[1]) / 255.0, float(p[2]) / 255.0, float(p[3]) if p.size() > 3 else 1.0)
		var h = s.substr(1)
		if h.length() == 3 or h.length() == 4:   # #rgb / #rgba (CSS order)
			var e = ""
			for ch in h: e += ch + ch
			h = e
		var r = ("0x" + h.substr(0, 2)).hex_to_int() / 255.0
		var g = ("0x" + h.substr(2, 2)).hex_to_int() / 255.0
		var b = ("0x" + h.substr(4, 2)).hex_to_int() / 255.0
		var a = ("0x" + h.substr(6, 2)).hex_to_int() / 255.0 if h.length() >= 8 else 1.0
		return Color(r, g, b, a)
	static func col_(s): return parse(s)
	func rect(x, y, w, h, c):   # fillRect (negative sizes normalise like canvas)
		if w < 0:
			x += w; w = -w
		if h < 0:
			y += h; h = -h
		if w <= 0 or h <= 0: return
		_ops().append([0, Rect2(x, y, w, h), _c(c)])
	func srect(x, y, w, h, c, lw):   # strokeRect as four non-overlapping bands centred on the path
		if w < 0:
			x += w; w = -w
		if h < 0:
			y += h; h = -h
		var k = _c(c); var o = _ops(); var hl = lw / 2.0
		if w <= lw or h <= lw:
			o.append([0, Rect2(x - hl, y - hl, w + lw, h + lw), k])
			return
		o.append([0, Rect2(x - hl, y - hl, w + lw, lw), k])
		o.append([0, Rect2(x - hl, y + h - hl, w + lw, lw), k])
		o.append([0, Rect2(x - hl, y + hl, lw, h - lw), k])
		o.append([0, Rect2(x + w - hl, y + hl, lw, h - lw), k])
	static func erf_(x):
		var sg = sign(x); x = abs(x)
		var t = 1.0 / (1.0 + 0.3275911 * x)
		return sg * (1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x))
	# canvas shadowBlur under a stroke (shadow = the stroke blurred, sigma blur/2, drawn `passes` times): nested bands
	# whose stacked alpha follows the blurred stroke's profile 1-(1-p(d))^passes, p(d) = erf box of the stroke width.
	func glow_srect(x, y, w, h, c, lw, blur, passes = 1):
		var k = col_(c) if not (c is Color) else c
		var sg = blur / 2.0 * sqrt(2.0); var hl = lw / 2.0; var N = 6; var step = blur * 1.5 / N
		var C = []
		for i in N + 1:
			var d = hl + step * (i + 0.5)
			var p = 0.5 * (erf_((d + hl) / sg) - erf_((d - hl) / sg))
			C.append(1.0 - pow(1.0 - p, passes))
		C.append(0.0)
		for i in range(N, -1, -1):   # outermost first
			var a = 1.0 - (1.0 - C[i]) / (1.0 - C[i + 1])
			if a <= 0.004: continue
			srect(x, y, w, h, Color(k.r, k.g, k.b, k.a * a), lw + 2 * step * (i + 1))
	func circle(x, y, r, c):
		if r <= 0: return
		_ops().append([1, Vector2(x, y), r, _c(c)])
	func ring(x, y, r, c, lw):
		_ops().append([3, Vector2(x, y), r, _c(c), lw])
	func text(font, s, cx, cy, c, sc = 1.0):   # textAlign center, textBaseline middle; sc = px size / font size
		var sz = font.get_string_size(s) * sc
		var base = cy + (font.get_ascent() - font.get_descent()) * sc / 2.0
		_ops().append([2, font, Vector2(cx - sz.x / 2.0, base), s, _c(c), sc])

# ---------------------------------------------------------------- web roofCv(w,h,z)
static func roof_cv(cv, rr, w, h, z, G):
	var c0
	if z == 1: c0 = rr.pick(["#70757d", "#5f6670", "#7c7469", "#565d6b", "#8a8580"])
	elif z == 0: c0 = rr.pick(["#6e665c", "#5c5f58", "#77695a", "#4f5560"])
	else: c0 = rr.pick(["#a4513f", "#7f4a3a", "#59677a", "#8a7a5c", "#6a7f66", "#9a6a4a"])
	cv.rect(0, 0, w, h, c0)
	if z == 2:
		if w > h: cv.rect(0, h / 2.0, w, h / 2.0, "#0003")
		else: cv.rect(w / 2.0, 0, w / 2.0, h, "#0003")
		var k = 6
		while k < max(w, h):
			if w > h: cv.rect(k, 0, 1, h, "#0002")
			else: cv.rect(0, k, w, 1, "#0002")
			k += 9
		if w > h: cv.rect(0, h / 2.0 - 1, w, 2, "#fff4")
		else: cv.rect(w / 2.0 - 1, 0, 2, h, "#fff4")
		cv.rect(w * .22, h * .22, 9, 9, "#3a2a24")
		cv.rect(w * .22 + 2, h * .22 + 2, 5, 5, "#1a1410")
	else:
		cv.rect(0, 0, w, 5, "#ffffff22"); cv.rect(0, 0, 5, h, "#ffffff22")
		cv.rect(0, h - 5, w, 5, "#00000033"); cv.rect(w - 5, 0, 5, h, "#00000033")
		cv.rect(9, 9, w - 18, h - 18, "#0002")
		if z == 0:
			var k = 12
			while k < w - 12:
				cv.rect(k, 9, 2, h - 18, "#0002")
				k += 12
		var n = 3 + int(rr.random() * 4)
		for _k in n:
			var x = rr.rnd(14, max(15, w - 42)); var y = rr.rnd(14, max(15, h - 42)); var t = rr.random()
			if t < .4:
				cv.rect(x + 3, y + 3, 22, 18, "#0003"); cv.rect(x, y, 22, 18, "#b8bcc2"); cv.circle(x + 11, y + 9, 6, "#55595f")
			elif t < .65:
				cv.rect(x, y, 26, 16, "#8fb7d1"); cv.rect(x + 2, y + 2, 10, 5, "#ffffff66")
			elif t < .8 and z == 1:
				cv.circle(x + 15, y + 15, 13, "#0003"); cv.circle(x + 12, y + 12, 13, "#4a4038"); cv.circle(x + 12, y + 12, 9, "#6a5a4c")
			else:
				cv.rect(x, y, 8, 24, "#3d4147"); cv.rect(x, y, 24, 6, "#3d4147")
		if z == 1 and rr.random() < .18 and w > 100 and h > 100:
			cv.ring(w / 2.0, h / 2.0, 30, "#ffd23f", 4)
			if G: cv.text(G.font("title", 34), "H", w / 2.0, h / 2.0 + 2, "#ffd23f")

# ---------------------------------------------------------------- web canopy / contCv
static func canopy(cv, w, h):
	cv.rect(0, 0, w, h, "#e8e2d4")
	cv.rect(0, 0, w, 10, "#e3261b"); cv.rect(0, h - 10, w, 10, "#e3261b")
	var k = 18
	while k < w:
		cv.rect(k, 10, 2, h - 20, "#0002"); k += 18

static func cont_cv(cv, w, h, c):
	cv.rect(0, 0, w, h, c)
	var hz = w > h; var k = 4
	while k < (w if hz else h):
		if hz: cv.rect(k, 0, 2, h, "#0003")
		else: cv.rect(0, k, w, 2, "#0003")
		k += 6
	cv.srect(1, 1, w - 2, h - 2, "#0005", 2)
	if hz: cv.rect(0, 0, w, 3, "#fff2")
	else: cv.rect(0, 0, 3, h, "#fff2")

# ---------------------------------------------------------------- web roofNight(g,b) (run under seeded(b.seed+5))
static func roof_night(cv, rr, b, G):
	var w = float(b.w); var h = float(b.h)
	if w < 40 or h < 40: return
	var n = min(6, int(w * h / 5000.0) + 1)
	for _i in n:
		if rr.random() < .45: continue
		var x = rr.rnd(10, w - 34); var y = rr.rnd(10, h - 26); var c = rr.pick(["#ffd27a", "#ffe9b0", "#9fd8ff"])
		cv.add = true; cv.alpha = .25; cv.rect(x - 5, y - 5, 34, 26, c)
		cv.alpha = .85; cv.rect(x, y, 24, 16, c)
		cv.add = false; cv.alpha = 1.0; cv.rect(x + 11, y, 2, 16, "#0008")
	if float(b.ht) > 200:
		for q in [[6, 6], [w - 6, 6], [6, h - 6], [w - 6, h - 6]]:
			cv.add = true; cv.circle(q[0], q[1], 6, "rgba(255,40,40,.35)")
			cv.add = false; cv.circle(q[0], q[1], 2.2, "#ff4a3a")
	var sd = int(b.seed)
	if w > 110 and h > 80 and int(b.rz) != 1 and rr.random() < .35:
		var t = str(sd % 89 + 10)
		cv.alpha = .22
		if G: cv.text(G.font("title", 64), t, w / 2.0, h / 2.0, "#e8e0d0", min(w, h) * .5 / 64.0)
		cv.alpha = 1.0
	elif w > 120 and h > 60 and rr.random() < .3:
		var bw = min(w * .7, 120); var bh = 14.0; var x = (w - bw) / 2.0; var y = h * .18
		var c = b.neon if str(b.get("neon", "")) != "" else rr.pick(["#ff2e7e", "#2fd0ff", "#ffd23f", "#3dff8a"])
		cv.rect(x, y, bw, bh, "#0a0b10")
		cv.add = true; cv.alpha = .3; cv.rect(x - 4, y - 4, bw + 8, bh + 8, c)
		cv.alpha = .9
		var k = 4
		while k < bw - 6:
			cv.rect(x + k, y + 4, 5, bh - 8, c); k += 9
		cv.add = false; cv.alpha = 1.0

# ---------------------------------------------------------------- web themeRoof(b) (unseeded)
static func theme_roof(cv, rr, b):
	var z = int(b.z)
	if not ROOFT.has(z): return
	var q = ROOFT[z]; var w = float(b.w); var h = float(b.h)
	cv.rect(0, 0, w, h, q[0])
	if z == 7:
		var i = 0
		while i < w * h / 600.0:
			var px = rr.rnd(w); var py = rr.rnd(h); var r = rr.rnd(2, 6)
			cv.circle(px, py, r, "#ffffff"); i += 1
	var neon = str(b.get("neon", ""))
	if q[1] == 1 and neon != "":
		cv.srect(3, 3, w - 6, h - 6, neon, 4)
		cv.alpha = .4
		for _k in 4:
			var px = rr.rnd(8, w - 20); var py = rr.rnd(8, h - 12)
			cv.rect(px, py, 12, 4, neon)
		cv.alpha = 1.0
	if q[1] == 2:
		for _k in 3:
			var px = rr.rnd(6, w - 6); var py = rr.rnd(6, h - 6); var r = rr.rnd(2, 5)
			cv.circle(px, py, r, "#ff7a1a")

# ---------------------------------------------------------------- web roofOf's painting part
static func roof_of(b, night, G):
	var cv = Cv.new(); var w = float(b.w); var h = float(b.h); var sd = int(b.seed)
	var rr = SRand.new(sd)
	if b.get("canopy"): canopy(cv, w, h)
	elif str(b.get("cont", "")) != "": cont_cv(cv, w, h, b.cont)
	else: roof_cv(cv, rr, w, h, int(b.rz), G)
	if not b.get("canopy") and str(b.get("cont", "")) == "":
		cv.rect(0, 0, w, h, RNT[int(b.z) % RNT.size()] if night else "rgba(40,50,70,.2)")
		var neon = str(b.get("neon", ""))
		if neon != "" and night:
			var nc = col(neon)
			cv.glow_srect(4, 4, w - 8, h - 8, nc, 6, 16, 2)
			cv.srect(4, 4, w - 8, h - 8, nc, 6)
			cv.srect(4, 4, w - 8, h - 8, "#ffffffd0", 1.6)
			if w > 90 and h > 90 and sd % 3 == 0:
				var m = min(w, h) * .22
				cv.glow_srect(m, m, w - 2 * m, h - 2 * m, nc, 4, 12)
				cv.srect(m, m, w - 2 * m, h - 2 * m, nc, 4)
				cv.srect(m, m, w - 2 * m, h - 2 * m, "#ffffffb0", 1.2)
		if night: roof_night(cv, SRand.new(sd + 5), b, G)
		if int(b.z) >= 6: theme_roof(cv, URand.new(), b)
	return cv

static func pool_roof(k, night):   # buildCity's T.pool entry k (unseeded roofCv 220x220 + RNT tint)
	var cv = Cv.new()
	roof_cv(cv, URand.new(), 220.0, 220.0, k % 3, null)
	if night: cv.rect(0, 0, 220, 220, RNT[k % RNT.size()])
	return cv

# ---------------------------------------------------------------- images: neonSpr and wallPat
static func _erf(x):
	var s = sign(x); x = abs(x)
	var t = 1.0 / (1.0 + 0.3275911 * x)
	var y = 1.0 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-x * x)
	return s * y

static func neon_spr(c):   # 128 px: rect 36..92 at alpha .55 with shadowBlur 34 (sigma 17), inner 44..84 cut out
	var k = col(c); var sg = 17.0 * sqrt(2.0); var m = []
	for i in 128:
		var p = i + 0.5
		m.append(0.5 * (_erf((92 - p) / sg) - _erf((36 - p) / sg)))
	var r8 = int(k.r * 255); var g8 = int(k.g * 255); var b8 = int(k.b * 255)
	var data = PoolByteArray(); data.resize(128 * 128 * 4)
	var o = 0
	for y in 128:
		var iny = y >= 36 and y < 92; var hy = y >= 44 and y < 84
		for x in 128:
			var a = 0.0
			if not (hy and x >= 44 and x < 84):
				var sh = .55 * m[x] * m[y]
				a = .55 + sh * .45 if (iny and x >= 36 and x < 92) else sh
			data[o] = r8; data[o + 1] = g8; data[o + 2] = b8; data[o + 3] = int(a * 255 + 0.5)
			o += 4
	var img = Image.new(); img.create_from_data(128, 128, false, Image.FORMAT_RGBA8, data)
	var t = ImageTexture.new(); t.create_from_image(img, Texture.FLAG_FILTER)
	return t

static func _blend(img, x0, y0, w, h, c, a):
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): continue
			var d = img.get_pixel(x, y); var s = c.a * a
			img.set_pixel(x, y, Color(c.r * s + d.r * (1 - s), c.g * s + d.g * (1 - s), c.b * s + d.b * (1 - s), 1))

static func wall_pat(k, dk):   # 96 px night window pattern (seeded 77+k*13+dk), repeat
	var img = Image.new(); img.create(96, 96, false, Image.FORMAT_RGBA8)
	img.fill(col("#10131f" if dk else "#181c2c"))
	var L = [["#ffd27a", "#ffb84a", "#ffe9b0"], ["#9fd8ff", "#c8ecff", "#7fb8ff"], ["#ff7ac8", "#c084ff", "#ffd27a"]][k]
	var rr = SRand.new(77 + k * 13 + dk)
	img.lock()
	var y = 4
	while y < 96:
		var x = 3
		while x < 96:
			var r = rr.random(); var c
			if r < .42: c = col(rr.pick(L))
			elif r < .5: c = col("#2a3048")
			else: c = col("#0a0c14")
			_blend(img, x, y, 5, 7, c, ((.55 if dk else .8) if r < .42 else 1.0))
			x += 8
		y += 12
	y = 0
	while y < 96:
		_blend(img, 0, y, 96, 2, col("#0006"), 1.0); y += 24
	img.unlock()
	var t = ImageTexture.new(); t.create_from_image(img, Texture.FLAG_REPEAT | Texture.FLAG_FILTER)
	return t
