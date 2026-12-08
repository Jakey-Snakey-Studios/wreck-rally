"""Wreck Rally car generator v2 for Blender (bpy).
Original stylised arcade-racer cars (sleek, glossy, liveried) built from the
game's own spec numbers. Exports one .glb per car with:
  car_body        body + cabin + trim (materials named for runtime recolour)
  decal*          UV-mapped patches the game paints numbers and logos onto
  wheel_*         four (or six) wheels sharing one mesh
  opt_*           optional parts the game shows or hides (armour, cage, wings...)
  A_*             empties marking where generic bolt-ons mount
Coordinates: Blender X forward, Y left, Z up. 1 unit = 10 game px.
"""
import bpy, bmesh, math, json, sys
from mathutils import Vector

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

MATS = {}
def mat(name, col, metal=0.0, rough=0.5, emit=None):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*col, 1)
    b.inputs['Metallic'].default_value = metal
    b.inputs['Roughness'].default_value = rough
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1)
        b.inputs['Emission Strength'].default_value = 2.0
    MATS[name] = m
    return m

def srgb(h):
    h = h.lstrip('#')
    if len(h) == 3: h = ''.join(ch * 2 for ch in h)
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)

def std_mats(col='#e3261b', stripe='#ffffff', accent='#19e6ff'):
    p = srgb(col)
    return dict(
        paint=mat('paint', p, 0.3, 0.32),
        paint2=mat('paint2', tuple(c * .35 for c in p), 0.3, 0.35),
        stripeC=mat('stripeC', srgb(stripe), 0.2, 0.35),
        stripeT=mat('stripeT', p, 0.3, 0.32),
        stripeS=mat('stripeS', p, 0.3, 0.32),
        trim=mat('trim', (0.035, 0.037, 0.042), 0.2, 0.55),
        glass=mat('glass', (0.02, 0.05, 0.09), 0.6, 0.08),
        chrome=mat('chrome', (0.9, 0.91, 0.93), 1.0, 0.12),
        gunmetal=mat('gunmetal', (0.12, 0.13, 0.14), 0.9, 0.35),
        steel=mat('steel', (0.42, 0.44, 0.47), 0.9, 0.38),
        rubber=mat('rubber', (0.018, 0.018, 0.02), 0.0, 0.85),
        rim=mat('rim', (0.62, 0.64, 0.68), 1.0, 0.22),
        caliper=mat('caliper', (0.8, 0.05, 0.03), 0.3, 0.4),
        head=mat('headlight', (1, 0.97, 0.85), 0, 0.1, emit=(1, 0.93, 0.7)),
        tail=mat('taillight', (0.6, 0.02, 0.01), 0, 0.15, emit=(1, 0.05, 0.02)),
        amber=mat('amber', (1, 0.45, 0.02), 0, 0.2, emit=(1, 0.4, 0.0)),
        plate=mat('plate', (0.92, 0.9, 0.8), 0, 0.5),
        well=mat('well', (0.01, 0.01, 0.012), 0, 0.9),
        kitP=mat('kitP', (0.12, 0.13, 0.15), 0.75, 0.45),
        kitA=mat('kitA', (1.0, 0.62, 0.02), 0.1, 0.45),
        kitR=mat('kitR', (0.6, 0.62, 0.64), 0.9, 0.3),
        decalL=mat('decalL', (1, 1, 1), 0, 0.4),
        decalR=mat('decalR', (1, 1, 1), 0, 0.4),
        decalH=mat('decalH', (1, 1, 1), 0, 0.4),
        glowU=mat('glowU', (0.2, 0.6, 1.0), 0, 0.5, emit=(0.2, 0.6, 1.0)),
        cyan=mat('glowcyan', (0.1, 0.9, 1.0), 0, 0.2, emit=(0.1, 0.85, 1.0)),
        purple=mat('glowpurple', (0.6, 0.3, 1.0), 0, 0.2, emit=(0.55, 0.25, 1.0)),
        hazard=mat('hazard', (1.0, 0.62, 0.02), 0.1, 0.45),
        green=mat('bingreen', (0.07, 0.25, 0.1), 0.3, 0.45),
        hay=mat('hay', (0.85, 0.65, 0.22), 0, 0.85),
        cone=mat('wafer', (0.75, 0.45, 0.15), 0, 0.7),
        pink=mat('icecream', (1.0, 0.5, 0.7), 0, 0.5),
        red=mat('cherry', (0.8, 0.02, 0.02), 0.1, 0.25),
        taxi=mat('taxisign', (1, 0.85, 0.2), 0, 0.3, emit=(1, 0.8, 0.15)),
        curtain=mat('curtain', (0.25, 0.08, 0.3), 0, 0.8),
        fire=mat('glowfire', (1, 0.4, 0.05), 0, 0.3, emit=(1, 0.35, 0.02)),
        accent=mat('accent', srgb(accent), 0, 0.3, emit=srgb(accent)),
        led=mat('led', (.7, .95, 1), 0, .2, emit=(.6, .9, 1)),
    )

def new_obj(name, bm, mats):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    for m in mats: me.materials.append(m)
    return ob

def smooth(ob, angle=40):
    for p in ob.data.polygons: p.use_smooth = True
    try:
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.shade_auto_smooth(angle=math.radians(angle))
    except Exception:
        pass

def apply_mods(ob):
    bpy.context.view_layer.objects.active = ob
    for o in bpy.context.selected_objects: o.select_set(False)
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)

def rbox(name, sx, sy, sz, loc, m, bev=0.04, segs=3, rot=(0, 0, 0)):
    sx, sy, sz = max(abs(sx), .01), max(abs(sy), .01), max(abs(sz), .01)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    ob = new_obj(name, bm, [m])
    ob.location = loc; ob.rotation_euler = rot
    if bev > 0:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = min(bev, min(sx, sy, sz) * .45); b.segments = segs; b.limit_method = 'NONE'
        apply_mods(ob)
    smooth(ob, 35)
    return ob

