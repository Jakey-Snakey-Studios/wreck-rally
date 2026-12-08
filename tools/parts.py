"""Bolt-on weapons and upgrades for Wreck Rally, modelled in Blender.
Every part is exported as its own .glb, origin at its mounting point,
pointing forward along +X (Blender), sized for a ~4.6 unit long car."""
import bpy, bmesh, math, sys, os
from mathutils import Vector
sys.path.insert(0, os.path.dirname(__file__))
from cargen_v1 import reset, MATS, mat, srgb, rbox, cyl, join, smooth, new_obj, apply_mods

def M():
    return dict(
        gun=mat('gunmetal', (0.1, 0.105, 0.115), 0.85, 0.32),
        dark=mat('trim', (0.035, 0.037, 0.042), 0.2, 0.55),
        steel=mat('steel', (0.42, 0.44, 0.47), 0.9, 0.38),
        chrome=mat('chrome', (0.9, 0.91, 0.93), 1.0, 0.12),
        brass=mat('brass', (0.8, 0.55, 0.18), 1.0, 0.3),
        olive=mat('olive', (0.16, 0.19, 0.09), 0.2, 0.6),
        hazard=mat('hazard', (1.0, 0.62, 0.02), 0.1, 0.45),
        red=mat('rocketred', (0.75, 0.04, 0.02), 0.1, 0.4),
        white=mat('white', (0.85, 0.86, 0.88), 0.1, 0.4),
        cyan=mat('glowcyan', (0.1, 0.9, 1.0), 0, 0.2, emit=(0.1, 0.85, 1.0)),
        pink=mat('glowpink', (1.0, 0.2, 0.6), 0, 0.2, emit=(1.0, 0.15, 0.55)),
        blue=mat('nosblue', (0.04, 0.22, 0.75), 0.4, 0.25),
        plate=mat('armor', (0.28, 0.3, 0.33), 0.75, 0.5),
        well=mat('well', (0.01, 0.01, 0.012), 0, 0.9),
        orange=mat('glowfire', (1, 0.4, 0.05), 0, 0.3, emit=(1, 0.35, 0.02)),
    )

def ring_base(m, r=.28):
    p = [cyl('ring', r, .07, (0, 0, .035), m['dark'], axis='Z', verts=32, bev=.02),
         cyl('ring2', r * .8, .1, (0, 0, .11), m['gun'], axis='Z', verts=32, bev=.02)]
    for k in range(8):
        a = 2 * math.pi * k / 8
        p.append(cyl('bolt', .022, .03, (math.cos(a) * r * .9, math.sin(a) * r * .9, .075), m['steel'], axis='Z', verts=6))
    return p

def barrel(m, length, r, z, y=0, x0=.15, jacket=True, brake=True, mat_=None):
    p = [cyl('barrel', r, length, (x0 + length / 2, y, z), mat_ or m['gun'], axis='X', verts=16, bev=.008)]
    if jacket:
        p.append(cyl('jacket', r * 1.7, length * .45, (x0 + length * .25, y, z), m['gun'], axis='X', verts=16, bev=.01))
        for k in range(5):
            p.append(cyl('hole', r * .45, .02, (x0 + length * (.08 + k * .08), y, z + r * 1.62), m['well'], axis='Z', verts=8))
    if brake:
        p.append(cyl('brake', r * 1.55, length * .12, (x0 + length * .97, y, z), m['steel'], axis='X', verts=8, bev=.01))
        p.append(cyl('bore', r * .7, length * .13, (x0 + length * .975, y, z), m['well'], axis='X', verts=12))
    return p

def ammo_box(m, x, y, z, s=1):
    p = [rbox('ammo', .26 * s, .16 * s, .2 * s, (x, y, z), m['olive'], .02, 2),
         rbox('lid', .27 * s, .17 * s, .03 * s, (x, y, z + .1 * s), m['olive'], .01, 1),
         rbox('latch', .05, .02, .05, (x, y + .085 * s, z + .04), m['steel'], .005, 1)]
    # belt of brass rounds arcing into the gun
    for k in range(6):
        t = k / 5
        p.append(cyl('round', .018, .07, (x + .05 + t * .12, y - .08 - t * .02 * 0, z + .1 + math.sin(t * math.pi) * .1), m['brass'], axis='Y', verts=8))
    return p

