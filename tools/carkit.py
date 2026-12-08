"""Wreck Rally car builder v3: real car bodies + our own kit.

Each car starts from a generic CC0 body (real proportions, fenders, wheel wells, seats) taken from the
packs already credited in Crumple Zone (Scitizia Rally Fleet, Quaternius LowPoly Cars, Rgsdev Low Poly
Vehicles). We measure that body, then fit our own wheels, lights, neon, aero, extras, upgrade parts,
decal patches and weapon mounts to it and export one .glb.

Usage: python3 carkit.py -- '<car spec json>' out.glb
Blender axes: X forward, Y left, Z up. 1 unit = 1 metre = 10 game px.
"""
import bpy, bmesh, math, json, sys, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cargen as G
from cargen import rbox, cyl, tube, sphere, ring, join, smooth, new_obj, apply_mods, mat, tri_plate

HERE = os.path.dirname(os.path.abspath(__file__))
#            base model, kind, length factor, width scale, base already has a rear wing
BASE = {
    'Rustbucket': ('dz_fairlt', 'sedan', 1, 1, 0), 'Gnat': ('dz_compact', 'hatch', 1, 1, 0), 'Scoop': ('dz_shvan', 'van', 1, 1, 0),
    'Stinger': ('dz_kiri86', 'coupe', 1, 1, 0), 'Soccer Mom': ('dz_kiri10', 'hatch', 1, 1, 0), 'Cabbie': ('dz_kiri94', 'sedan', 1, 1, 0),
    'Brick': ('dz_lct95', 'armored', 1, 1, 0), 'Mule': ('dz_lightbody', 'pickup', 1, 1, 0), 'Hook': ('dz_conquer', 'pickup', 1, 1, 0),
    'Bulldog': ('dz_urban', 'pickup', 1, 1, 0), 'Dune Bug': ('dz_asti', 'hatch', 1, 1, 0), 'Switchblade': ('dz_tiara', 'coupe', 1, 1, 0),
    'Rattler': ('dz_duke', 'muscle', 1, 1, 0), 'Hearse': ('dz_fairsw', 'sedan', 1.04, 1, 0), 'Fang': ('dz_thunder', 'coupe', 1, 1, 1),
    'Stretch': ('dz_illinois', 'sedan', 1.22, 1, 0), 'Juggernaut': ('dz_rancher', 'pickup', 1, 1, 0), 'Garbage King': ('dz_lct07', 'armored', 1, 1, 0),
    'Thunder Bus': ('dz_lct07', 'bus', 1.15, 1.08, 0), 'Hellfire': ('dz_cheetah', 'super', 1, 1, 0), 'Voidrunner': ('dz_saba', 'hyper', 1, 1, 0),
    'Comet': ('dz_hazer', 'hyper', 1, 1, 0), 'Warhorse': ('dz_lct95', 'armored', 1.05, 1.05, 0), 'Rocket Sled': ('dz_phoenix', 'muscle', 1, 1, 0),
    'Phantom': ('m_goblin', 'super', 1, 1, 0),
    'Deuce': ('dz_hotrod', 'muscle', 1, 1, 0), 'Whiplash': ('dz_saba', 'super', 1, 1, 1), 'Blackjack': ('dz_cheetah', 'super', 1, 1, 0),
}
# second wave (Scrap Dome): newer base-fleet bodies
from sd_new import NEW as _NEW
for _c in _NEW: BASE.setdefault(_c[0], (_c[1], _c[2], 1, 1, _c[3]))
_NEWB = {_c[1] for _c in _NEW}
CABX = {'dz_bokaroo': (-.86, .31)}   # cabin glass span as a fraction of half-length, where the windows are split by wide pillars
# simple bodies borrow real wheels (tyre + rim) from a detailed model
# every base is a detailed base-fleet car (fleet/ in the repo) with its own real wheels; per-car entries win over per-base ones
WHEEL_UP = {'r_bus': 1.8, 'r_fire': 1.75, 'r_limo': 1.25, 'r_monster': 1.12, 'Juggernaut': 1.35}   # bigger-than-stock wheels for a dramatic stance
DONOR = {'Juggernaut': 'dz_rancher', 'r_limo': 'dz_illinois', 'r_bus': 'dz_lct95', 'r_fire': 'dz_lct95', 'r_monster': 'dz_lightbody', 'redemoinho': 'dz_tiara', 'fogareiro': 'dz_tiara'}

def load_donor_wheel(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HERE, 'czu', name + '.glb'))
    bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in before]
    wm = [o for o in new if o.type == 'MESH' and o.name.startswith('Roda_DE')]
    for o in wm:
        mw = o.matrix_world.copy(); o.data = o.data.copy(); o.parent = None; o.data.transform(mw); o.matrix_world = Matrix.Identity(4)
    for o in new:
        if o not in wm: bpy.data.objects.remove(o)
    ob = join(wm, 'donor')
    # turn it the same way as the bodies (+90 degrees about Z), centre it and measure it
    ob.data.transform(Matrix.Rotation(math.pi / 2, 4, 'Z'))
    vs = [v.co for v in ob.data.vertices]
    mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))); mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    ob.data.transform(Matrix.Translation(-(mn + mx) / 2))
    return ob, max(mx.x - mn.x, mx.z - mn.z) / 2, mx.y - mn.y, 1 if (mn.y + mx.y) > 0 else -1

DETAILED = lambda b: b.startswith('dz_') or b.startswith('m_')
MATMAP = {'Carroceria': 'paint', 'Pintura': 'paint', 'Kit': 'paint', 'Pintura2': 'paint2', 'Secundaria': 'livery', 'Vidro': 'glass',
          'Caixa': 'well', 'Preto': 'trim', 'Trim': 'trim', 'Cromo': 'chrome', 'Placa': 'plate', 'Luz': 'head', 'Farol': 'head',
          'Lanterna': 'tail', 'Sirene': 'amber', 'Forro': 'interior', 'Banco': 'seat'}