def cyl(name, r, depth, loc, m, axis='Y', verts=24, bev=0.0, segs=2, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    ob = new_obj(name, bm, [m])
    if axis == 'Y': ob.rotation_euler = (-math.pi / 2, 0, 0)
    elif axis == 'X': ob.rotation_euler = (0, math.pi / 2, 0)
    ob.location = loc
    if bev > 0:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = bev; b.segments = segs; b.limit_method = 'ANGLE'
        apply_mods(ob)
    smooth(ob, 40)
    return ob

def tube(a, b, r, m, verts=10):
    a, b = Vector(a), Vector(b); d = b - a
    c = cyl('tube', r, d.length, ((a + b) / 2)[:], m, axis='Z', verts=verts)
    c.rotation_mode = 'QUATERNION'; c.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
    return c

def sphere(name, r, loc, m, scale=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=r)
    ob = new_obj(name, bm, [m]); ob.location = loc; ob.scale = scale; smooth(ob, 80); return ob

def join(objs, name):
    objs = [o for o in objs if o]
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; ob.name = name
    return ob

# ---------------------------------------------------------------- style
PALETTE = ['#19e6ff', '#ff2bd6', '#ffb020', '#7dff3a', '#b14bff', '#ff4a3a']
TINTS = ['#0a1626', '#3a1c02', '#03222c', '#2a0526', '#0a1626', '#0c1a16']

def style(sp):
    """Stable per-car variation so siblings in a tier don't look alike."""
    h = sum(ord(ch) * (i + 3) for i, ch in enumerate(sp['name']))
    T = sp.get('tier', .3)
    return dict(acc=PALETTE[h % 6], glass=TINTS[(h // 6) % 6] if T >= .3 else '#0a1626',
                cab=(h // 7) % 3, front=(h // 3) % 3, rear=(h // 5) % 3, h=h)

def side_y(P, t, z):
    """Half-width of the body side at station t (-1..1) and height z."""
    ylo = P['yb'] - .02; yhi = P['top'](t); yc = (ylo + yhi) / 2; hh = (yhi - ylo) / 2
    k = min(.985, abs(z - yc) / hh); sq = P['sq']
    c = (1 - k ** sq) ** (1 / sq)
    tum = P['tumble'] * max(0, (z - yc) / hh) ** 1.6
    return P['width'](t) * c * (1 - tum)

def ribbon(name, f, n, m, thick=.025):
    bm = bmesh.new(); prev = None
    for i in range(n + 1):
        a, b = f(i / n); va = bm.verts.new(a); vb = bm.verts.new(b)
        if prev: bm.faces.new((prev[0], va, vb, prev[1]))
        prev = (va, vb)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    so = ob.modifiers.new('sol', 'SOLIDIFY'); so.thickness = thick; so.offset = 0; apply_mods(ob)
    smooth(ob, 40); return ob

def side_strip(P, s, t0, t1, z, h, m, out=.02, n=14, rise=0):
    """A strip that hugs the body side between two stations."""
    L = P['L']
    def f(u):
        t = t0 + (t1 - t0) * u; zz = z + rise * u
        return ((t * L, s * (side_y(P, t, zz - h / 2) + out), zz - h / 2),
                (t * L, s * (side_y(P, t, zz + h / 2) + out), zz + h / 2))
    return ribbon('strip', f, n, m)

def top_strip(P, t0, t1, y, w, m, lift=.015, n=14):
    """A strip that hugs the top of the body near the centre line."""
    L = P['L']
    def f(u):
        t = t0 + (t1 - t0) * u; z = P['top'](t) + lift
        return ((t * L, y - w / 2, z), (t * L, y + w / 2, z))
    return ribbon('tstrip', f, n, m)

def tri_plate(name, pts, m, thick=.05, bev=.015):
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in pts]; bm.faces.new(vs)
    ob = new_obj(name, bm, [m]); so = ob.modifiers.new('sol', 'SOLIDIFY'); so.thickness = thick; so.offset = 0; apply_mods(ob)
    if bev:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = bev; b.segments = 2; apply_mods(ob)
    smooth(ob, 25); return ob

# ---------------------------------------------------------------- body
BOXY = {'van', 'armored', 'pickup'}
g = lambda u: math.exp(-u * u)

# Body types for the nine early cars that have no type of their own.
KIND = {'Rustbucket': 'hatch', 'Stinger': 'coupe', 'Bulldog': 'pickup', 'Fang': 'coupe', 'Hellfire': 'super', 'Gnat': 'hatch',
        'Brick': 'pickup', 'Rattler': 'muscle', 'Juggernaut': 'pickup'}
# Real-world sizes in metres (1 unit = 1 m): roof height, beltline, ground clearance, wheel radius, cabin width ratio.
DIMS = dict(sedan=(1.42, .93, .2, .32, .88), hatch=(1.47, .94, .2, .3, .88), coupe=(1.3, .88, .17, .33, .86),
            muscle=(1.34, .92, .19, .345, .86), super=(1.15, .78, .13, .345, .8), hyper=(1.1, .74, .12, .35, .74),
            van=(1.92, 1.06, .24, .35, .93), pickup=(1.86, 1.14, .3, .4, .9), armored=(2.45, 1.32, .38, .46, .92),
            bus=(2.75, 1.7, .34, .46, .96))

def kind_of(sp):
    if sp.get('xt') == 'bus': return 'bus'
    return sp.get('ty') or KIND.get(sp['name'], 'sedan')

def wheel_radius(sp):
    return DIMS[kind_of(sp)][3] * (1 + .05 * sp.get('tier', .3))

def body_profile(sp):
    ty = kind_of(sp); roof, belt, clear, wr0, cabw = DIMS[ty]
    T = sp.get('tier', .3)
    L = sp['l'] / 20 * (.98 + .07 * T)
    W = sp['w'] / 20 * (.9 if ty in ('super', 'hyper') else .86) * (.98 + .04 * T)
    nz = sp.get('nose', .2); tz = sp.get('tail', .1)
    boxy = ty in ('van', 'pickup', 'armored', 'bus'); low = ty in ('super', 'hyper')
    sleek = not boxy
    aggr = T >= .74
    wedge = sleek and (low or T >= .5)
    facet = boxy or aggr
    yb = clear; H = belt - clear
    c0t, c1t = sp['cab']
    if ty in ('van', 'bus'): c0t = -.92
    if ty == 'bus': c1t = .9
    bulge = .35 + .7 * T
    six = boxy and sp['l'] >= 58
    wt = [.62, -.6] if not six else [.66, -.34, -.64]
    if sp.get('xt') == 'limo': wt = [.7, -.68]
    sq = 4.2 if boxy else 2.4 if aggr else 3.2
    tumble = .08 if boxy else .2
    def width(t):
        w = 1.0
        if t > 0.6: u = (t - .6) / .4; w *= 1 - nz * .42 * u ** 2
        if t < -0.65: u = (-.65 - t) / .35; w *= 1 - tz * .4 * u ** 2
        if sleek:
            w *= 1 + bulge * (.04 * g((t - wt[0]) / .17) + .055 * g((t - wt[-1]) / .17) - .02 * g(t / .25))
        return W * w
    def top(t):
        h = H
        if t > c1t:   # hood falls away from the base of the windscreen
            u = (t - c1t) / max(.05, 1 - c1t)
            if low: h -= (.2 + nz * .26) * u ** 1.25
            elif ty in ('van', 'bus'): h -= (.3 if ty == 'van' else .0) * u ** 1.6
            elif boxy: h -= .1 * u ** 1.6
            else: h -= (.07 + nz * .34) * u ** 1.5
        if t < c0t and sleek:   # boot lid
            u = (c0t - t) / max(.05, 1 + c0t)
            h += (.05 + .04 * T) * u if wedge else -(.02 if ty == 'hatch' else .07) * u ** 1.5
        if sleek:
            h += bulge * (.03 * g((t - wt[0]) / .2) + .04 * g((t - wt[-1]) / .2))
        return yb + h
    return dict(L=L, W=W, yb=yb, H=H, width=width, top=top, boxy=boxy, low=low, sleek=sleek, ty=ty, wt=wt, T=T,
                aggr=aggr, wedge=wedge, facet=facet, sq=sq, tumble=tumble, st=style(sp), roof=roof * (1 + .02 * T),
                cabw=cabw, c0t=c0t, c1t=c1t)

def top_at(P, t, y):
    """Height of the body's upper surface at station t, a distance y off the centre line."""
    ylo = P['yb'] - .02; yhi = P['top'](t); yc = (ylo + yhi) / 2; hh = (yhi - ylo) / 2
    r = min(.985, abs(y) / (P['width'](t) * (1 - P['tumble'] * .8)))
    return yc + hh * (1 - r ** P['sq']) ** (1 / P['sq'])

def section(z_w, ylo, yhi, n=24, sq=3.2, tumble=.14):
    pts = []
    yc = (ylo + yhi) / 2; hh = (yhi - ylo) / 2
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        z = z_w * math.copysign(abs(c) ** (2 / sq), c)
        y = yc + hh * math.copysign(abs(s) ** (2 / sq), s)
        k = max(0, (y - yc) / hh)
        z *= 1 - tumble * k ** 1.6
        pts.append((y, z))
    return pts

def wheel_radius(sp):
    return (0.33 + sp['w'] / 20 * 0.055) * (.9 + .16 * sp.get('tier', .3))

def build_body(sp, M):
    P = body_profile(sp); L = P['L']
    stealth = P['aggr'] and P['sleek']
    facet = P['facet']
    NS = 34; NR = 12 if stealth else 16 if facet else 28
    bm = bmesh.new(); rings = []
    for i in range(NS):
        t = -1 + 2 * i / (NS - 1)
        x = t * L
        ylo = P['yb'] - 0.02
        w = P['width'](t); yhi = P['top'](t)
        if abs(t) > .9:
            u = (abs(t) - .9) / .1; k = 1 - .45 * u ** 2
            if P['wedge'] and t < 0:  # chopped tail keeps its width and height
                w *= .93 + .07 * k; yhi = ylo + (yhi - ylo) * (.94 + .06 * k)
            else:
                w *= .75 + .25 * k; yhi = ylo + (yhi - ylo) * (.82 + .18 * k)
        ring = [bm.verts.new((x, z, y)) for (y, z) in section(w, ylo, yhi, NR, P['sq'], P['tumble'])]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(NR):
            bm.faces.new((a[i], a[(i + 1) % NR], b[(i + 1) % NR], b[i]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj('body', bm, [M['paint'], M['paint2'], M['stripeC'], M['stripeT'], M['stripeS'], M['trim'], M['well']])
    if stealth or facet:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = .015 if stealth else .03; b.segments = 1 if stealth else 2; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(18)
    else:
        sub = ob.modifiers.new('sub', 'SUBSURF'); sub.levels = 1
    apply_mods(ob)
    wr = wheel_radius(sp)
    wx = [t * L for t in P['wt']]
    cutters = []
    for x in wx:
        for sgn in (-1, 1):
            cutters.append(cyl('cut', wr + 0.075, P['W'], (x, sgn * P['W'] * .98, wr + .02), M['well'], verts=48))
    cut = join(cutters, 'cutters')
    bo = ob.modifiers.new('bool', 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cut; bo.solver = 'EXACT'
    apply_mods(ob)
    bpy.data.objects.remove(cut)
    W = P['W']; yb = P['yb']; H = P['H']
    for p in ob.data.polygons:
        c = p.center; n = p.normal
        xw = min(wx, key=lambda x: abs(c.x - x)); rv = Vector((xw - c.x, 0, (wr + .02) - c.z))
        inward = rv.length > 0 and n.dot(rv.normalized()) > .55 and rv.length < wr + .13 and abs(c.y) < W * .995
        if inward: p.material_index = 6
        elif c.z < yb + .05: p.material_index = 5
        elif c.z < yb + H * .3 and abs(n.z) < .7: p.material_index = 1
        elif n.z > .5 and abs(c.y) < W * .15: p.material_index = 2
        elif n.z > .45 and W * .2 < abs(c.y) < W * .3: p.material_index = 3
        elif abs(n.y) > .55 and yb + H * .38 < c.z < yb + H * .5: p.material_index = 4
    smooth(ob, 22 if stealth else 28 if facet else 50)
    extra = []
    if P['boxy']:
        for x in wx:
            for sgn in (-1, 1):
                extra.append(arch_flare(x, wr + .02, wr + .1 + .03 * P['T'], sgn * (P['width'](x / L) * .97), sgn, M['trim']))
    return ob, P, extra, wx, wr

def arch_flare(x, zc, R, y, sgn, m, rr=.05):
    bm = bmesh.new(); n = 22; k = 8
    rings = []
    for i in range(n + 1):
        a = math.radians(-12 + 204 * i / n)
        ring = []
        for j in range(k):
            b = 2 * math.pi * j / k
            rad = R + rr * math.cos(b)
            ring.append(bm.verts.new((x + rad * math.cos(a), y + sgn * (rr * 1.6 * math.sin(b) + .02), zc + rad * math.sin(a))))
        rings.append(ring)
    for A, B in zip(rings, rings[1:]):
        for j in range(k):
            bm.faces.new((A[j], A[(j + 1) % k], B[(j + 1) % k], B[j]))
    bm.faces.new(rings[0]); bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj('flare', bm, [m]); smooth(ob, 60); return ob

def decal_patch(name, target, m, origin, size, axis, res=(24, 10)):
    """A UV-mapped grid shrink-wrapped onto the body so the game can paint
    numbers, flames and sponsor logos onto it."""
    bm = bmesh.new(); bm.loops.layers.uv.new('UVMap')
    bmesh.ops.create_grid(bm, x_segments=res[0], y_segments=res[1], size=.5, calc_uvs=True)
    flip = axis == 'Y' and origin[1] < 0
    ext = max(max(abs(v.co.x), abs(v.co.y)) for v in bm.verts) * 2
    for v in bm.verts:
        u, w = v.co.x / ext * size[0], v.co.y / ext * size[1]
        if axis == 'Y': v.co = Vector((-u if flip else u, 0, w))
        else: v.co = Vector((-w, u, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    ob.location = origin
    sw = ob.modifiers.new('sw', 'SHRINKWRAP'); sw.target = target; sw.wrap_method = 'PROJECT'
    sw.use_project_x = False; sw.use_project_y = axis == 'Y'; sw.use_project_z = axis == 'Z'
    sw.use_negative_direction = True; sw.use_positive_direction = True; sw.offset = .012
    apply_mods(ob)
    # face normals must point away from the body
    me = ob.data
    out = Vector((0, 1 if origin[1] > 0 else -1, 0)) if axis == 'Y' else Vector((0, 0, 1))
    bm = bmesh.new(); bm.from_mesh(me)
    lim = abs(origin[1]) * .62 if axis == 'Y' else 2.2
    bad = [v for v in bm.verts if (abs(v.co.y + origin[1]) if axis == 'Y' else v.co.z + origin[2]) > lim]
    bmesh.ops.delete(bm, geom=bad, context='VERTS')
    if sum(f.normal.dot(out) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    smooth(ob, 80)
    return ob

# ---------------------------------------------------------------- cabin
def build_cabin(sp, P, M):
    L = P['L']; W = P['W']; boxy = P['boxy']; low = P['low']; ty = P['ty']; T = P['T']; st = P['st']
    c0, c1 = P['c0t'] * L, P['c1t'] * L
    if sp.get('xt') == 'hearse': c0 = -L * .84
    if ty == 'hatch': c0 = min(c0, -L * .7)
    cl = c1 - c0
    yr = P['roof']
    cw = W * P['cabw']; rw = cw * (.93 if boxy else .76 if low else .8)
    yb = min(top_at(P, t, cw) for t in (c0 / L, (c0 + c1) / 2 / L, c1 / L)) - .04
    hgt = yr - yb
    back = (.42, .26, .5)[st['cab']] * hgt * (1.5 if low else 1.15)     # fastback, notchback, long fastback
    front = (.95 if low else .8) * hgt
    if ty == 'hatch': back = .22 * hgt
    if ty == 'muscle': back = .9 * hgt
    if sp.get('xt') in ('hearse', 'limo'): back = .3 * hgt
    if boxy: back = .04; front = (.5 if ty == 'van' else .12 if ty == 'bus' else .22) * hgt
    f0 = c0 + min(back, cl * .42); f1 = c1 - min(front, cl * .5)
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in [
        (c0, -cw, yb), (c1, -cw, yb), (c1, cw, yb), (c0, cw, yb),
        (f0, -rw, yr), (f1, -rw, yr), (f1, rw, yr), (f0, rw, yr)]]
    for f in [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]:
        bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj('cabin', bm, [M['paint'], M['glass'], M['trim']])
    b = ob.modifiers.new('bev', 'BEVEL')
    b.width = .05 if P['facet'] else .09; b.segments = 2 if P['facet'] else 4; b.limit_method = 'NONE'
    apply_mods(ob)
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    big = [f for f in bm.faces if f.calc_area() > .035 and abs(f.normal.z) < .85]
    bmesh.ops.inset_individual(bm, faces=big, thickness=.05, depth=-.012)
    for f in big: f.material_index = 1
    if T > .7 and not boxy:
        for f in bm.faces:
            if f.normal.z > .9 and f.material_index == 0: f.material_index = 2
    bm.to_mesh(ob.data); bm.free()
    smooth(ob, 30)
    parts = [ob]
    belt = top_at(P, (c0 + c1) / 2 / L, cw)
    # pillars split the side glass into real windows
    npil = max(1, round(cl / (1.25 if not boxy else 1.0))) if ty != 'pickup' else 1
    pm = M['paint'] if T < .3 or boxy else M['trim']
    for s in (-1, 1):
        for k in range(1, npil + (1 if cl > 1.9 else 0)):
            u = k / (npil + (1 if cl > 1.9 else 0)); u = .12 + u * .76
            xb = c0 + cl * u; xt = f0 + (f1 - f0) * u; hw = .045
            parts.append(tri_plate('pillar', [(xb - hw, s * (cw + .012), yb + .02), (xb + hw, s * (cw + .012), yb + .02),
                                              (xt + hw, s * (rw + .012), yr - .06), (xt - hw, s * (rw + .012), yr - .06)], pm, .03, 0))
        # mirrors on ordinary cars, little camera pods on the fancy ones
        mz = belt + .1
        if T >= .6 and not boxy:
            parts.append(rbox('campod', .16, .05, .05, (c1 - .12, s * (cw + .1), mz), M['trim'], .015, 2))
            parts.append(rbox('camarm', .05, .12, .02, (c1 - .12, s * (cw + .04), mz - .01), M['trim'], .005, 1))
            parts.append(rbox('camled', .02, .04, .03, (c1 - .2, s * (cw + .1), mz), M['accent'], .005, 1))
        else:
            big_m = 1.5 if boxy else 1
            parts.append(rbox('mirror', .09, .16 * big_m, .11 * big_m, (c1 - .1, s * (cw + .1 * big_m), mz + .02), M['paint'] if not boxy else M['trim'], .03, 3))
            parts.append(rbox('mirrorarm', .05, .12, .03, (c1 - .1, s * (cw + .03), mz), M['trim'], .01, 1))
    # louvres over the rear glass
    if P['wedge'] and st['cab'] != 1 and ty != 'hatch' and sp.get('xt') not in ('hearse', 'limo'):
        n = 5; dx = f0 - c0; dz = yr - yb; ln = math.hypot(dx, dz); ang = math.atan2(dz, dx)
        nx, nz_ = -dz / ln, dx / ln
        for i in range(n):
            u = (i + .9) / (n + .6)
            if yb + dz * u < belt + .04: continue
            parts.append(rbox('louvre', ln / n * .6, 2 * (cw + (rw - cw) * u) * .84, .022,
                              (c0 + dx * u + nx * .03, 0, yb + dz * u + nz_ * .03), M['trim'], .008, 1, rot=(0, -ang * .5, 0)))
    # roof tech: an aerial on everything past the junkers, light strips on the fast ones
    if T >= .1 and sp.get('xt') not in ('cone', 'rack', 'bin'):
        ax = f0 + .1; ay = rw * .7
        parts.append(tube((ax, ay, yr - .02), (ax - .16, ay, yr + .36), .011, M['trim'], 6))
        parts.append(sphere('aerialtip', .028, (ax - .16, ay, yr + .37), M['accent']))
    if T < .3 and not boxy and sp.get('xt') not in ('taxi', 'cage'):
        # backyard tech: a bolted-on black box with a cable run down the pillar
        parts.append(rbox('blackbox', .26, .2, .08, (f0 + .3, -rw * .45, yr + .04), M['gunmetal'], .02, 2))
        parts.append(rbox('boxled', .03, .05, .03, (f0 + .44, -rw * .45, yr + .045), M['accent'], .005, 1))
        parts.append(tube((f0 + .17, -rw * .45, yr + .03), (c0 + .1, -cw * .78, belt + .02), .015, M['rubber'], 6))
    if T >= .5 and not boxy:
        for s in (-1, 1):
            parts.append(rbox('roofline', (f1 - f0) * .9, .022, .02, ((f0 + f1) / 2, s * rw * .86, yr + .006), M['accent'], .006, 1))
    if ty == 'bus':
        parts.append(rbox('aircon', 1.4, rw * 1.1, .16, (0, 0, yr + .08), M['trim'], .04, 2))
        parts.append(rbox('destglow', .04, rw * 1.3, .14, (c1 + .0, 0, yr - .22), M['amber'], .01, 1))
    if T < .5:
        parts.append(tube((c1 - .02, -cw * .1, belt + .03), (c1 - .08, cw * .5, belt + .06), .011, M['trim'], 6))  # wiper
    C = dict(roof=(f0 + f1) / 2, roofz=yr, c0=c0, c1=c1, f0=f0, f1=f1, cw=cw, rw=rw, yb=belt - .02)
    return parts, C

# ---------------------------------------------------------------- wheels
def ring(name, ro, ri, depth, y, m, seg=40):
    bm = bmesh.new(); prof = [(ri, -depth / 2), (ro, -depth / 2), (ro, depth / 2), (ri, depth / 2)]
    rings = [[bm.verts.new((r_ * math.cos(2 * math.pi * k / seg), y + yy, r_ * math.sin(2 * math.pi * k / seg))) for r_, yy in prof] for k in range(seg)]
    for k in range(seg):
        a, b = rings[k], rings[(k + 1) % seg]
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, [m])
    b = ob.modifiers.new('bev', 'BEVEL'); b.width = .01; b.segments = 2; apply_mods(ob)
    smooth(ob, 40); return ob

def build_wheel(r, wdt, M, name='wheel', T=.3, aero=False):
    parts = []
    bm = bmesh.new(); n = 10; prof = []
    for i in range(n + 1):
        a = -math.pi / 2 + math.pi * i / n
        rin = .66 + .16 * T
        prof.append((r * rin + r * (1 - rin) * (0.55 + .45 * math.cos(a)) ** .5, wdt / 2 * math.sin(a) * 1.02))
    seg = 44; rings = []
    for k in range(seg):
        th = 2 * math.pi * k / seg
        rings.append([bm.verts.new((rad * math.cos(th), y, rad * math.sin(th))) for rad, y in prof])
    for k in range(seg):
        a, b = rings[k], rings[(k + 1) % seg]
        for i in range(n):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tire = new_obj('tire', bm, [M['rubber']]); smooth(tire, 60); parts.append(tire)
    for k in range(26):
        th = 2 * math.pi * k / 26
        for s in (-1, 1):
            blk = rbox('tread', .08, wdt * .34, .028, (0, 0, 0), M['rubber'], .015, 1)
            blk.location = ((r - .004) * math.cos(th), s * wdt * .2 + (.035 if k % 2 else -.035) * s, (r - .004) * math.sin(th))
            blk.rotation_euler = (0, -th + math.pi / 2, 0)
            parts.append(blk)
    rr = r * (.66 + .16 * T)  # rim radius grows as the sidewall gets thinner
    parts.append(cyl('disc', rr * .78, .03, (0, wdt * .05, 0), M['steel'], verts=28))
    if T > .15:
        parts.append(rbox('caliper', .1 + .1 * T, .07, .1, (rr * .55, wdt * .12, rr * .15), M['caliper'] if T > .5 else M['gunmetal'], .025, 2))
    parts.append(cyl('dish', rr * .97, .03, (0, -wdt * .05, 0), M['well'], verts=36))
    if T < .1:
        # cheap steel wheel: painted disc with holes and a little hubcap
        steel = mat('steelwheel', (0.08, 0.085, 0.09), 0.5, 0.5)
        parts.append(cyl('steeldisc', rr * .95, .05, (0, wdt * .3, 0), steel, verts=32, bev=.015))
        for k in range(6):
            th = 2 * math.pi * k / 6
            parts.append(cyl('hole', rr * .13, .06, (math.cos(th) * rr * .55, wdt * .31, math.sin(th) * rr * .55), M['well'], verts=12))
        parts.append(cyl('hubcap', rr * .3, .05, (0, wdt * .34, 0), M['chrome'], verts=20, bev=.02))
        return join(parts, name)
    parts.append(ring('lip', rr * 1.0, rr * .86, wdt * .1, wdt * .38, M['chrome']))
    if T >= .45:
        parts.append(ring('glowring', rr * .86, rr * .8, wdt * .04, wdt * .4, M['accent']))
    if aero:
        # turbine cover: a dished disc with swept slots
        parts.append(cyl('aero', rr * .8, .05, (0, wdt * .34, 0), M['rim'], verts=36, bev=.015))
        for k in range(7):
            th = 2 * math.pi * k / 7
            sl = rbox('slot', rr * .42, .06, .035, (0, 0, 0), M['well'], .012, 1)
            sl.location = (math.cos(th) * rr * .48, wdt * .345, math.sin(th) * rr * .48); sl.rotation_euler = (0, -th - .5, 0)
            parts.append(sl)
        parts.append(cyl('aerohub', rr * .2, .07, (0, wdt * .37, 0), M['gunmetal'], verts=6, bev=.012))
        parts.append(cyl('aerodot', rr * .08, .08, (0, wdt * .38, 0), M['accent'], verts=12))
        return join(parts, name)
    ns = 5 if T < .45 else 10 if T < .8 else 14
    sw = .09 if ns == 5 else .045 if ns == 10 else .032
    for k in range(ns):
        th = 2 * math.pi * k / ns
        sp_ = rbox('spoke', rr * .76, sw, .05, (0, 0, 0), M['rim'], .012, 1)
        sp_.location = (math.cos(th) * rr * .52, wdt * .33, math.sin(th) * rr * .52)
        sp_.rotation_euler = (0, -th, 0)
        parts.append(sp_)
        if ns == 5:
            sp2 = rbox('spokeb', rr * .74, sw * .5, .05, (0, 0, 0), M['rim'], .01, 1)
            sp2.location = (math.cos(th + .22) * rr * .52, wdt * .31, math.sin(th + .22) * rr * .52); sp2.rotation_euler = (0, -th - .22, 0)
            parts.append(sp2)
    parts.append(cyl('hub', rr * .22, .08, (0, wdt * .34, 0), M['rim'], verts=24, bev=.025))
    if T >= .8:
        # centre-lock nut
        parts.append(cyl('lock', rr * .14, .07, (0, wdt * .4, 0), M['caliper'], verts=6, bev=.01))
    else:
        parts.append(cyl('cap', rr * .11, .04, (0, wdt * .39, 0), M['chrome'], verts=16, bev=.012))
    return join(parts, name)

# ---------------------------------------------------------------- trim and details
def wing_parts(P, M, m, scale=1.0, big=False):
    L = P['L']; W = P['W']; tb = P['top'](-.9)
    sx = -L * .86; sh = tb + (.4 if big else .26) * scale
    out = [rbox('wing', .36 * scale, W * (2.05 if big else 1.85), .05, (sx, 0, sh), m, .02, 2, rot=(0, -.12, 0))]
    if big: out.append(rbox('wing2', .26, W * 2.05, .04, (sx + .06, 0, sh - .12), m, .02, 2, rot=(0, -.2, 0)))
    for s in (-1, 1):
        out.append(rbox('strut', .1, .05, sh - tb + .02, (sx + .04, s * W * .5, (sh + tb) / 2), M['trim'], .015, 1))
        out.append(rbox('end', .44, .04, .2 if big else .16, (sx, s * W * (1.02 if big else .93), sh + .02), M['trim'], .015, 1))
    return out

def build_details(sp, P, M, C):
    L = P['L']; W = P['W']; yb = P['yb']; H = P['H']; T = P['T']; st = P['st']
    sleek = P['sleek']; boxy = P['boxy']; wedge = P['wedge']; aggr = P['aggr']
    out = []
    fx = L * .985; bx = -L * .985
    wf = P['width'](.95) * .9; wb = P['width'](-.95) * (.97 if wedge else .9)
    tf = P['top'](.97); tb = P['top'](-.97)
    wr = wheel_radius(sp)
    ta = P['wt'][-1] + (wr + .16) / L; tz_ = P['wt'][0] - (wr + .16) / L   # between the wheel arches

    # ---- bumpers
    bmM = M['paint2'] if T > .6 and sleek else M['trim']
    bh = .2 - .08 * T; bd = .24 - .1 * T
    if T < .1:
        out.append(rbox('fbump', bd, wf * 2, bh, (fx + .04, 0, yb + .07), M['steel'], .05, 2, rot=(.06, 0, .05)))
        out.append(rbox('rbump', bd, wb * 2, bh, (bx - .04, 0, yb + .02), M['steel'], .05, 2, rot=(-.12, .05, 0)))
    else:
        out.append(rbox('fbump', bd, wf * 2, bh, (fx + .02, 0, yb + .07), bmM, .07 if not P['facet'] else .03, 3))
        out.append(rbox('rbump', bd, wb * 2, bh, (bx - .02, 0, yb + .07), bmM, .07 if not P['facet'] else .03, 3))
    if boxy and T >= .3:
        for s in (-1, 1):  # tow hooks
            out.append(rbox('towhook', .1, .06, .1, (fx + .14, s * wf * .5, yb + .04), M['accent'] if T >= .7 else M['caliper'], .02, 2))
    if sleek and T > .25:
        out.append(rbox('splitter', .14 + .2 * T, wf * (1.9 + .3 * T), .035, (fx + .06 + .1 * T, 0, yb - .04), M['trim'], .015, 2))
    if sleek and T > .45:
        n = 3 + int(T * 4)
        for k in range(n):
            out.append(rbox('diff', .2 + .15 * T, .025, .08 + .06 * T, (bx - .08, (k - (n - 1) / 2) * wb * 1.3 / n, yb - .01), M['trim'], .01, 1))
    if sleek and T > .65:
        for s in (-1, 1):
            out.append(rbox('canard', .22, .12, .02, (fx - .12, s * wf * .98, yb + .2), M['trim'], .008, 1, rot=(s * .5, -.2, 0)))

    # ---- nose: grille and lights
    fh = tf - yb
    if T < .3:
        gh = max(.07, fh * .32)
        out.append(rbox('grille', .06, wf * .8, gh, (fx + .03, 0, yb + .26), M['well'], .025, 2))
        for k in range(3):
            out.append(rbox('gbar', .04, wf * .76, .016, (fx + .055, 0, yb + .22 + k * gh * .3), M['chrome'] if T >= .03 else M['steel'], .005, 1))
        hlh = .08 if sleek else .12
        for s in (-1, 1):
            hz = s * wf * .66
            out.append(rbox('hlhous', .1, wf * .42, hlh + .04, (fx - .05, hz, yb + .37), M['chrome'], .03, 2, rot=(0, -.25, 0)))
            dead = T < .03 and s < 0  # the junker has one dead headlight
            out.append(rbox('hl', .08, wf * .36, hlh, (fx - .02, hz, yb + .37), M['well'] if dead else M['head'], .03, 2, rot=(0, -.25, 0)))
            out.append(rbox('ind', .06, .1, .05, (fx - .02, s * wf * .95, yb + .24), M['amber'], .015, 1))
    else:
        lz = yb + fh * (.62 if not aggr else .55)
        if not aggr:
            out.append(rbox('intake', .06, wf * 1.3, fh * .26, (fx + .035, 0, yb + fh * .26), M['well'], .02, 2))
            for k in range(-3, 4):
                out.append(rbox('ifin', .05, .02, fh * .22, (fx + .05, k * wf * .18, yb + fh * .26), M['trim'], .004, 1))
        if boxy:
            out.append(rbox('lbar', .05, wf * 1.9, .05, (fx + .03, 0, yb + fh * .72), M['head'], .012, 2))
            for s in (-1, 1):
                out.append(rbox('lblock', .08, wf * .3, .14, (fx + .02, s * wf * .72, yb + fh * .5), M['head'], .02, 2))
                out.append(rbox('ind', .06, .1, .05, (fx - .02, s * wf * .97, yb + fh * .3), M['amber'], .015, 1))
            for k in range(5):
                out.append(rbox('gbar', .04, wf * 1.0, .02, (fx + .05, 0, yb + fh * (.28 + k * .08)), M['gunmetal'], .005, 1))
        elif st['front'] == 0:   # one blade of light across the nose
            out.append(rbox('lbar', .05, wf * 1.86, .035, (fx + .03, 0, lz), M['head'], .01, 2))
            for s in (-1, 1):
                out.append(rbox('lbend', .12, .04, .035, (fx - .03, s * wf * .95, lz), M['head'], .01, 2))
        elif st['front'] == 1:   # angry slits with an accent bridge
            for s in (-1, 1):
                out.append(rbox('slit', .05, wf * .62, .04, (fx + .03, s * wf * .58, lz + .01), M['head'], .01, 2, rot=(s * .16, 0, 0)))
                out.append(rbox('slit2', .05, wf * .3, .025, (fx + .03, s * wf * .7, lz - .07), M['led'], .008, 1, rot=(s * .16, 0, 0)))
            out.append(rbox('bridge', .04, wf * .46, .02, (fx + .035, 0, lz - .03), M['accent'], .006, 1))
        else:                    # stacked square projectors
            for s in (-1, 1):
                for k in range(3):
                    out.append(rbox('proj', .06, .11, .08, (fx + .025, s * wf * (.9 - k * .2), lz), M['head'], .018, 2))
                out.append(rbox('projsur', .04, wf * .66, .13, (fx + .01, s * wf * .7, lz), M['well'], .02, 2))
        if aggr and sleek:
            for s in (-1, 1):
                out.append(rbox('gill', .04, wf * .5, .03, (fx + .03, s * wf * .5, yb + fh * .28), M['accent'], .008, 1, rot=(-s * .12, 0, 0)))

    # ---- tail: lights, plate, exhaust
    th_ = tb - yb
    if T < .2:
        for s in (-1, 1):
            out.append(rbox('tl', .08, wb * .4, .09, (bx + .01, s * wb * .62, yb + .36), M['tail'], .03, 2))
    elif st['rear'] == 0 or boxy:
        out.append(rbox('tbar', .05, wb * 1.9, .045, (bx - .03, 0, yb + th_ * .74), M['tail'], .012, 2))
        if boxy:
            for s in (-1, 1):
                out.append(rbox('tblock', .06, .12, th_ * .3, (bx - .03, s * wb * .88, yb + th_ * .5), M['tail'], .02, 2))
    elif st['rear'] == 1:
        for s in (-1, 1):
            out.append(rbox('tbar', .05, wb * .74, .05, (bx - .03, s * wb * .56, yb + th_ * .74), M['tail'], .012, 2))
            out.append(rbox('tbar2', .05, wb * .5, .025, (bx - .03, s * wb * .66, yb + th_ * .6), M['tail'], .008, 1))
        out.append(rbox('tmid', .04, wb * .3, .02, (bx - .03, 0, yb + th_ * .74), M['accent'], .006, 1))
    else:
        for k in range(-4, 5):
            if k: out.append(rbox('tseg', .05, wb * .14, .07 if abs(k) > 1 else .04, (bx - .03, k * wb * .21, yb + th_ * .72), M['tail'], .012, 2))
    if wedge:
        out.append(rbox('tpanel', .04, wb * 1.7, th_ * .3, (bx - .012, 0, yb + th_ * .42), M['well'], .015, 2))
    ex = [(-.45,)] if T < .3 else [(-.45,), (.45,)] if T < .6 else [(-.55,), (-.38,), (.38,), (.55,)]
    er = .06 if T < .3 else .07 if T < .6 else .06
    if T >= .85: ex = [(-.12,), (.12,)]; er = .1
    for (u,) in ex:
        out.append(cyl('exh', er, .26, (bx - .17, u * wb, yb + .1), M['chrome'] if T >= .1 else M['steel'], axis='X', verts=6 if T >= .85 else 18, bev=.012))
        out.append(cyl('exhi', er * .72, .27, (bx - .17, u * wb, yb + .1), M['fire'] if T >= .85 else M['well'], axis='X', verts=16))
    out.append(rbox('plate', .02, .42, .13, (bx - .11, 0, yb + .2), M['plate'], .01, 1))

    # ---- sides: seams, handles, sills, vents, neon
    zs = yb + H * .5
    if not sp.get('bed') and P['ty'] != 'van':
        d0 = C['c0'] / L + .02; d1 = C['c1'] / L - .04
        for s in (-1, 1):
            for t in (max(ta, d0), min(tz_, d1)):
                out.append(side_strip(P, s, t, t + .012, yb + H * .46, H * .7, M['well'], .004, 1))
            hx = min(tz_, d1) - .09
            out.append(side_strip(P, s, hx - .05, hx, yb + H * .74, .03, M['chrome'] if T < .6 else M['accent'], .02, 2))
    for s in (-1, 1):
        if tz_ - ta > .2:
            out.append(side_strip(P, s, ta, tz_, yb + .05, .1, M['trim'], .035, 8))                       # sill
            if T >= .3:
                out.append(side_strip(P, s, ta + .02, tz_ - .02, yb + .115, .022, M['accent'], .04, 8))  # sill neon
            if T >= .6 and sleek:
                out.append(side_strip(P, s, ta, tz_ + .12, yb + H * .6, .02, M['accent'], .022, 10, rise=-H * .14))
            if boxy and T >= .3:
                for k in range(3):
                    out.append(side_strip(P, s, ta, tz_, yb + H * (.2 + k * .14), .03, M['trim'], .02, 6))
                if T >= .5:
                    out.append(side_strip(P, s, ta, tz_, yb + H * .66, .025, M['accent'], .022, 6))
        if sleek and T >= .3:
            for k in range(3):   # fender gills behind the front wheel
                t0 = tz_ - .03 - k * .035
                out.append(side_strip(P, s, t0 - .012, t0 + .012, yb + H * .52, H * .22, M['well'], .012, 1, rise=.05))
        if sleek and T > .2:
            out.append(side_strip(P, s, C['c0'] / L - .1, C['c0'] / L + .04, yb + H * .52, .11, M['well'], .012, 3))

    # ---- top: hood vents, heat sinks, spine
    if P['low'] or sp.get('spd', 0) >= 450 or T > .4:
        hx = L * .45; z = P['top'](.45)
        out.append(rbox('vent', .5, W * .46, .04, (hx, 0, z + .005), M['well'], .02, 2))
        for k in range(4):
            out.append(rbox('ventbar', .48, .02, .02, (hx, (k - 1.5) * W * .12, z + .02), M['trim'], .005, 1))
    if sleek and T >= .5 and not aggr and sp.get('xt') not in ('hearse', 'limo', 'cage'):
        # exposed heat sink on the rear deck with a glow underneath
        dx = (C['c0'] / L - .97) * L; cxm = (C['c0'] - L * .97) / 2 - .02
        if abs(dx) > .5:
            z = P['top'](cxm / L)
            out.append(rbox('sinkglow', abs(dx) * .5, W * .62, .02, (cxm, 0, z + .012), M['accent'], .005, 1))
            for k in range(7):
                out.append(rbox('sinkfin', abs(dx) * .56, .035, .07, (cxm, (k - 3) * W * .1, z + .04), M['gunmetal'], .008, 1))
    if aggr and sleek:
        carbon = M['trim']
        for s in (-1, 1):
            out.append(tri_plate('blade', [(L * .35, s * P['width'](.35) * .98, yb + H * .35), (-L * .55, s * P['width'](-.55) * 1.05, yb + H * .62),
                                           (-L * .55, s * P['width'](-.55) * 1.02, yb + H * .2)], carbon, .04, 0))
            ft = P['top'](-1) + .62 + .2 * T
            out.append(tri_plate('fin', [(-L * .45, s * W * .55, P['top'](-.45) - .03), (-L * 1.0, s * W * .6, P['top'](-1) - .03), (-L * 1.08, s * W * .68, ft)], M['paint'], .06, .02))
            out.append(tube((-L * .47, s * W * .555, P['top'](-.45) + .01), (-L * 1.085, s * W * .685, ft + .01), .014, M['accent'], 6))
            out.append(cyl('fang', .07, .34, (fx + .16, s * wf * .85, yb + .12), M['chrome'], axis='X', verts=4, r2=.004))
        out.append(rbox('spine', L * .9, .08, .06, (L * .35, 0, P['top'](.35) + .02), carbon, .02, 2, rot=(0, .12, 0)))
        out.append(rbox('spineglow', L * .86, .02, .02, (L * .35, 0, P['top'](.35) + .055), M['accent'], .005, 1, rot=(0, .12, 0)))
        out.append(cyl('turbine', .2, .3, (bx - .1, 0, yb + H * .6), M['gunmetal'], axis='X', verts=20, bev=.03))
        out.append(cyl('turbglow', .15, .32, (bx - .11, 0, yb + H * .6), M['fire'], axis='X', verts=20))
    if aggr and boxy:
        for s in (-1, 1):
            out.append(cyl('stack', .07, .9, (C['c0'] - .1, s * W * .75, C['roofz'] - .1), M['chrome'], axis='Z', verts=16, bev=.01))
            out.append(cyl('stacktip', .085, .08, (C['c0'] - .1, s * W * .75, C['roofz'] + .38), M['well'], axis='Z', verts=16))
            out.append(cyl('stackglow', .05, .02, (C['c0'] - .1, s * W * .75, C['roofz'] + .41), M['fire'], axis='Z', verts=12))
        for k in range(5):
            out.append(cyl('rspike', .05, .2, (C['f0'] + (C['f1'] - C['f0']) * k / 4, 0, C['roofz'] + .1), M['steel'], axis='Z', verts=8, r2=.003))
        for s in (-1, 1):
            for k in range(4):
                xx = C['c1'] - .05 - k * .14
                out.append(rbox('slat', .04, .03, (C['roofz'] - C['yb']) * .7, (xx, s * C['cw'] * 1.01, (C['roofz'] + C['yb']) / 2), M['kitP'], .01, 1))
    if boxy and T >= .3 and sp.get('xt') not in ('tow', 'bin', 'rack', 'cone'):
        for k in range(5):   # cab marker lights
            out.append(rbox('marker', .07, .08, .04, (C['f1'] - .06, (k - 2) * C['rw'] * .4, C['roofz'] + .02), M['amber'], .012, 1))

    # ---- junker dressing
    if T < .03:
        primer = mat('primer', (0.25, 0.26, 0.27), 0.0, 0.85)
        out.append(rbox('primerhood', L * .45, W * 1.15, .02, (L * .62, 0, P['top'](.62) + .005), primer, .01, 1, rot=(0, .16, 0)))
        rust = mat('rust', (0.28, 0.1, 0.03), 0, .9)
        for (u, v_, z) in [(-.5, 1, .35), (.3, -1, .25), (-.75, -1, .45), (.6, 1, .5), (-.2, 1, .3), (.1, -1, .55)]:
            out.append(sphere('rust', .09, (L * u, v_ * side_y(P, u, yb + H * z) * .99, yb + H * z), rust, (1.3, .25, .9)))
        tape = mat('tape', (0.55, 0.56, 0.58), 0, .6)
        out.append(rbox('tape1', .5, .04, .06, (L * .2, P['width'](.2) * .98, yb + H * .6), tape, .005, 1, rot=(.3, 0, 0)))
        out.append(rbox('tape2', .4, .04, .06, (L * .2, P['width'](.2) * .98, yb + H * .6), tape, .005, 1, rot=(-.3, 0, 0)))
        out.append(side_strip(P, -1, -.3, .2, yb + H * .48, H * .5, primer, .012, 5))
    if T < .3 and sleek:
        # home-made upgrades: a hood cable loom and a zip-tied glow tube on the sill
        z = P['top'](.5)
        out.append(tube((L * .3, W * .2, P['top'](.3) + .01), (L * .62, W * .28, P['top'](.62) + .012), .018, M['rubber'], 6))
        out.append(tube((L * .3, W * .26, P['top'](.3) + .01), (L * .62, W * .34, P['top'](.62) + .012), .012, M['caliper'], 6))
        out.append(side_strip(P, 1, ta + .1, tz_ - .12, yb + .12, .025, M['accent'], .04, 5))

    # ---- wings
    if sp.get('spoiler') or (sleek and T > .55):
        wing = wing_parts(P, M, M['trim'] if T > .7 else M['paint'], .9 + .4 * T, big=T > .85)
        out += wing
        if T >= .5:
            tbw = P['top'](-.9); sh = tbw + (.4 if T > .85 else .26) * (.9 + .4 * T)
            out.append(rbox('wingglow', .03, W * (2.0 if T > .85 else 1.8), .02, (-L * .86 - .18 * (.9 + .4 * T), 0, sh + .0), M['tail'], .006, 1))
    elif sleek and T > .3:
        out.append(rbox('lip', .16, W * 1.4, .04, (-L * .93, 0, P['top'](-.93) + .02), M['paint'], .015, 2, rot=(0, .25, 0)))
    if T > .9 and sleek:
        out.append(rbox('roofscoop', .5, .3, .14, ((C['f0'] + C['f1']) / 2 + .05, 0, C['roofz'] + .05), M['trim'], .05, 3))
    return out

# ---------------------------------------------------------------- per-car extras (sp.xt)
def plow_parts(P, M, scale=1.0):
    L = P['L']; W = P['W']; yb = P['yb']; out = []
    bm = bmesh.new()
    xf = P.get('nose', L) + .08; w = W * .95 * min(scale, 1); h = .55 * scale
    vs = [bm.verts.new(p) for p in [(xf, -w, yb - .05), (xf + .5 * scale, 0, yb - .05), (xf, w, yb - .05),
                                    (xf, -w, yb + h), (xf + .5 * scale, 0, yb + h), (xf, w, yb + h)]]
    bm.faces.new((vs[0], vs[1], vs[4], vs[3])); bm.faces.new((vs[1], vs[2], vs[5], vs[4]))
    ob = new_obj('plow', bm, [M['kitP']])
    so = ob.modifiers.new('sol', 'SOLIDIFY'); so.thickness = .07; apply_mods(ob)
    b = ob.modifiers.new('bev', 'BEVEL'); b.width = .02; b.segments = 2; apply_mods(ob)
    smooth(ob, 30); out.append(ob)
    for k in (-3, -1, 1, 3):
        f = 1 - abs(k) / 4
        out.append(rbox('pstripe', .03, .16, h * .85, (xf + .5 * scale * f + .04, k * w / 4.2, yb + h / 2), M['kitA'], .005, 1, rot=(0, 0, math.copysign(.79, -k))))
    for s in (-1, 1):
        out.append(tube((xf + .04, s * W * .5, yb + .2), (P.get('nose', L) - .15, s * W * .5, yb + .2), .05, M['trim']))
    return out

def cage_parts(C, M, m, over=False):
    out = []; L0 = C['c0'] + .1; L1 = C['c1'] - .1; zb = C['yb'] + .02; zt = C['roofz'] + (.18 if over else .05)
    hw = C['cw'] * .98; tw = C['rw'] * .95
    for xx in (L0, (L0 + L1) / 2, L1):
        t = (xx - L0) / (L1 - L0); xt = C['f0'] + (C['f1'] - C['f0']) * t
        out.append(tube((xx, -hw, zb), (xt, -tw, zt), .035, m)); out.append(tube((xx, hw, zb), (xt, tw, zt), .035, m))
        out.append(tube((xt, -tw, zt), (xt, tw, zt), .035, m))
    for s in (-1, 1):
        out.append(tube((C['f0'], s * tw, zt), (C['f1'], s * tw, zt), .035, m))
    return out

def lightbar_parts(C, M, light):
    rz = C['roofz']; bx = max(C['f0'] + .2, C['f1'] - .12); out = [rbox('lbbase', .25, C['rw'] * 1.4, .07, (bx, 0, rz + .05), M['trim'], .03, 2)]
    for k in range(4):
        out.append(rbox('lblamp', .18, C['rw'] * .3, .1, (bx, (k - 1.5) * C['rw'] * .34, rz + .13), light, .03, 2))
    return out

def build_extras(sp, P, M, C, wx, wr):
    x = sp.get('xt'); L = P['L']; W = P['W']; yb = P['yb']; H = P['H']; rz = C['roofz']; out = []
    if sp.get('bed'):
        e = C['c0'] - .08; b0 = -L * .93; mid = (e + b0) / 2; ln = e - b0; top = P['top'](-.5)
        out.append(rbox('bedfloor', ln, W * 1.6, .05, (mid, 0, top - .02), M['trim'], .02, 1))
        for s in (-1, 1):
            out.append(rbox('bedrail', ln, .1, .12, (mid, s * W * .86, top + .05), M['paint'], .03, 2))
        out.append(rbox('tailgate', .1, W * 1.72, .14, (b0, 0, top + .05), M['paint'], .03, 2))
    if x == 'rack':
        for s in (-1, 1):
            out.append(rbox('rail', (C['f1'] - C['f0']) * 1.1, .05, .05, (C['roof'], s * C['rw'] * .8, rz + .06), M['chrome'], .015, 1))
        out.append(rbox('bag1', .9, C['rw'] * 1.2, .26, (C['roof'] - .25, 0, rz + .2), M['trim'], .08, 3))
        out.append(rbox('bag2', .5, .5, .2, (C['roof'] + .5, .25, rz + .17), mat('bagbrown', (0.35, 0.18, 0.08), 0, .7), .06, 3))
        out.append(rbox('strapr', .04, C['rw'] * 1.25, .28, (C['roof'] - .25, 0, rz + .2), M['hazard'], .01, 1))
    elif x == 'hay':
        top = P['top'](-.5)
        for (u, v, h) in [(-.62, -.35, 0), (-.62, .35, 0), (-.36, -.35, 0), (-.36, .35, 0), (-.49, 0, .3)]:
            out.append(rbox('bale', .5, .62, .3, (L * u, W * v, top + .17 + h), M['hay'], .05, 2))
            for k in (-1, 1):
                out.append(rbox('twine', .52, .02, .31, (L * u, W * v + k * .15, top + .17 + h), mat('twine', (.4, .25, .08), 0, .8), .005, 1))
    elif x == 'hearse':
        for s in (-1, 1):
            out.append(rbox('curtain', (C['c1'] - C['c0']) * .4, .02, (rz - C['yb']) * .5, (C['c0'] + (C['c1'] - C['c0']) * .3, s * (C['cw'] * .94), (rz + C['yb']) / 2), M['curtain'], .01, 1))
            out.append(rbox('landau', .5, .03, .05, (C['c0'] + .3, s * C['cw'] * .98, (rz + C['yb']) / 2 + .1), M['chrome'], .01, 1, rot=(0, .5, 0)))
    elif x == 'bus':
        for s in (-1, 1):
            out.append(sphere('stop', .16, (L * .3, s * (W * .99 + .02), yb + H * .6), M['red'], (1, .15, 1)))
    elif x == 'fins':
        for s in (-1, 1):
            bm = bmesh.new()
            pts = [(-L * .95, s * W * .45, P['top'](-.9) - .02), (-L * .45, s * W * .45, P['top'](-.45) - .02), (-L * .95, s * W * .52, P['top'](-.9) + .45)]
            vs = [bm.verts.new(p) for p in pts]; bm.faces.new(vs)
            ob = new_obj('fin', bm, [M['cyan']])
            so = ob.modifiers.new('sol', 'SOLIDIFY'); so.thickness = .05; apply_mods(ob)
            b = ob.modifiers.new('bev', 'BEVEL'); b.width = .015; b.segments = 2; apply_mods(ob)
            out.append(ob)
        out.append(rbox('neonbar', L * 1.2, .05, .03, (0, 0, rz + .015), M['purple'], .01, 1))
    elif x == 'twin':
        # twin thruster nozzles tucked into the tail, inside the body width
        rx = P.get('tail', -L) if False else -L
        for s in (-1, 1):
            out.append(cyl('pod', .13, .4, (rx + .12, s * W * .42, yb + H * .45), M['gunmetal'], axis='X', verts=24, bev=.02, r2=.11))
            out.append(cyl('podring', .14, .05, (rx - .06, s * W * .42, yb + H * .45), M['chrome'], axis='X', verts=24))
            out.append(cyl('podglow', .1, .03, (rx - .09, s * W * .42, yb + H * .45), M['fire'], axis='X', verts=20))
    elif x == 'rocket':
        rx = -L - .35
        out.append(cyl('rkt', .32, .9, (rx + .2, 0, yb + H * .6), M['steel'], axis='X', verts=28, bev=.04))
        for k in range(4):
            out.append(cyl('rktband', .335, .05, (rx + .45 - k * .2, 0, yb + H * .6), M['trim'], axis='X', verts=28))
        out.append(cyl('nozzle', .28, .35, (rx - .35, 0, yb + H * .6), M['gunmetal'], axis='X', verts=28, r2=.2))
        out.append(cyl('flame', .22, .04, (rx - .53, 0, yb + H * .6), M['fire'], axis='X', verts=24))
    elif x == 'plow':
        out += plow_parts(P, M, 1.15)
    elif x == 'cone':
        cx = C['roof'] - .1
        out.append(cyl('cone', .02, .9, (cx, 0, rz + .45), M['cone'], axis='Z', verts=24, r2=.32))
        out.append(sphere('scoop', .42, (cx, 0, rz + 1.0), M['pink']))
        out.append(sphere('cherry', .1, (cx + .05, .05, rz + 1.42), M['red']))
        out.append(tube((cx + .05, .05, rz + 1.48), (cx + .1, .1, rz + 1.65), .015, mat('stem', (.1, .3, .05), 0, .6)))
    elif x == 'tow':
        rxx = -L * .95
        out.append(tube((-L * .55, 0, P['top'](-.5) + .05), (rxx - .4, 0, P['top'](-.5) + .9), .07, M['hazard']))
        out.append(tube((rxx - .4, 0, P['top'](-.5) + .9), (rxx - .55, 0, P['top'](-.5) + .3), .025, M['steel']))
        out.append(rbox('hook', .12, .05, .18, (rxx - .55, 0, P['top'](-.5) + .25), M['steel'], .02, 2))
        out += lightbar_parts(C, M, M['amber'])
    elif x == 'taxi':
        out.append(rbox('taxisign', .5, .22, .2, (C['roof'], 0, rz + .12), M['taxi'], .05, 3))
    elif x == 'limo':
        out.append(rbox('ornament', .14, .03, .08, (L * .9, 0, P['top'](.9) + .05), M['chrome'], .015, 1))
        for s in (-1, 1):
            out.append(rbox('limotrim', L * 1.4, .02, .03, (0, s * P['width'](0) * .97, yb + H * .62), M['chrome'], .008, 1))
    elif x == 'cage':
        out += cage_parts(C, M, M['steel'], over=True)
        out.append(cyl('spare', wr * .9, .26, (-L * .97 - .05, 0, P['top'](-.95) + .1), M['rubber'], axis='X', verts=28, bev=.05))
        out.append(cyl('sparehub', wr * .45, .28, (-L * .97 - .05, 0, P['top'](-.95) + .1), M['rim'], axis='X', verts=20))
    elif x == 'bin':
        b0 = -L * .95; e = C['c0'] - .1; ln = e - b0
        out.append(rbox('binbox', ln, W * 1.9, H * 1.25, ((b0 + e) / 2, 0, P['top'](-.5) + H * .55), M['green'], .1, 3))
        for k in range(5):
            out.append(rbox('rib', .07, W * 1.94, H * 1.2, (b0 + .2 + k * ln / 5, 0, P['top'](-.5) + H * .55), M['green'], .02, 1))
        for s in (-1, 1):
            out.append(rbox('binstripe', ln * .95, .03, .1, ((b0 + e) / 2, s * W * .97, P['top'](-.5) + H * .2), M['hazard'], .01, 1))
        out += lightbar_parts(C, M, M['amber'])
    return out

# ---------------------------------------------------------------- optional parts the game toggles
def build_options(sp, P, M, C, wx, wr):
    L = P['L']; W = P['W']; yb = P['yb']; H = P['H']; opt = {}
    span = max(.6, (wx[0] - wx[-1]) - 2 * (wr + .15))
    mid = (wx[0] + wx[-1]) / 2
    for s, tag in ((1, 'L'), (-1, 'R')):
        wy = P['width'](mid / L) * .97
        pl = [rbox('plate', span, .05, H * .52, (mid, s * (wy + .03), yb + H * .42), M['kitP'], .025, 2)]
        pl.append(rbox('pedge', span * 1.01, .055, .035, (mid, s * (wy + .04), yb + H * .66), M['kitA'], .01, 1))
        for i in range(6):
            for z in (yb + H * .26, yb + H * .58):
                pl.append(cyl('rivet', .022, .03, (mid + (i - 2.5) * span / 6.2, s * (wy + .065), z), M['kitR'], axis='Y', verts=8, bev=.008))
        opt['opt_armor' + tag] = pl
        opt['opt_pipe' + tag] = [cyl('pipe', .07, span + .4, (mid, s * (W * 1.03), yb + .06), M['chrome'], axis='X', verts=20, bev=.01),
                                 cyl('ptip', .085, .14, (mid - span / 2 - .25, s * (W * 1.03), yb + .06), M['chrome'], axis='X', verts=20, bev=.012),
                                 cyl('ptipi', .06, .15, (mid - span / 2 - .26, s * (W * 1.03), yb + .06), M['well'], axis='X', verts=16),
                                 rbox('pheat', span * .5, .02, .1, (mid, s * (W * 1.03 + .07), yb + .07), M['steel'], .01, 1)]
    bars = []
    for s in (-1, 1):
        for k in range(5):
            t = (k + .5) / 5; xt = C['f0'] + (C['f1'] - C['f0']) * (.1 + .8 * t); xx = xt + ((C['c0'] + C['c1']) / 2 + (t - .5) * (C['c1'] - C['c0']) * .55 - xt) * .45
            bars.append(tube((xx, s * C['cw'] * 1.0, C['yb'] + .08), (xt, s * C['rw'] * 1.03, C['roofz'] - .08), .022, M['kitR']))
    opt['opt_cage'] = bars
    fx = L * .985; bx = -L * .985; wf = P['width'](.95) * .95; wb = P['width'](-.95) * .95
    # armour level 4: tubular bush guard up front, steel step bumper with tow hooks at the back
    nx = P.get('nose', fx) + .05; hz = min(P['top'](.9), yb + .55); bw = wf * .92; gm = M['gunmetal']; ch = M['chrome']
    bar = [tube((nx, s_ * bw, yb - .05), (nx + .04, s_ * bw, hz), .045, gm) for s_ in (-1, 1)]
    bar += [tube((nx + .04, -bw, hz), (nx + .04, bw, hz), .045, gm), tube((nx + .02, -bw, yb + .3), (nx + .02, bw, yb + .3), .04, gm)]
    bar += [tube((nx + .03, s_ * bw * .35, yb - .04), (nx + .05, s_ * bw * .35, hz - .05), .035, ch) for s_ in (-1, 1)]
    bar += [tube((nx, s_ * bw, yb + .3), (nx - .35, s_ * bw * 1.02, yb + .3), .035, gm) for s_ in (-1, 1)]
    bar.append(rbox('skid', .3, bw * 1.7, .04, (nx - .05, 0, yb - .07), M['trim'], .01, 1, rot=(0, .35, 0)))
    for s_ in (-1, 1): bar.append(rbox('lamp', .08, .16, .12, (nx + .06, s_ * bw * .6, hz + .09), M['head'], .03, 2))
    rx = bx - .03; rw2 = wb * .95
    rear = [rbox('stepb', .22, rw2 * 2, .16, (rx, 0, yb + .02), gm, .03, 2), rbox('steptop', .24, rw2 * 1.9, .025, (rx, 0, yb + .11), M['trim'], .01, 1)]
    for s_ in (-1, 1): rear += [rbox('hookb', .1, .06, .1, (rx - .14, s_ * rw2 * .55, yb + .02), gm, .02, 1), tube((rx - .19, s_ * rw2 * .55, yb - .02), (rx - .19, s_ * rw2 * .55, yb + .08), .025, M['hazard'] if 'hazard' in M else ch)]
    opt['opt_rubber'] = bar + rear
    opt['opt_wing'] = wing_parts(P, M, M['paint'], 1.0)
    opt['opt_jet'] = wing_parts(P, M, M['trim'], 1.25, big=True)
    opt['opt_bar'] = lightbar_parts(C, M, M['head'])
    rz = C['roofz']
    opt['opt_rack'] = [rbox('rrail', (C['f1'] - C['f0']) * 1.1, .05, .05, (C['roof'], s * C['rw'] * .8, rz + .06), M['chrome'], .015, 1) for s in (-1, 1)] + \
        [rbox('rcross', .05, C['rw'] * 1.7, .04, (C['roof'] + d, 0, rz + .07), M['trim'], .01, 1) for d in (-.3, 0, .3)]
    opt['opt_rscoop'] = [rbox('rscoop', .6, C['rw'] * .7, .16, (C['roof'] + .05, 0, rz + .06), M['paint'], .06, 3, rot=(0, -.08, 0)),
                         rbox('rmouth', .03, C['rw'] * .55, .1, (C['roof'] + .36, 0, rz + .08), M['well'], .01, 1)]
    hz = P['top'](.42)
    opt['opt_scoop'] = [rbox('hscoop', .7, W * .55, .14, (L * .4, 0, hz + .04), M['paint'], .06, 3, rot=(0, -.07, 0)),
                        rbox('hmouth', .03, W * .44, .08, (L * .4 + .36, 0, hz + .07), M['well'], .01, 1)]
    opt['opt_bull'] = [tube((fx + .25, -wf * .8, yb + .05), (fx + .25, -wf * .8, yb + .55), .045, M['chrome']),
                       tube((fx + .25, wf * .8, yb + .05), (fx + .25, wf * .8, yb + .55), .045, M['chrome']),
                       tube((fx + .25, -wf * .8, yb + .55), (fx + .25, wf * .8, yb + .55), .045, M['chrome']),
                       tube((fx + .25, -wf * .8, yb + .3), (fx + .25, wf * .8, yb + .3), .045, M['chrome']),
                       tube((fx + .25, -wf * .5, yb + .05), (fx + .05, -wf * .5, yb + .05), .04, M['chrome']),
                       tube((fx + .25, wf * .5, yb + .05), (fx + .05, wf * .5, yb + .05), .04, M['chrome'])]
    opt['opt_plow'] = plow_parts(P, M, .85)
    jaw = []
    for k in range(9):
        y = (k - 4) * wf * .22
        jaw.append(cyl('tooth', .06, .2, (fx + .2, y, yb + .1 + (.05 if k % 2 else 0)), M['plate'], axis='X', verts=4, r2=.003))
    jaw.append(rbox('jawbar', .1, wf * 2, .12, (fx + .1, 0, yb + .1), M['red'], .03, 2))
    opt['opt_jaw'] = jaw
    opt['opt_glow'] = [rbox('glow', L * 1.6, W * 1.5, .02, (0, 0, .08), M['glowU'], .01, 1)]
    return [join(parts, k) for k, parts in opt.items()]

def anchor(name, loc):
    e = bpy.data.objects.new(name, None); e.location = loc
    bpy.context.collection.objects.link(e); return e

def build_car(sp, out_path):
    reset(); MATS.clear()
    M = std_mats(sp.get('col', '#e3261b'), sp.get('stripe') or '#ffffff', style(sp)['acc'])
    body, P, extra, wx, wr = build_body(sp, M)
    cab, C = build_cabin(sp, P, M)
    det = build_details(sp, P, M, C)
    ext = build_extras(sp, P, M, C, wx, wr)
    L = P['L']; W = P['W']; yb = P['yb']; H = P['H']
    dl = (wx[0] - wx[-1]) - 2 * (wr + .16)
    dm = (wx[0] + wx[-1]) / 2
    if dl > .6:
        decal_patch('decalL', body, M['decalL'], (dm, W * 2, yb + H * .5), (dl, H * .56), 'Y')
        decal_patch('decalR', body, M['decalR'], (dm, -W * 2, yb + H * .5), (dl, H * .56), 'Y')
    hood0 = C['c1'] + .2; hood1 = L * .88
    if hood1 - hood0 > .45 and not P['boxy']:
        decal_patch('decalH', body, M['decalH'], ((hood0 + hood1) / 2, 0, 3), (hood1 - hood0, W * 1.1), 'Z', res=(14, 14))
    build_options(sp, P, M, C, wx, wr)
    car = join([body] + extra + cab + det + ext, 'car_body')
    ww = (.2 if P['sleek'] else .26) * (1 + .5 * P['T']) if not P['low'] else .3 + .06 * P['T']
    wheel = build_wheel(wr, ww, M, T=P['T'], aero=P['T'] >= .6 and (P['sleek'] or P['st']['h'] % 2 == 0))
    for i, x in enumerate(wx):
        for s in (-1, 1):
            w = wheel if (i == 0 and s == 1) else wheel.copy()
            if w is not wheel: bpy.context.collection.objects.link(w)
            w.location = (x, s * (P['width'](x / L) * .985 - ww * .5), wr)
            w.rotation_euler = (0, 0, 0 if s > 0 else math.pi)
            w.name = f'wheel_{i}_{"L" if s > 0 else "R"}'
    A = dict(
        A_roof=(C['roof'], 0, C['roofz']),
        A_hood=(L * .45, 0, P['top'](.45)),
        A_deck=(-L * .8, 0, P['top'](-.8)),
        A_front=(L, 0, yb + .12),
        A_rear=(-L, 0, yb + .16),
        A_sideL=(0, W, yb + H * .45),
        A_sideR=(0, -W, yb + H * .45),
    )
    for k, v in A.items(): anchor(k, v)
    meta = dict(acc=P['st']['acc'], glass=P['st']['glass'], gx=C['roof'], gz=C['roofz'], hoodz=P['top'](.45), tier=P['T'], da=round(dl / (H * .56), 3) if dl > .6 else 4, ha=round((hood1 - hood0) / (W * 1.1), 3), L=L, W=W, yb=yb, H=H, wr=wr, ww=ww, roofw=C['rw'], cabL=C['c1'] - C['c0'], sleek=P['sleek'],
                bed=bool(sp.get('bed')), xt=sp.get('xt') or '')
    car['meta'] = json.dumps(meta)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_apply=True,
                              export_yup=True, export_extras=True)
    return meta

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    spec = json.loads(argv[0]); out = argv[1]
    print('META', json.dumps(build_car(spec, out)))