def gun_mg(m, twin=False):
    p = ring_base(m)
    p.append(rbox('yoke', .22, .26, .16, (0, 0, .22), m['gun'], .03, 2))
    p.append(rbox('recv', .46, .17, .17, (.05, 0, .36), m['gun'], .035, 3))
    p.append(rbox('cover', .3, .13, .05, (.04, 0, .46), m['steel'], .02, 2))
    p.append(rbox('grip', .08, .06, .16, (-.22, 0, .3), m['dark'], .02, 2, rot=(0, .3, 0)))
    p.append(rbox('sight', .06, .03, .08, (.2, 0, .48), m['steel'], .01, 1))
    for y in ((-.1, .1) if twin else (0,)):
        p += barrel(m, .75, .03, .36, y, x0=.27)
    p += ammo_box(m, -.05, .2 if not twin else .28, .3, .9)
    if twin: p += ammo_box(m, -.05, -.28, .3, .9)
    p.append(rbox('shield', .04, .5 if twin else .4, .26, (.34, 0, .33), m['plate'], .015, 2))
    return p

def gun_hmg(m):
    p = ring_base(m, .32)
    p.append(rbox('yoke', .26, .32, .2, (0, 0, .24), m['gun'], .03, 2))
    p.append(rbox('recv', .6, .24, .22, (.02, 0, .42), m['gun'], .04, 3))
    p.append(cyl('spring', .05, .5, (.3, 0, .55), m['steel'], axis='X', verts=12, bev=.01))
    p += barrel(m, 1.0, .05, .42, 0, x0=.3, jacket=True)
    p.append(rbox('shield', .05, .62, .36, (.36, 0, .38), m['plate'], .02, 2))
    for k in range(4):
        p.append(cyl('rivet', .02, .02, (.39, (k - 1.5) * .14, .5), m['steel'], axis='X', verts=8))
    p += ammo_box(m, -.08, .26, .33, 1.1)
    return p

def gun_mini(m):
    p = ring_base(m, .3)
    p.append(rbox('yoke', .24, .3, .18, (0, 0, .23), m['gun'], .03, 2))
    p.append(cyl('motor', .13, .32, (-.08, 0, .4), m['gun'], axis='X', verts=24, bev=.02))
    p.append(cyl('rear', .1, .08, (-.26, 0, .4), m['steel'], axis='X', verts=24, bev=.01))
    for k in range(6):
        a = 2 * math.pi * k / 6
        p.append(cyl('bar', .026, .8, (.48, math.cos(a) * .065, .4 + math.sin(a) * .065), m['gun'], axis='X', verts=10))
    for x in (.18, .52, .84):
        p.append(cyl('clamp', .11, .04, (x, 0, .4), m['steel'], axis='X', verts=24, bev=.01))
    p.append(cyl('hub', .05, .84, (.48, 0, .4), m['dark'], axis='X', verts=12))
    # big drum magazine
    p.append(cyl('drum', .2, .16, (-.1, .28, .32), m['olive'], axis='Y', verts=28, bev=.03))
    p.append(cyl('drumcap', .08, .18, (-.1, .28, .32), m['steel'], axis='Y', verts=16, bev=.01))
    for k in range(7):
        t = k / 6
        p.append(cyl('round', .018, .07, (-.05 + t * .08, .2 - t * .12, .42 + math.sin(t * math.pi) * .05), m['brass'], axis='Y', verts=8))
    return p

def gun_shred(m):
    p = ring_base(m)
    p.append(rbox('yoke', .22, .28, .16, (0, 0, .22), m['gun'], .03, 2))
    p.append(rbox('recv', .44, .26, .2, (.02, 0, .38), m['gun'], .04, 3))
    for y in (-.065, .065):
        p.append(cyl('bbl', .055, .55, (.5, y, .4), m['gun'], axis='X', verts=16, bev=.01))
        p.append(cyl('bore', .038, .56, (.5, y, .4), m['well'], axis='X', verts=14))
    p.append(rbox('pump', .22, .2, .07, (.4, 0, .32), m['dark'], .02, 2))
    p.append(cyl('drum', .17, .14, (-.02, 0, .23), m['hazard'], axis='Z', verts=24, bev=.03))
    for k in range(10):
        a = 2 * math.pi * k / 10
        p.append(cyl('shell', .022, .05, (-.02 + math.cos(a) * .12, math.sin(a) * .12, .31), m['red'], axis='Z', verts=8))
    return p