PAINTED = ('paint', 'paint2', 'livery', 'paintT')


def import_base(name, target_len, ys, target_w=None):
    """Load a base body, turn it to face +X, scale it, split off the wheels. Returns (body object, wheel list)."""
    p = os.path.join(HERE, 'czu', name + '.glb')
    bpy.ops.import_scene.gltf(filepath=p if os.path.exists(p) else os.path.join(HERE, 'cz', name + '.json'))
    bpy.context.view_layer.update()
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    # bake world transforms into the mesh data
    for o in meshes:
        mw = o.matrix_world.copy()
        o.data = o.data.copy()            # wheels and doors share mesh data; give each its own before baking
        o.parent = None
        o.data.transform(mw); o.matrix_world = Matrix.Identity(4)
    for o in [o for o in bpy.data.objects if o.type != 'MESH']:
        bpy.data.objects.remove(o)
    for o in [o for o in meshes if o.name.startswith('Sombra')]:
        meshes.remove(o); bpy.data.objects.remove(o)
    pts = [v.co for o in meshes if not o.name.startswith('Roda') for v in o.data.vertices]
    ymin = min(p.y for p in pts); ymax = max(p.y for p in pts)
    s = target_len / (ymax - ymin)
    if target_w:
        xmin = min(p.x for p in pts); xmax = max(p.x for p in pts)
        s = .5 * (s + target_w / (xmax - xmin)); ys = 1
    yc = (ymin + ymax) / 2
    # base faces -Y; rotate +90 degrees about Z so it faces +X, centre it, scale it
    Mx = Matrix.Diagonal((s, s * ys, s, 1)) @ Matrix.Rotation(math.pi / 2, 4, 'Z') @ Matrix.Translation((0, -yc, 0))
    for o in meshes: o.data.transform(Mx)
    groups = {}
    for o in [o for o in meshes if o.name.startswith('Roda')]:
        groups.setdefault(o.name[:7], []).append(o); meshes.remove(o)
    wl = []
    for k, objs in groups.items():
        vs = [v.co for o in objs for v in o.data.vertices]
        mn = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))); mx = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        c = (mn + mx) / 2
        wob = join(objs, 'wheel_' + k)
        wob.data.transform(Matrix.Translation(-c)); wob.location = c
        wl.append(dict(x=c.x, z=c.z, r=max(mx.x - mn.x, mx.z - mn.z) / 2, w=mx.y - mn.y, yout=max(abs(mn.y), abs(mx.y)), side=1 if c.y > 0 else -1, ob=wob))
    body = join(meshes, 'body')
    return body, wl, s


def remap_wheel(ob, M):
    me = ob.data
    for i, m in enumerate(me.materials):
        n = m.name.split('.')[0]
        if n == 'Pneu': me.materials[i] = M['rubber']
        elif n == 'Roda' and not any(nd.type == 'TEX_IMAGE' for nd in (m.node_tree.nodes if m.node_tree else [])): me.materials[i] = M['rim']
        elif n == 'Roda': m.name = 'wheeltex'

def keep_textures(body):
    """Detailed bases keep their own textured materials; only the paint and glass get names the game recolours."""
    for m in body.data.materials:
        n = m.name.split('.')[0]
        if n in ('Pintura', 'Pintura2', 'Urban10_bodymat', 'car_body') and n != 'car_body' or n == 'Pintura': m.name = 'paintT'
        elif n.startswith('Vidro'): m.name = 'glassX'
    smooth(body, 40)

def remap_materials(body, M, keep_normals, plain=False):
    me = body.data
    names = []
    for i, m in enumerate(me.materials):
        key = MATMAP.get(m.name.split('.')[0], 'trim')
        if plain and key == 'paint2': key = 'paint'
        if m.name.startswith('Trim'):
            # number plates are the tiny trim panels on the centre line; everything else is black trim
            vs = [me.vertices[j].co for p in me.polygons if p.material_index == i for j in p.vertices]
            n = sum(1 for p in me.polygons if p.material_index == i)
            if vs and n <= 16 and max(abs(v.y) for v in vs) < .62 and max(v.z for v in vs) - min(v.z for v in vs) < .45: key = 'plate'
        me.materials[i] = M[key]; names.append(key)
    # merge duplicate slots so each material appears once
    order = []; idx = {}
    for n in names:
        if n not in idx: idx[n] = len(order); order.append(n)
    target = [idx[names[p.material_index]] for p in me.polygons]
    me.materials.clear()
    for n in order: me.materials.append(M[n])
    for p, t in zip(me.polygons, target): p.material_index = t
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0006)
    bm.to_mesh(me); bm.free()
    if not keep_normals:
        try:
            bpy.context.view_layer.objects.active = body; body.select_set(True)
            bpy.ops.mesh.customdata_custom_splitnormals_clear()
        except Exception: pass
        smooth(body, 34)
    return order


