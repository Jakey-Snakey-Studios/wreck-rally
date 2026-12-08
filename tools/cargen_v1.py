"""Wreck Rally car generator for Blender (bpy).
Builds an original, stylised video-game car from the game's spec numbers,
with bevelled body, cut wheel arches, real tires and rims, lights, bumpers,
and named anchor empties for bolt-on parts. Exports a .glb.
Coordinates: Blender X forward, Y left, Z up. 1 unit = 10 game px.
"""
import bpy, bmesh, math, json, sys
from mathutils import Vector, Matrix

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

MATS = {}
def mat(name, col, metal=0.0, rough=0.5, emit=None, alpha=1.0):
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
    c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)

def std_mats(col='#e3261b', stripe='#ffffff'):
    return dict(
        paint=mat('paint', srgb(col), 0.3, 0.32),
        stripe=mat('stripe', srgb(stripe or '#ffffff'), 0.2, 0.35),
        trim=mat('trim', (0.035, 0.037, 0.042), 0.2, 0.55),
        glass=mat('glass', (0.02, 0.05, 0.09), 0.6, 0.08),
        chrome=mat('chrome', (0.9, 0.91, 0.93), 1.0, 0.12),
        gunmetal=mat('gunmetal', (0.12, 0.13, 0.14), 0.9, 0.35),
        rubber=mat('rubber', (0.018, 0.018, 0.02), 0.0, 0.85),
        rim=mat('rim', (0.55, 0.57, 0.6), 1.0, 0.25),
        head=mat('headlight', (1, 0.97, 0.85), 0, 0.1, emit=(1, 0.93, 0.7)),
        tail=mat('taillight', (0.6, 0.02, 0.01), 0, 0.15, emit=(1, 0.05, 0.02)),
        amber=mat('amber', (1, 0.45, 0.02), 0, 0.2, emit=(1, 0.4, 0.0)),
        plate=mat('plate', (0.92, 0.9, 0.8), 0, 0.5),
        well=mat('well', (0.01, 0.01, 0.012), 0, 0.9),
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
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector((v.co.x * sx, v.co.y * sy, v.co.z * sz))
    ob = new_obj(name, bm, [m])
    ob.location = loc; ob.rotation_euler = rot
    if bev > 0:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = bev; b.segments = segs; b.limit_method = 'NONE'
        apply_mods(ob)
    smooth(ob, 35)
    return ob

def cyl(name, r, depth, loc, m, axis='Y', verts=24, bev=0.0, segs=2, r2=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    ob = new_obj(name, bm, [m])
    if axis == 'Y': ob.rotation_euler = (math.pi / 2, 0, 0)
    elif axis == 'X': ob.rotation_euler = (0, math.pi / 2, 0)
    ob.location = loc
    if bev > 0:
        b = ob.modifiers.new('bev', 'BEVEL'); b.width = bev; b.segments = segs; b.limit_method = 'ANGLE'
        apply_mods(ob)
    smooth(ob, 40)
    return ob

def join(objs, name):
    objs = [o for o in objs if o]
    for o in bpy.context.selected_objects: o.select_set(False)
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(objs) > 1: bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active; ob.name = name
    return ob

# ---------------------------------------------------------------- body
BOXY = {'van', 'armored', 'pickup'}

def body_profile(sp):
    ty = sp.get('ty') or 'sedan'
    L = sp['l'] / 20; W = sp['w'] / 20 * 0.93
    nz = sp.get('nose', .2); tz = sp.get('tail', .1)
    boxy = ty in BOXY; low = ty in ('hyper', 'super')
    yb = 0.34  # sill height
    H = (0.62 if low else 0.7) if not boxy else 0.92  # body side height above sill
    def width(t):
        w = 1.0
        if t > 0.55: u = (t - .55) / .45; w *= 1 - nz * .55 * u ** 2
        if t < -0.6: u = (-.6 - t) / .4; w *= 1 - tz * .5 * u ** 2
        return W * w
    def top(t):
        h = H
        if t > 0.25:  # hood falls to the nose
            u = (t - .25) / .75; h -= (0.22 if boxy else 0.3 + nz * .35) * u ** 1.6
        if t < -0.55:
            u = (-.55 - t) / .45; h -= (0.06 if boxy else 0.14) * u ** 2
        return yb + h
    return dict(L=L, W=W, yb=yb, H=H, width=width, top=top, boxy=boxy, low=low, ty=ty)

def section(z_w, ylo, yhi, n=20, sq=3.2, tumble=.14):
    pts = []
    yc = (ylo + yhi) / 2; hh = (yhi - ylo) / 2
    for i in range(n):
        a = 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        z = z_w * math.copysign(abs(c) ** (2 / sq), c)
        y = yc + hh * math.copysign(abs(s) ** (2 / sq), s)
        k = max(0, (y - yc) / hh)
        z *= 1 - tumble * k ** 2
        pts.append((y, z))
    return pts

def build_body(sp, M):
    P = body_profile(sp); L = P['L']
    NS = 26; NR = 22
    bm = bmesh.new(); rings = []
    ts = [-1 + 2 * i / (NS - 1) for i in range(NS)]
    for t in ts:
        x = t * L
        ylo = P['yb'] - 0.02
        endk = 1.0
        if abs(t) > .93:  # round off the ends
            u = (abs(t) - .93) / .07; endk = 1 - .5 * u ** 2
        w = P['width'](t) * (endk * .3 + .7) if abs(t) > .93 else P['width'](t)
        yhi = P['top'](t)
        if abs(t) > .93: yhi = ylo + (yhi - ylo) * (0.85 + .15 * endk)
        ring = [bm.verts.new((x, z, y)) for (y, z) in section(w, ylo, yhi, NR, 3.4 if P['boxy'] else 2.9, .1 if P['boxy'] else .18)]
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(NR):
            bm.faces.new((a[i], a[(i + 1) % NR], b[(i + 1) % NR], b[i]))
    bm.faces.new(list(reversed(rings[0]))); bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj('body', bm, [M['paint'], M['stripe'], M['trim'], M['well']])
    sub = ob.modifiers.new('sub', 'SUBSURF'); sub.levels = 1; sub.render_levels = 1
    apply_mods(ob)
    # wheel arches
    wr = wheel_radius(sp)
    wx = wheel_x(sp, P)
    cutters = []
    for x in wx:
        for sgn in (-1, 1):
            c = cyl('cut', wr + 0.09, P['W'], (x, sgn * P['W'] * .95, wr + .02), M['well'], verts=40)
            cutters.append(c)
    cut = join(cutters, 'cutters')
    bo = ob.modifiers.new('bool', 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cut; bo.solver = 'EXACT'
    apply_mods(ob)
    bpy.data.objects.remove(cut)
    # stripe + lower trim by face position
    stripe = sp.get('stripe')
    for p in ob.data.polygons:
        c = p.center
        dmin = min(math.hypot(c.x - x, c.z - (wr + .02)) for x in wx)
        xw = min(wx, key=lambda x: abs(c.x - x)); rv = Vector((xw - c.x, 0, (wr + .02) - c.z))
        inward = rv.length > 0 and p.normal.dot(rv.normalized()) > .55
        if inward and dmin < wr + .14 and abs(c.y) < P['W'] * .99: p.material_index = 3
        elif c.z < P['yb'] + 0.07: p.material_index = 2
        elif stripe and p.normal.z > .55 and abs(c.y) < P['W'] * .17: p.material_index = 1
    smooth(ob, 50)
    # wheel wells (dark inner tubs)
    wells = []
    for x in wx:
        for sgn in (-1, 1):
            wells.append(arch_flare(x, wr + .02, wr + .1, sgn * (P['W'] * .93), sgn, M['trim']))
    return ob, P, wells

def arch_flare(x, zc, R, y, sgn, m):
    # rounded lip that runs over the top of the wheel arch
    bm = bmesh.new(); n = 22; k = 8; rr = .05
    rings = []
    for i in range(n + 1):
        a = math.radians(-12 + 204 * i / n)
        cx, cz = x + R * math.cos(a), zc + R * math.sin(a)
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

def wheel_radius(sp):
    return 0.36 + sp['w'] / 20 * 0.07

def wheel_x(sp, P):
    L = P['L']
    return [L * .6, -L * .6] if sp['l'] < 58 else [L * .64, -L * .3, -L * .64]

# ---------------------------------------------------------------- cabin
def build_cabin(sp, P, M):
    L = P['L']; W = P['W']; boxy = P['boxy']; low = P['low']
    c0, c1 = sp['cab'][0] * L, sp['cab'][1] * L
    if P['ty'] == 'van': c0 = -L * .92
    cl = c1 - c0
    yb = max(P['top'](c0 / L), P['top'](c1 / L)) - 0.04
    yr = P['yb'] + P['H'] + (0.62 if P['ty'] == 'van' else 0.5 if boxy else 0.36 if low else 0.46)
    cw = W * (.86 if boxy else .76); rw = cw * (.94 if boxy else .8)
    f0 = c0 + cl * (.02 if boxy else .14); f1 = c1 - cl * (.1 if boxy else .38 if low else .3)
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in [
        (c0, -cw, yb), (c1, -cw, yb), (c1, cw, yb), (c0, cw, yb),
        (f0, -rw, yr), (f1, -rw, yr), (f1, rw, yr), (f0, rw, yr)]]
    F = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
    for f in F: bm.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj('cabin', bm, [M['paint'], M['glass'], M['trim']])
    b = ob.modifiers.new('bev', 'BEVEL'); b.width = .13; b.segments = 4; b.limit_method = 'NONE'
    apply_mods(ob)
    # glass: inset the big side/front/back faces, keeping a body-coloured frame
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.faces.ensure_lookup_table()
    big = [f for f in bm.faces if f.calc_area() > .12 and abs(f.normal.z) < .85]
    res = bmesh.ops.inset_individual(bm, faces=big, thickness=.055, depth=-.012)
    for f in big: f.material_index = 1
    # B-pillar: split side windows
    bm.to_mesh(ob.data); bm.free()
    smooth(ob, 30)
    parts = [ob]
    if False:
        xm = (f0 + f1) / 2 * .5 + (c0 + c1) / 2 * .5
        for s in (-1, 1):
            zz = s * (cw + rw) / 2 * 1.005
            pil = rbox('bpillar', .1, .06, (yr - yb) * .9, (xm, zz, (yb + yr) / 2), M['paint'], .02, 2,
                       rot=(-s * math.atan2(cw - rw, yr - yb), 0, 0))
            parts.append(pil)
    # mirrors
    for s in (-1, 1):
        parts.append(rbox('mirror', .16, .2, .1, (c1 - cl * .05, s * (cw + .12), yb + .12), M['paint'], .03, 2))
    return parts, dict(roof=(f0 + f1) / 2, roofz=yr, c0=c0, c1=c1, cw=cw, rw=rw, yb=yb)

# ---------------------------------------------------------------- wheels
def build_wheel(r, wdt, M, spokes=5, name='wheel'):
    parts = []
    # tire: lathe a rounded profile
    bm = bmesh.new()
    prof = []
    n = 10
    for i in range(n + 1):
        a = -math.pi / 2 + math.pi * i / n
        prof.append((r * .72 + (r * .28) * (0.55 + .45 * math.cos(a)) ** .5 * 1.0, wdt / 2 * math.sin(a) * 1.02))
    seg = 40
    rings = []
    for k in range(seg):
        th = 2 * math.pi * k / seg
        rings.append([bm.verts.new((rad * math.cos(th), y, rad * math.sin(th))) for rad, y in prof])
    for k in range(seg):
        a, b = rings[k], rings[(k + 1) % seg]
        for i in range(n):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    tire = new_obj('tire', bm, [M['rubber']]); smooth(tire, 60); parts.append(tire)
    # tread blocks
    for k in range(28):
        th = 2 * math.pi * k / 28
        for s in (-1, 1):
            blk = rbox('tread', .1, wdt * .36, .05, (0, 0, 0), M['rubber'], .015, 1)
            blk.location = ((r + .005) * math.cos(th), s * wdt * .21 + (.04 if k % 2 else -.04) * s, (r + .005) * math.sin(th))
            blk.rotation_euler = (0, -th + math.pi / 2, 0)
            parts.append(blk)
    # rim dish
    rim = cyl('rim', r * .66, wdt * .5, (0, wdt * .12, 0), M['rim'], verts=36, bev=.02)
    parts.append(rim)
    lip = cyl('lip', r * .7, wdt * .08, (0, wdt * .4, 0), M['chrome'], verts=36, bev=.012)
    parts.append(lip)
    dark = cyl('rimin', r * .58, wdt * .1, (0, wdt * .42, 0), M['well'], verts=36)
    parts.append(dark)
    for k in range(spokes):
        th = 2 * math.pi * k / spokes
        sp_ = rbox('spoke', r * .62, .05, r * .14, (0, 0, 0), M['rim'], .02, 2)
        sp_.location = (math.cos(th) * r * .3, wdt * .44, math.sin(th) * r * .3)
        sp_.rotation_euler = (0, -th, 0)
        parts.append(sp_)
    parts.append(cyl('hub', r * .17, .06, (0, wdt * .47, 0), M['chrome'], verts=20, bev=.02))
    for k in range(5):
        th = 2 * math.pi * k / 5 + .3
        parts.append(cyl('nut', .022, .04, (math.cos(th) * r * .1, wdt * .5, math.sin(th) * r * .1), M['gunmetal'], verts=6))
    return join(parts, name)

# ---------------------------------------------------------------- details
def build_details(sp, P, M):
    L = P['L']; W = P['W']; yb = P['yb']
    out = []
    fx = L * .985; bx = -L * .985
    wf = P['width'](.97); wb = P['width'](-.97)
    tf = P['top'](.95); tb = P['top'](-.95)
    # bumpers
    out.append(rbox('fbump', .26, wf * 2 * .98, .22, (fx + .02, 0, yb + .08), M['trim'], .07, 3))
    out.append(rbox('rbump', .26, wb * 2 * .98, .22, (bx - .02, 0, yb + .08), M['trim'], .07, 3))
    # grille
    out.append(rbox('grille', .06, wf * .9, (tf - yb) * .32, (fx + .02, 0, yb + .3), M['well'], .02, 2))
    for k in range(4):
        out.append(rbox('gbar', .04, wf * .86, .018, (fx + .045, 0, yb + .24 + k * .045), M['chrome'], .005, 1))
    # headlights
    for s in (-1, 1):
        hz = s * wf * .66
        out.append(rbox('hlhous', .1, wf * .36, .13, (fx - .03, hz, yb + .36), M['chrome'], .03, 2))
        out.append(rbox('hl', .08, wf * .3, .09, (fx + .01, hz, yb + .36), M['head'], .03, 2))
        out.append(rbox('tl', .08, wb * .34, .11, (bx - .0, s * wb * .64, yb + .38), M['tail'], .03, 2))
        out.append(rbox('ind', .06, .1, .05, (fx - .02, s * wf * .92, yb + .24), M['amber'], .015, 1))
        # exhaust
    for s in ((-1, 1) if P['low'] else (-1,)):
        out.append(cyl('exh', .065, .25, (bx - .2, s * wb * .45, yb + .1), M['chrome'], axis='X', verts=16, bev=.01))
        out.append(cyl('exhi', .045, .26, (bx - .2, s * wb * .45, yb + .1), M['well'], axis='X', verts=16))
    # plate
    out.append(rbox('plate', .02, .42, .13, (bx - .1, 0, yb + .2), M['plate'], .01, 1))
    # side skirts
    for s in (-1, 1):
        out.append(rbox('skirt', L * .62, .08, .1, (0, s * (W * .9), yb + .03), M['trim'], .03, 2))
    # spoiler
    if sp.get('spoiler'):
        sx = -L * .86; sh = tb + .26
        out.append(rbox('wing', .32, W * 1.85, .05, (sx, 0, sh), M['paint'], .02, 2, rot=(0, -.12, 0)))
        for s in (-1, 1):
            out.append(rbox('strut', .1, .05, .26, (sx + .04, s * W * .55, tb + .12), M['trim'], .015, 1))
            out.append(rbox('end', .38, .04, .16, (sx, s * W * .93, sh + .02), M['trim'], .015, 1))
    # hood vent for fast cars
    if P['low'] or sp.get('spd', 0) >= 450:
        hx = L * .45
        out.append(rbox('vent', .5, W * .5, .04, (hx, 0, P['top'](.45) + .005), M['well'], .02, 2))
        for k in range(4):
            out.append(rbox('ventbar', .48, .02, .02, (hx, (k - 1.5) * W * .13, P['top'](.45) + .02), M['trim'], .005, 1))
    # door seams & handles (thin dark lines)
    for s in (-1, 1):
        out.append(rbox('handle', .14, .03, .04, (sp['cab'][0] * L * .2, s * (W * .985), yb + P['H'] * .72), M['chrome'], .01, 1))
    return out

def anchor(name, loc):
    e = bpy.data.objects.new(name, None); e.location = loc
    bpy.context.collection.objects.link(e); return e

def build_car(sp, out_path):
    reset(); MATS.clear()
    M = std_mats(sp.get('col', '#e3261b'), sp.get('stripe') or '#ffffff')
    body, P, wells = build_body(sp, M)
    cab, C = build_cabin(sp, P, M)
    det = build_details(sp, P, M)
    car = join([body] + wells + cab + det, 'car_body')
    wr = wheel_radius(sp); ww = 0.34 + sp['w'] / 20 * .04
    wheel = build_wheel(wr, ww, M)
    wheels = []
    for i, x in enumerate(wheel_x(sp, P)):
        for s in (-1, 1):
            if wheel.users_collection and not wheels and s == -1 and i == 0:
                w = wheel
            else:
                w = wheel.copy(); bpy.context.collection.objects.link(w)
            w.location = (x, s * (P['W'] * .93 - ww * .38), wr)
            w.rotation_euler = (0, 0, 0 if s > 0 else math.pi)
            w.name = f'wheel_{i}_{"L" if s>0 else "R"}'
            wheels.append(w)
    L = P['L']; W = P['W']
    A = dict(
        A_roof=(C['roof'], 0, C['roofz']),
        A_hood=(L * .5, 0, P['top'](.5)),
        A_deck=(-L * .78, 0, P['top'](-.78)),
        A_front=(L, 0, P['yb'] + .15),
        A_rear=(-L, 0, P['yb'] + .2),
        A_sideL=(0, W * .99, P['yb'] + P['H'] * .45),
        A_sideR=(0, -W * .99, P['yb'] + P['H'] * .45),
    )
    for k, v in A.items(): anchor(k, v)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_apply=True,
                              export_yup=True, export_extras=True)
    return dict(P={k: v for k, v in P.items() if not callable(v)}, anchors=A, wheel_r=wr)

if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    spec = json.loads(argv[0]); out = argv[1]
    print(json.dumps(build_car(spec, out)))