def gun_laser(m, beam=False):
    g = m['pink'] if beam else m['cyan']
    p = ring_base(m)
    p.append(rbox('yoke', .22, .26, .14, (0, 0, .21), m['dark'], .03, 2))
    L = .9 if beam else .75
    p.append(cyl('body', .11 if beam else .09, L, (.2 + L / 2 - .2, 0, .38), m['white'], axis='X', verts=24, bev=.03))
    for k in range(4 if beam else 3):
        x = .12 + k * .16
        p.append(cyl('coil', (.135 if beam else .115), .045, (x, 0, .38), g, axis='X', verts=24, bev=.01))
    p.append(cyl('nozzle', .06, .2, (.2 + L - .15, 0, .38), m['dark'], axis='X', verts=20, r2=.08 if beam else .05))
    p.append(cyl('lens', .045, .03, (.2 + L - .04, 0, .38), g, axis='X', verts=20))
    p.append(rbox('cell', .3, .14, .16, (-.12, 0, .33), m['dark'], .03, 2))
    p.append(rbox('cellglow', .2, .145, .03, (-.12, 0, .33), g, .01, 1))
    if beam:
        for a in (0, 2.1, 4.2):
            p.append(rbox('prong', .3, .03, .03, (.2 + L - .02, math.cos(a) * .12, .38 + math.sin(a) * .12), m['steel'], .01, 1))
        p.append(cyl('dish', .18, .04, (.2 + L - .2, 0, .38), m['steel'], axis='X', verts=24, bev=.01))
    return p

def rockets(m):
    # pod mounted on its own base, 2x3 tubes with red-nosed rockets showing
    p = [rbox('mount', .3, .1, .14, (0, 0, .07), m['dark'], .02, 2)]
    p.append(rbox('pod', .7, .34, .26, (.02, 0, .3), m['olive'], .05, 3))
    p.append(rbox('band', .06, .36, .28, (-.15, 0, .3), m['hazard'], .02, 2))
    p.append(rbox('band2', .06, .36, .28, (.2, 0, .3), m['hazard'], .02, 2))
    for i in range(3):
        for j in range(2):
            y, z = (i - 1) * .105, .25 + j * .105
            p.append(cyl('tube', .045, .05, (.37, y, z), m['well'], axis='X', verts=16))
            p.append(cyl('nose', .035, .1, (.39, y, z), m['red'], axis='X', verts=16, r2=.004))
    return p

def mines(m):
    p = [rbox('rack', .3, .7, .05, (0, 0, .03), m['dark'], .015, 1)]
    for k in range(3):
        y = (k - 1) * .22
        p.append(cyl('mine', .1, .07, (0, y, .1), m['hazard'], axis='Z', verts=24, bev=.02))
        p.append(cyl('mtop', .06, .03, (0, y, .145), m['dark'], axis='Z', verts=16, bev=.008))
        p.append(cyl('led', .015, .02, (0, y, .165), m['orange'], axis='Z', verts=8))
        for a in range(4):
            aa = a * math.pi / 2 + .4
            p.append(rbox('stripe', .03, .05, .072, (math.cos(aa) * .09, y + math.sin(aa) * .09, .1), m['dark'], 0, 1, rot=(0, 0, aa)))
    return p

def turbo(m):
    p = []
    for y in (-.14, .14):
        p.append(cyl('bottle', .1, .6, (0, y, .12), m['blue'], axis='X', verts=24, bev=.06, segs=4))
        p.append(cyl('valve', .04, .1, (.33, y, .12), m['chrome'], axis='X', verts=12, bev=.01))
        p.append(cyl('knob', .05, .03, (.39, y, .12), m['red'], axis='X', verts=12, bev=.01))
        p.append(rbox('label', .22, .004, .08, (0, y + (.1 if y > 0 else -.1), .12), m['white'], 0, 1))
    for x in (-.15, .15):
        p.append(rbox('strap', .04, .48, .24, (x, 0, .12), m['steel'], .02, 2))
    p.append(cyl('line', .015, .5, (.36, 0, .18), m['chrome'], axis='Y', verts=8))
    return p

def blower(m):
    # supercharger through the hood: blower case, belt, butterfly scoop
    p = [rbox('base', .5, .4, .08, (0, 0, .04), m['chrome'], .02, 2),
         rbox('case', .44, .34, .22, (0, 0, .19), m['chrome'], .06, 3)]
    for k in range(6):
        p.append(rbox('fin', .44, .012, .04, (0, (k - 2.5) * .055, .31), m['steel'], .005, 1))
    p.append(rbox('scoop', .32, .3, .14, (.02, 0, .4), m['dark'], .04, 3, rot=(0, -.08, 0)))
    p.append(rbox('mouth', .03, .26, .1, (.18, 0, .41), m['well'], .01, 1))
    p.append(cyl('pulley', .09, .05, (.24, .12, .17), m['steel'], axis='X', verts=20, bev=.01))
    p.append(rbox('belt', .05, .05, .2, (.25, .12, .08), m['dark'], .01, 1))
    return p