class Meas:
    """Ray-cast measurements of the body."""
    def __init__(self, body):
        me = body.data
        self.v = [v.co.copy() for v in me.vertices]; self.p = [tuple(p.vertices) for p in me.polygons]
        self.pm = [me.materials[p.material_index].name.split('.')[0] for p in me.polygons]
        self.pn = [p.normal.copy() for p in me.polygons]; self.pc = [p.center.copy() for p in me.polygons]
        self.bvh = BVHTree.FromPolygons(self.v, self.p)
        xs = [v.x for v in self.v]; ys = [v.y for v in self.v]; zs = [v.z for v in self.v]
        self.x0, self.x1 = min(xs), max(xs); self.zmax = max(zs); self.L = max(-self.x0, self.x1)
    def ray(self, o, d):
        h = self.bvh.ray_cast(Vector(o), Vector(d))
        return h if h[0] is not None else None
    def down(self, x, y):
        return self.ray((x, y, self.zmax + 2), (0, 0, -1))
    def up(self, x, y):
        return self.ray((x, y, -2), (0, 0, 1))
    def side(self, x, z, s):
        return self.ray((x, s * 8, z), (0, -s, 0))
    def front(self, y, z, s=1):
        return self.ray((s * 30, y, z), (-s, 0, 0))
    def bbox_of(self, mat_name, pred=None):
        ps = [self.pc[i] for i, m in enumerate(self.pm) if m == mat_name and (pred is None or pred(i))]
        if not ps: return None
        vs = [self.v[j] for i, m in enumerate(self.pm) if m == mat_name and (pred is None or pred(i)) for j in self.p[i]]
        return (Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))), Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs))))


def grid_patch(name, m, us, vs, fn, uv=True, flip=False):
    """A surface patch: fn(u, v) returns a point on the body (or None to leave a hole)."""
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UVMap'); grid = {}
    for i, u in enumerate(us):
        for j, v in enumerate(vs):
            p = fn(u, v)
            if p is not None: grid[i, j] = bm.verts.new(p)
    n = 0
    for i in range(len(us) - 1):
        for j in range(len(vs) - 1):
            q = [grid.get(k) for k in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
            if any(x is None for x in q): continue
            f = bm.faces.new(q); n += 1
            for lp, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                uu = a / (len(us) - 1); lp[uvl].uv = ((1 - uu) if flip else uu, b / (len(vs) - 1))
    if not n: bm.free(); return None
    for v in [v for v in bm.verts if not v.link_faces]: bm.verts.remove(v)
    ob = new_obj(name, bm, [m]); smooth(ob, 80)
    return ob


def lin(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def build_car(sp, out_path):
    G.reset(); G.MATS.clear()
    name = sp['name']; base, kind, lenk, ys, haswing = BASE[name]
    T = sp.get('tier', .3); st = G.style(sp)
    M = G.std_mats(sp.get('col', '#e3261b'), sp.get('stripe') or '#ffffff', st['acc'])
    M['livery'] = mat('livery', G.srgb(sp.get('stripe') or sp.get('col', '#e3261b')), .2, .35)
    M['interior'] = mat('interior', (0.02, 0.022, 0.026), 0, 0.8); M['seat'] = mat('seat', (0.07, 0.07, 0.08), 0, 0.6)
    scitizia = not base[1] == '_'
    det = DETAILED(base)
    body, wl, scale = import_base(base, sp['l'] / 10 * lenk, ys, sp['w'] / 10 if det else None)
    if det: keep_textures(body)
    else: remap_materials(body, M, keep_normals=scitizia, plain=base in ('r_ambulance',))
    if base == 'r_ambulance':   # plain box truck: paint over the side emblems
        me = body.data; ti = [i for i, m in enumerate(me.materials) if m.name == 'trim']; pi = [i for i, m in enumerate(me.materials) if m.name == 'paint']
        if ti and pi:
            zs = [v.co.z for v in me.vertices]; zmid = (min(zs) + max(zs)) / 2
            for p in me.polygons:
                if p.material_index == ti[0] and abs(p.normal.y) > .9 and p.center.z > zmid * .9 and p.area < .5: p.material_index = pi[0]
    ms = Meas(body)
    L = ms.L
    boxy = kind in ('van', 'pickup', 'armored', 'bus'); sleek = not boxy; low = kind in ('super', 'hyper'); aggr = T >= .74

    # ------------------------------------------------------------ measure the body
    hiz = ms.zmax * .55   # cabin glass only (light lenses sit lower)
    gl = ms.bbox_of('glass', lambda i: ms.pc[i].z > hiz) or ms.bbox_of('glassX', lambda i: ms.pc[i].z > hiz)
    if base in _NEWB:   # newer bodies keep head and tail lamps in the glass atlas: keep the biggest run of window glass along the car
        ar = [p.area for p in body.data.polygons]; zc = ms.zmax * .68; end = 9 if kind in ('van', 'armored') else .9 * ms.L
        gi = sorted((i for i, m in enumerate(ms.pm) if m in ('glass', 'glassX') and ms.pc[i].z > zc and abs(ms.pc[i].x) < end), key=lambda i: ms.pc[i].x)
        runs, cur = [], []
        for i in gi:
            if cur and ms.pc[i].x - ms.pc[cur[-1]].x > .45: runs.append(cur); cur = []
            cur.append(i)
        if cur: runs.append(cur)
        if runs:
            best = max(runs, key=lambda r: sum(ar[i] for i in r)); x0_, x1_ = ms.pc[best[0]].x, ms.pc[best[-1]].x
            if base in CABX: x0_, x1_ = (CABX[base][0] * ms.L, CABX[base][1] * ms.L)
            g2 = ms.bbox_of(ms.pm[best[0]], lambda i: ms.pc[i].z > hiz and x0_ - .02 <= ms.pc[i].x <= x1_ + .02)
            if g2: gl = g2
    c0, c1 = gl[0].x, gl[1].x
    def top(t):
        h = ms.down(max(-.995, min(.995, t)) * L, 0)
        return h[0].z if h else 0.5
    xs = lin(c0, c1, 40)
    def roof_pt(x):   # height of the solid roof at x: both sides must agree, so thin bars, poles and lamps are ignored
        hs = [ms.down(x, y) for y in (-.3, .3)]
        return min(h[0].z for h in hs) if all(hs) else 0
    tops = [roof_pt(x) for x in xs]
    roofz = max(tops)
    roof_x = [x for x, z in zip(xs, tops) if z >= roofz - .05]
    f0, f1 = min(roof_x), max(roof_x)
    if f1 - f0 < .3: f0, f1 = (c0 + c1) / 2 - .3, (c0 + c1) / 2 + .3
    side_gl = ms.bbox_of('glass', lambda i: abs(ms.pn[i].y) > .45 and ms.pc[i].z > hiz) or ms.bbox_of('glassX', lambda i: abs(ms.pn[i].y) > .45 and ms.pc[i].z > hiz)
    belt = (side_gl or gl)[0].z
    wr = sum(w['r'] for w in wl) / len(wl); tw = sum(w['w'] for w in wl) / len(wl)
    axles = sorted({round(w['x'], 2) for w in wl}, reverse=True)
    wx = axles; wt = [x / L for x in wx]
    def side_hit(x, z, s=1):
        h = ms.side(x, z, s)
        return abs(h[0].y) if h else None
    # sill height: lowest point of the body side between the axles
    midx = (wx[0] + wx[-1]) / 2
    yb = next((z for z in lin(.05, 1.2, 60) if side_hit(midx, z)), .25)
    H = max(.3, belt - yb)
    zmid = yb + H * .5
    def width(t):
        x = max(-.98, min(.98, t)) * L
        for z in (zmid, yb + H * .7, yb + H * .85, yb + H * .3):
            y = side_hit(x, z)
            if y: return y
        return .8
    W = max(width(t) for t in (-.5, -.2, 0, .2, .5))
    cw = side_hit((c0 + c1) / 2, belt + .04) or W * .9
    rw = side_hit((f0 + f1) / 2, roofz - .1) or cw * .8
    def side_y(P_, t, z):
        y = side_hit(t * L, z)
        return y if y else width(t)
    def top_at(P_, t, y):
        h = ms.down(t * L, y); return h[0].z if h else top(t)
    G.side_y = side_y; G.top_at = top_at
    P = dict(L=L, W=W, yb=yb, H=H, width=width, top=top, boxy=boxy, low=low, sleek=sleek, ty=kind, wt=wt, T=T, aggr=aggr,
             wedge=sleek and (low or T >= .5), facet=boxy or aggr, sq=3, tumble=.1, st=st, roof=roofz)
    def surf(x, y=0.0):
        h = ms.down(x, y); return h[0].z if h else roofz
    xt_ = sp.get('xt')
    roof_gear = xt_ in ('taxi', 'rack', 'cone', 'tow', 'bin') or base in ('dz_urban', 'dz_lightbody')
    gear_x = f1 - min(.15, .2 * (f1 - f0)) if roof_gear else (f0 + f1) / 2
    gun_x = f0 + min(.15, .2 * (f1 - f0)) if roof_gear else (f0 + f1) / 2
    if xt_ == 'rack': gear_x = (f0 + f1) / 2
    C = dict(roof=gear_x, roofz=roof_pt(gear_x) or surf(gear_x), c0=c0, c1=c1, f0=f0, f1=f1, cw=cw, rw=rw, yb=belt)
    gunA = (gun_x, 0, roof_pt(gun_x) or surf(gun_x))
    if kind in ('armored',) and base.startswith('dz_lct'):   # box trucks: the turret rides on the cargo box
        bxm = (c0 - .3 - L + .3) / 2; gunA = (bxm, 0, surf(bxm))
    GUN_ON_HOOD = xt_ == 'rack' or base == 'dz_urban'
    GUN_ON_DECK = roof_gear and kind in ('sedan', 'hatch', 'van') and not GUN_ON_HOOD   # lights keep the roof, turret on the trunk
    gun_post = None
    if base == 'dz_urban':   # SUV: lightbar up front, turret at the back of the roof
        gunA = (f0 + .1, 0, roof_pt(f0 + .1) or surf(f0 + .1))
    elif roof_gear and kind == 'pickup':   # lights keep the cab roof, the turret rides in the bed on a post
        bx = (c0 - .2 - L + .25) / 2; fl = surf(bx); gz_ = max(belt + .06, fl + .2)
        gunA = (bx, 0, gz_); gun_post = (bx, fl, gz_)
    ta = wt[-1] + (wr + .14) / L; tz_ = wt[0] - (wr + .14) / L
    hd = ms.bbox_of('headlight'); tl = ms.bbox_of('taillight')
    out = []           # everything joined into the body
    if gun_post and False:   # guns now ride on the hood
        bx, fl, gz_ = gun_post
        out.append(cyl('gunpost', .09, gz_ - fl + .02, (bx, 0, (fl + gz_) / 2), M['gunmetal'], axis='Z', verts=16, bev=.01))
        out.append(cyl('gunbase', .2, .05, (bx, 0, fl + .025), M['gunmetal'], axis='Z', verts=20, bev=.01))
    xt = sp.get('xt')
    def nose(y, z, strict=False):
        h = ms.front(y, z, 1)
        if not h or (strict and (h[0].x < L - .55 or h[1].x < .25)): return None
        return h[0].x
    def tail(y, z, strict=False):
        h = ms.front(y, z, -1)
        if not h or (strict and (h[0].x > ms.x0 + .55 or h[1].x > -.25)): return None
        return h[0].x

    def cross_strip(z, yh, h, m, rear=False, lift=.012, n=17):
        """A light blade that follows the nose (or tail) from side to side."""
        f = tail if rear else nose
        def fn(u, v):
            x = f(u, z + v, True)
            if x is None: return None
            return Vector((x + (-lift if rear else lift), u, z + v))
        return grid_patch('blade', m, lin(-yh, yh, n), [-h / 2, h / 2], fn, uv=False)

    def top_band(x0, x1, y0, y1, m, only=PAINTED, nx=None, ny=4, lift=.007):
        nx = nx or max(4, int(abs(x1 - x0) / .05))
        def fn(u, v):
            h = ms.down(u, v)
            if not h or h[1].z < .3 or (only and ms.pm[h[2]] not in only): return None
            return h[0] + Vector((0, 0, lift))
        return grid_patch('band', m, lin(x0, x1, nx), lin(y0, y1, ny), fn, uv=False)

    def side_band(s, x0, x1, z0, z1, m, only=PAINTED, lift=.008, nx=None, nz=3):
        nx = nx or max(3, int(abs(x1 - x0) / .06))
        def fn(u, v):
            h = ms.side(u, v, s)
            if not h or (only and ms.pm[h[2]] not in only): return None
            return h[0] + Vector((0, s * lift, 0))
        us = lin(x0, x1, nx) if s > 0 else lin(x1, x0, nx)
        return grid_patch('sband', m, us, lin(z0, z1, nz), fn, uv=False)

    # ------------------------------------------------------------ stripes (shown when the player picks them)
    out.append(top_band(-L, L, -W * .15, W * .15, M['stripeC']))
    for s in (-1, 1):
        out.append(top_band(-L, L, s * W * .2, s * W * .32, M['stripeT'], ny=3))
        out.append(side_band(s, -L * .97, L * .97, yb + H * .4, yb + H * .52, M['stripeS']))

    # ------------------------------------------------------------ lights
    if hd and T >= .3:
        zc = (hd[0].z + hd[1].z) / 2; yh = max(abs(hd[0].y), abs(hd[1].y))
        out.append(cross_strip(zc, yh * .98, .026, M['led'] if T >= .6 else M['head']))
        if aggr:
            for s in (-1, 1):
                b = cross_strip(zc - (hd[1].z - hd[0].z) * .5 - .05, yh * .5, .022, M['accent'])
                if b: b.location.y = s * yh * .45; out.append(b)
    if tl and T >= .2:
        zc = (tl[0].z + tl[1].z) / 2; yh = max(abs(tl[0].y), abs(tl[1].y))
        out.append(cross_strip(zc, yh * 1.0, .035, M['tail'], rear=True))
        if T >= .6: out.append(cross_strip(zc - (tl[1].z - tl[0].z) * .5 - .05, yh * .6, .018, M['accent'], rear=True))

    # ------------------------------------------------------------ neon and side details
    for s in (-1, 1):
        if tz_ - ta > .15:
            if T >= .3 or (T >= .1 and s > 0):
                out.append(side_band(s, ta * L, tz_ * L, yb + .03, yb + .055, M['accent'], only=None, lift=.014, nz=2))
            if T >= .6 and sleek:
                out.append(side_band(s, ta * L, (tz_ + .1) * L, yb + H * .7, yb + H * .72, M['accent'], lift=.01, nz=2))
            if boxy and T >= .5:
                out.append(side_band(s, -L * .9, L * .9, yb + H * .62, yb + H * .64, M['accent'], lift=.01, nz=2))
        if sleek and T >= .3:
            for k in range(3):   # fender gills behind the front wheel
                x = tz_ * L - .04 - k * .07
                out.append(side_band(s, x - .018, x + .018, yb + H * .42, yb + H * .66, M['well'], lift=.006, nx=2, nz=3))
    if T >= .5 and sleek:
        for s in (-1, 1):
            out.append(top_band(f0 + .05, f1 - .05, s * rw * .82, s * rw * .86, M['accent'], ny=2, lift=.01))

    # ------------------------------------------------------------ roof and deck tech
    if T >= .1 and xt not in ('cone', 'rack', 'bin') and kind != 'bus':
        ax = f0 + .12; ay = -rw * .6; az = top_at(None, ax / L, ay)
        out.append(tube((ax, ay, az - .02), (ax - .16, ay, az + .36), .011, M['trim'], 6))
        out.append(sphere('aerialtip', .028, (ax - .16, ay, az + .37), M['accent']))
    if T < .3 and sleek and xt not in ('taxi', 'cage'):
        bxp = (f0 + f1) / 2 - .1; bz = top_at(None, bxp / L, -rw * .3)
        out.append(rbox('blackbox', .26, .2, .08, (bxp, -rw * .3, bz + .04), M['gunmetal'], .02, 2))
        out.append(rbox('boxled', .03, .05, .03, (bxp + .14, -rw * .3, bz + .045), M['accent'], .005, 1))
    hood_x = (c1 + .12 + L * .9) / 2
    hh = ms.down(hood_x, 0)
    hood_ok = hh is not None and c1 < L * .55
    if hood_ok and sleek and (low or T > .4):
        n = hh[1]; ang = -math.atan2(n.x, n.z)
        out.append(rbox('vent', .42, W * .42, .03, (hood_x, 0, hh[0].z + .004), M['well'], .012, 2, rot=(0, ang, 0)))
        for k in range(4):
            out.append(rbox('ventbar', .4, .02, .02, (hood_x, (k - 1.5) * W * .11, hh[0].z + .016), M['trim'], .005, 1, rot=(0, ang, 0)))
    deck_len = c0 - (-L)
    if sleek and .5 <= T and not aggr and deck_len > .7 and xt not in ('hearse', 'limo', 'cage'):
        dx = (c0 - L) / 2 + .05; dh = ms.down(dx, 0)
        if dh:
            out.append(rbox('sinkglow', deck_len * .4, W * .6, .02, (dx, 0, dh[0].z + .012), M['accent'], .005, 1))
            for k in range(7):
                out.append(rbox('sinkfin', deck_len * .44, .035, .06, (dx, (k - 3) * W * .095, dh[0].z + .035), M['gunmetal'], .008, 1))

    # ------------------------------------------------------------ aero
    fz = (lambda h: h[0].z if h else yb)(ms.up(L * .9, 0))
    wf = width(.93); wb = width(-.93)
    if False:
        out.append(rbox('splitter', .16 + .2 * T, wf * (1.9 + .25 * T), .03, (L - .02 + .08 * T, 0, fz - .005), M['trim'], .012, 2))
    if False:
        n = 3 + int(T * 4); rz_ = (lambda h: h[0].z if h else yb)(ms.up(-L * .9, 0))
        for k in range(n):
            out.append(rbox('diff', .22 + .12 * T, .025, .09 + .05 * T, (-L + .06, (k - (n - 1) / 2) * wb * 1.3 / n, rz_ + .02), M['trim'], .01, 1))
    if False:
        for s in (-1, 1):
            out.append(rbox('canard', .24, .13, .02, (L * .9, s * (width(.9) + .03), yb + H * .3), M['trim'], .008, 1, rot=(s * .45, -.2, 0)))
    wants_wing = sp.get('spoiler') or (sleek and T > .55)
    if wants_wing and not haswing and kind not in ('pickup',) and xt not in ('rocket', 'hearse', 'limo'):
        out += G.wing_parts(P, M, M['trim'] if T > .7 else M['paint'], .9 + .4 * T, big=T > .85)
        tbw = top(-.9); sc_ = .9 + .4 * T; sh = tbw + (.4 if T > .85 else .26) * sc_
        if T >= .5: out.append(rbox('wingglow', .03, W * (2.0 if T > .85 else 1.8), .02, (-L * .86 - .18 * sc_, 0, sh), M['tail'], .006, 1))
    if False:
        if xt != 'fins':
            for s in (-1, 1):
                ft = top(-.97) + .5 + .15 * T
                pts = [(-L * .4, s * W * .62, top_at(None, -.4, s * W * .62) - .02), (-L * .98, s * W * .66, top_at(None, -.96, s * W * .6) - .02), (-L * 1.06, s * W * .72, ft)]
                out.append(tri_plate('fin', pts, M['paint'], .05, .015))
                out.append(tube(pts[0], (pts[2][0] - .005, pts[2][1], pts[2][2] + .01), .013, M['accent'], 6))
        out.append(top_band(c1 + .1, L * .92, -.02, .02, M['accent'], only=None, ny=2, lift=.012))
        if xt not in ('rocket', 'twin'):
            tzc = (lambda h: h[0].x if h else -L)(ms.front(0, yb + H * .55, -1))
            out.append(cyl('turbine', .17, .26, (tzc - .08, 0, yb + H * .55), M['gunmetal'], axis='X', verts=20, bev=.03))
            out.append(cyl('turbglow', .13, .28, (tzc - .09, 0, yb + H * .55), M['fire'], axis='X', verts=20))
    if aggr and boxy and kind != 'bus':
        for s in (-1, 1):
            out.append(cyl('stack', .07, .9, (c0 - .12, s * cw * .9, roofz - .1), M['chrome'], axis='Z', verts=16, bev=.01))
            out.append(cyl('stackglow', .05, .02, (c0 - .12, s * cw * .9, roofz + .36), M['fire'], axis='Z', verts=12))
    if boxy and T >= .3:
        for s in (-1, 1):
            hk = nose(s * wf * .5, fz + .12)
            if hk: out.append(rbox('towhook', .1, .06, .1, (hk + .04, s * wf * .5, fz + .12), M['accent'] if T >= .7 else M['caliper'], .02, 2))

    # ------------------------------------------------------------ junker dressing
    if T < .03:
        primer = mat('primer', (0.25, 0.26, 0.27), 0.0, 0.85); rust = mat('rust', (0.28, 0.1, 0.03), 0, .9)
        out.append(top_band(c1 + .15, L * .95, -W * .7, W * .7, primer, ny=6, lift=.006))
        out.append(side_band(-1, -.5, .45, yb + H * .15, yb + H * .95, primer, lift=.006, nz=5))
        for (u, s, z) in []:#, (.3, -1, .25), (-.78, -1, .5), (.72, 1, .5), (-.25, 1, .3), (.1, -1, .7), (.8, -1, .6)]:
            y = side_hit(u * L, yb + H * z, s)
            if y: out.append(sphere('rust', .09, (u * L, s * y, yb + H * z), rust, (1.3, .2, .9)))
        tape = mat('tape', (0.55, 0.56, 0.58), 0, .6)
        y = side_hit(.25 * L, yb + H * .6) or W
        out.append(rbox('tape1', .5, .03, .06, (L * .25, y, yb + H * .6), tape, .005, 1, rot=(.3, 0, 0)))
        out.append(rbox('tape2', .4, .03, .06, (L * .25, y, yb + H * .6), tape, .005, 1, rot=(-.3, 0, 0)))

    # ------------------------------------------------------------ per-car extras and upgrade options (shared code)
    sp2 = dict(sp); sp2.pop('bed', None)
    if base == 'q_taxi' and xt == 'taxi': sp2['xt'] = None
    if xt in ('cage', 'fins', 'hearse'): sp2['xt'] = None
    if xt == 'bin':
        sp2['xt'] = None
        e = c0 - .12; b0 = -L - .35; ln = e - b0; fl = top((c0 - .8) / L); bh = roofz - fl + .1
        if not base.startswith('dz_lct'): out.append(rbox('binbox', ln, W * 1.9, bh, ((b0 + e) / 2, 0, fl + bh / 2), M['green'], .1, 3))
        for k in range(6 if not base.startswith('dz_lct') else 0):
            out.append(rbox('rib', .07, W * 1.94, bh * .96, (b0 + .2 + k * (ln - .4) / 5, 0, fl + bh / 2), M['green'], .02, 1))
        for s in (-1, 1):
            out.append(rbox('binstripe', ln * .95, .03, .1, ((b0 + e) / 2, s * W * .97, fl + bh * .2), M['hazard'], .01, 1))
        out.append(rbox('hopper', .5, W * 1.7, bh * .6, (b0 - .15, 0, fl + bh * .35), M['gunmetal'], .06, 2, rot=(0, .25, 0)))
        out += G.lightbar_parts(C, M, M['amber'])
    if xt == 'cage':
        out.append(cyl('spare', wr * .9, .24, (-L - .1, 0, yb + H * .75), M['rubber'], axis='X', verts=28, bev=.05))
        out.append(cyl('sparehub', wr * .45, .26, (-L - .1, 0, yb + H * .75), M['rim'], axis='X', verts=20))
    if xt == 'hearse':
        curtain = mat('curtain', (0.16, 0.03, 0.2), 0, .85); ghost = mat('ghostglow', (.3, 1, .4), 0, .4, emit=(.25, 1, .35))
        xm = (c0 + c1) / 2
        for s_ in (-1, 1):
            out.append(side_band(s_, c0 + .12, xm - .25, belt + .07, roofz - .14, curtain, only=('glassX', 'glass'), lift=.012, nz=4))
            # chrome landau bar on the rear pillar
            y = side_hit(c0 + .05, (belt + roofz) / 2, s_) or cw
            out.append(rbox('landau', .55, .025, .05, (c0 + .02, s_ * (y + .012), (belt + roofz) / 2 + .02), M['chrome'], .012, 2, rot=(0, .55, 0)))
            out.append(side_band(s_, -L * .85, L * .85, yb + .04, yb + .065, ghost, only=None, lift=.014, nz=2))
        for s_ in (-1, 1):   # little lanterns on the rear roof corners
            lx = f0 + .1; lz = surf(lx, s_ * rw * .7)
            out.append(cyl('lantern', .05, .14, (lx, s_ * rw * .7, lz + .07), ghost, axis='Z', verts=8, bev=.008))
            out.append(cyl('lanterncap', .065, .03, (lx, s_ * rw * .7, lz + .155), M['trim'], axis='Z', verts=8))
    if xt == 'plow':   # Warhorse: armour the cargo box
        bx0 = -L + .15; bx1 = c0 - .25; zt = surf((bx0 + bx1) / 2) - .25
        for s_ in (-1, 1):
            y = side_hit((bx0 + bx1) / 2, (yb + zt) / 2, s_) or W
            out.append(rbox('boxarmor', bx1 - bx0, .07, zt - yb - .15, ((bx0 + bx1) / 2, s_ * (y + .04), (yb + zt) / 2 + .05), M['kitP'], .03, 2))
            out.append(rbox('boxtrim', bx1 - bx0 + .02, .075, .05, ((bx0 + bx1) / 2, s_ * (y + .045), zt - .08), M['hazard'], .01, 1))
            for i in range(9):
                for zz in (yb + .3, zt - .2):
                    out.append(cyl('rivet', .028, .03, (bx0 + .2 + i * (bx1 - bx0 - .4) / 8, s_ * (y + .09), zz), M['steel'], axis='Y', verts=8, bev=.008))
            for i in range(4):   # vision slits
                out.append(rbox('slit', .3, .02, .05, (bx0 + .5 + i * (bx1 - bx0 - 1) / 3, s_ * (y + .08), zt - .45), M['well'], .01, 1))
        out.append(rbox('roofarmor', bx1 - bx0, W * 1.8, .08, ((bx0 + bx1) / 2, 0, surf((bx0 + bx1) / 2) + .04), M['kitP'], .03, 2))
    nh = [ms.front(0, z, 1) for z in (yb + .15, yb + .35, yb + .55)]
    P['nose'] = max([h[0].x for h in nh if h] or [L])
    out += G.build_extras(sp2, P, M, C, wx, wr)
    opts = G.build_options(sp2, P, M, C, wx, wr)

    # ------------------------------------------------------------ driver (cars with a modelled cabin)
    seat = ms.bbox_of('seat', lambda i: ms.pc[i].y > .08 and ms.pc[i].x > (c0 + c1) / 2 - .35)
    seen = scitizia and seat is not None
    if seen:
        sx = seat[0].x + .2; sy = (seat[0].y + seat[1].y) / 2; hz = min(seat[1].z + .02, roofz - .2)
        suit = mat('suit', (0.75, 0.76, 0.78), 0, 0.6); helmet = mat('helmet', (0.92, 0.92, 0.94), 0.1, 0.25); visor = mat('visor', (0.01, 0.01, 0.015), 0.6, 0.1)
        out.append(rbox('torso', .2, .36, hz - seat[0].z - .3, (sx + .04, sy, (hz + seat[0].z) / 2 - .02), suit, .07, 3, rot=(0, -.2, 0)))
        out.append(rbox('shoulders', .2, .44, .13, (sx, sy, hz - .2), suit, .06, 3))
        out.append(sphere('helmet', .12, (sx + .03, sy, hz - .04), helmet, (1.08, 1, 1.05)))
        out.append(rbox('visor', .08, .19, .07, (sx + .11, sy, hz - .03), visor, .03, 2))
        for a in (-1, 1):
            out.append(tube((sx + .05, sy + a * .19, hz - .22), (sx + .42, sy + a * .13, hz - .3), .038, suit, 8))

    # ------------------------------------------------------------ decal patches
    dz0 = yb + H * .2; dz1 = yb + H * .88; dx0 = ta * L + .02; dx1 = tz_ * L - .02
    da = 4
    if dx1 - dx0 > .6:
        da = round((dx1 - dx0) / (dz1 - dz0), 3)
        for s, nm in ((1, 'decalL'), (-1, 'decalR')):
            def fn(u, v, s=s):
                h = ms.side(u, v, s)
                if not h or ms.pm[h[2]] in ('well',): return None
                return h[0] + Vector((0, s * .011, 0))
            us = lin(dx0, dx1, 26)
            grid_patch(nm, M[nm], us if s > 0 else us[::-1], lin(dz0, dz1, 9), fn)
    ha = 1
    if hood_ok:
        hx0 = c1 + .16; hx1 = L * .9; hy = W * .45
        if hx1 - hx0 > .4:
            ha = round((2 * hy) / (hx1 - hx0), 3)
            def fnh(u, v):
                h = ms.down(v, u)
                if not h or ms.pm[h[2]] not in PAINTED or h[1].z < .3: return None
                return h[0] + Vector((0, 0, .011))
            grid_patch('decalH', M['decalH'], lin(-hy, hy, 13), lin(hx0, hx1, 13), fnh)

    # ------------------------------------------------------------ assemble
    car = join([body] + [o for o in out if o], 'car_body')
    dk = DONOR.get(name) or DONOR.get(base)
    donor = load_donor_wheel(dk) if dk else None
    wsx = WHEEL_UP.get(name, WHEEL_UP.get(base, 1)); lift = (wsx - 1) * wr * .75 if donor else 0
    if donor and base in ('r_bus', 'r_limo'):
        cuts, rims = [], []
        for w in wl:
            R = w['r'] * wsx; zc = R - lift; y0 = w['yout'] + .06
            cuts.append(cyl('archcut', R + .07, .7, (w['x'], w['side'] * (y0 - .35 + .1), zc), M['well'], verts=40))
            rims.append(cyl('archwell', R + .06, .5, (w['x'], w['side'] * (y0 - .25 - .02), zc), M['well'], verts=40))
            # a proper fender: a thick body-coloured flare, a chrome lip, and a mud flap behind the tyre
            rims.append(G.arch_flare(w['x'], zc, R + .13, w['side'] * (y0 - .02), w['side'], M['paint'], rr=.1))
            rims.append(G.arch_flare(w['x'], zc, R + .03, w['side'] * (y0 + .03), w['side'], M['chrome'], rr=.025))
            rims.append(rbox('mudflap', .04, .32, R * .9, (w['x'] - R - .16, w['side'] * (y0 - .12), R * .55 - lift + .02), M['rubber'], .01, 1))
        cut = join(cuts, 'archcuts')
        bo = car.modifiers.new('arch', 'BOOLEAN'); bo.operation = 'DIFFERENCE'; bo.object = cut; bo.solver = 'EXACT'
        apply_mods(car); bpy.data.objects.remove(cut)
        # the inner wheel tub: keep only the part inside the body, as a dark well behind the tyre
        for r_ in rims: r_.name = 'archpart'
    for i, x in enumerate(axles):
        for w in [w for w in wl if round(w['x'], 2) == x]:
            ob = w['ob']
            if donor:
                d, r0, w0, side0 = donor
                me = d.data.copy()
                ws = wsx; k = w['r'] * ws / r0
                ob.location.z = w['r'] * ws; ob.location.y += w['side'] * (.06 * (ws - 1) / .5)
                me.transform(Matrix.Diagonal((k, max(k, w['w'] / w0 * .9) if w['w'] > w0 * k else k, k, 1)))
                if side0 != w['side']: me.transform(Matrix.Rotation(math.pi, 4, 'Z'))
                old = ob.data; ob.data = me; bpy.data.meshes.remove(old)
            else:
                remap_wheel(ob, M)
            ob.name = f'wheel_{i}_{"L" if w["side"] > 0 else "R"}'
    if donor: bpy.data.objects.remove(donor[0])
    hoodA = (hood_x, 0, hh[0].z) if hood_ok else ((c1 + f1) / 2, 0, roofz)
    if deck_len > .7:
        dxa = (c0 - L) / 2; deckA = (dxa, 0, top(dxa / L))
    else:
        deckA = (f0 + .25, 0, top((f0 + .25) / L))
    rx_ = (lambda h: h[0].x if h else -L)(ms.front(0, yb + .25, -1))
    if GUN_ON_HOOD: gunA = hoodA
    if GUN_ON_DECK: gunA = deckA
    A = dict(A_roof=gunA, A_hood=hoodA, A_deck=deckA, A_front=(L, 0, fz + .14), A_rear=(rx_, 0, yb + .22),
             A_sideL=(0, W, yb + H * .45), A_sideR=(0, -W, yb + H * .45))
    for k, v in A.items(): G.anchor(k, v)
    if lift:   # raise the body so the bigger wheels sit under the arches
        for o in bpy.data.objects:
            if not o.name.startswith('wheel_'): o.location.z += lift
    meta = dict(base=base, kind=kind, tier=T, acc=st['acc'], glass=st['glass'], seen=bool(seen), L=round(L, 3), W=round(W, 3), yb=round(yb, 3), H=round(H, 3),
                wr=round(wr, 3), ww=round(tw, 3), roofw=round(rw, 3), gx=round((f0 + f1) / 2, 3), gz=round(roofz, 3), da=da, ha=ha, xt=xt or '',
                fit=dict(roof_height=round(roofz, 2), cabin_length=round(c1 - c0, 2), cabin_width=round(2 * cw, 2), wheel_diameter=round(2 * wr, 2),
                         wheelbase=round(axles[0] - axles[-1], 2), length=round(2 * L, 2), width=round(2 * W, 2)))
    car['meta'] = json.dumps(meta)
    bpy.ops.export_scene.gltf(filepath=out_path, export_format='GLB', export_apply=True, export_yup=True, export_extras=True)
    return meta


if __name__ == '__main__':
    argv = sys.argv[sys.argv.index('--') + 1:]
    print('META', json.dumps(build_car(json.loads(argv[0]), argv[1])))