def scoop(m):
    return [rbox('scoop', .6, .4, .12, (0, 0, .06), m['dark'], .05, 3, rot=(0, -.06, 0)),
            rbox('mouth', .03, .3, .07, (.3, 0, .08), m['well'], .01, 1)]

def cage(m, L=1.6, W=1.2, H=.32):
    # roll cage hoops over the roof
    p = []
    def tube(a, b, r=.03):
        a, b = Vector(a), Vector(b); d = b - a
        c = cyl('tube', r, d.length, ((a + b) / 2)[:], m['steel'], axis='Z', verts=10)
        c.rotation_mode = 'QUATERNION'; c.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d)
        p.append(c)
    for x in (-L / 2, L / 2):
        tube((x, -W / 2, 0), (x, -W / 2 * .85, H)); tube((x, W / 2, 0), (x, W / 2 * .85, H))
        tube((x, -W / 2 * .85, H), (x, W / 2 * .85, H))
    for y in (-W / 2 * .85, W / 2 * .85):
        tube((-L / 2, y, H), (L / 2, y, H))
    tube((-L / 2, -W / 2 * .85, H), (L / 2, W / 2 * .85, H))
    return p

def armor_plate(m, L=1.6, H=.34):
    p = [rbox('plate', L, .05, H, (0, 0, 0), m['plate'], .025, 2)]
    p.append(rbox('edge', L * 1.01, .055, .035, (0, 0, H / 2 - .02), m['hazard'], .01, 1))
    for i in range(7):
        for z in (-H * .3, H * .22):
            p.append(cyl('rivet', .022, .025, ((i - 3) * L / 7.5, .03, z), m['steel'], axis='Y', verts=8, bev=.008))
    return p

def ram(m, W=2.0):
    p = []
    for k in range(5):
        y = (k - 2) * W / 5.5
        p.append(rbox('tooth', .3, .14, .1, (.1, y, 0), m['plate'], .02, 2, rot=(0, 0, 0)))
        cone = cyl('spike', .055, .2, (.33, y, 0), m['steel'], axis='X', verts=10, r2=.002)
        p.append(cone)
    p.append(rbox('bar', .12, W, .2, (0, 0, 0), m['plate'], .03, 2))
    p.append(rbox('stripe', .125, W * .98, .05, (0, 0, .05), m['hazard'], .01, 1))
    return p

def hub_spike(m):
    return [cyl('hubspike', .07, .28, (0, .14, 0), m['steel'], axis='Y', verts=12, r2=.004, bev=0),
            cyl('collar', .1, .06, (0, .02, 0), m['chrome'], axis='Y', verts=16, bev=.015)]

def side_pipes(m, L=1.6):
    p = [cyl('pipe', .07, L, (0, 0, 0), m['chrome'], axis='X', verts=20, bev=.01)]
    p.append(cyl('tip', .08, .12, (-L / 2 - .02, 0, 0), m['chrome'], axis='X', verts=20, bev=.01))
    p.append(cyl('tipin', .055, .13, (-L / 2 - .03, 0, 0), m['well'], axis='X', verts=16))
    p.append(rbox('heat', L * .5, .02, .1, (0, .07, .01), m['steel'], .01, 1))
    for k in range(4):
        p.append(rbox('hole', .05, .025, .03, ((k - 1.5) * L * .1, .075, .02), m['well'], .005, 1))
    return p

PARTS = dict(
    gun_mg=lambda m: gun_mg(m), gun_mg2=lambda m: gun_mg(m, True), gun_hmg=gun_hmg, gun_mini=gun_mini,
    gun_shred=gun_shred, gun_laser=lambda m: gun_laser(m), gun_beam=lambda m: gun_laser(m, True),
    rockets=rockets, mines=mines, turbo=turbo, blower=blower, scoop=scoop, cage=cage,
    armor_plate=armor_plate, ram=ram, hub_spike=hub_spike, side_pipes=side_pipes,
)

if __name__ == '__main__':
    out = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else 'parts'
    os.makedirs(out, exist_ok=True)
    only = sys.argv[sys.argv.index('--') + 2:] if '--' in sys.argv else []
    for name, fn in PARTS.items():
        if only and name not in only: continue
        reset(); MATS.clear(); m = M()
        ob = join(fn(m), name)
        bpy.ops.export_scene.gltf(filepath=f'{out}/{name}.glb', export_format='GLB', export_apply=True, export_yup=True)
        print('built', name)
