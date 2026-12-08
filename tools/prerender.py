# Death Rally style pre-renders: one finished picture per car and upgrade stage, for the menus (angled)
# and for the races (straight down). Usage: python3 prerender.py <car> <stage 0|1|2> <out_dir> [samples]
import bpy, sys, math, mathutils
car, stage, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
SAMPLES = int(sys.argv[4]) if len(sys.argv) > 4 else 64
SPIN = int(sys.argv[5]) if len(sys.argv) > 5 else 0
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=f'/home/claude/kd/cars/car_{car}.glb')
objs = {o.name: o for o in bpy.data.objects}
A = {n: o.matrix_world.translation.copy() for n, o in objs.items() if n.startswith('A_')}

def part(name, loc, rot=0, scale=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f'/tmp/parts/{name}.glb')
    new = [o for o in bpy.data.objects if o not in before]
    root = [o for o in new if o.parent is None]
    for o in root:
        o.location = loc; o.rotation_euler = (0, 0, rot); o.scale = (scale, scale, scale)
    return new

# stage 0 stock, 1 mid, 2 maxed
show = set()
if stage >= 1: show |= {'opt_armorL', 'opt_armorR', 'opt_scoop'}
if stage >= 2: show |= {'opt_pipeL', 'opt_pipeR', 'opt_wing'}
for n, o in objs.items():
    if n.startswith('opt_') or n.startswith('decal'):
        o.hide_render = n not in show
TK = [1.0, 1.15, 1.32][stage]
lift = [0, .05, .12][stage]
body = [o for n, o in objs.items() if o.type == 'MESH' and not n.startswith('wheel_')]
for o in body: o.location.z += lift
for n, o in objs.items():
    if n.startswith('wheel_'):
        o.scale = (o.scale[0] * TK, o.scale[1] * (1 + (TK - 1) * .6), o.scale[2] * TK)
        o.location.z = o.location.z * TK
hood = A.get('A_hood', mathutils.Vector((1.6, 0, 1))) + mathutils.Vector((0, 0, lift))
roof = A.get('A_roof', mathutils.Vector((-.4, 0, 1.5))) + mathutils.Vector((0, 0, lift))
rear = A.get('A_rear', mathutils.Vector((-2.5, 0, .5))) + mathutils.Vector((0, 0, lift))
front = A.get('A_front', mathutils.Vector((2.5, 0, .45))) + mathutils.Vector((0, 0, lift))
# sleek twin guns that rise out of the hood or the front fenders, using Scrap Dome's Quaternius weapon parts.
# Each car gets its own gun family and mount, so the grid is mixed; stage 2 swaps in the heavier gun of that family.
W = max(abs(o.dimensions.y) for n, o in objs.items() if n == 'car_body') / 2
BL = objs['car_body'].dimensions.x
KS = max(.62, min(1.0, BL / 4.6))     # small cars get smaller add-ons
QH = {'gat': ['Body_SMG_1', 'Barrel_Single'], 'mini': ['Body_AR_1', 'Barrel_AR_1'], 'hmg': ['Body_Grenade_1', 'Barrel_Grenade_1'],
      'shred': ['Body_AR_5', 'Barrel_AR_3'], 'laser': ['Body_SMG_2', 'Barrel_Single', 'Sight_1'],
      'beam': ['Body_Sniper_1', 'Body_Front_Sniper_1', 'Barrel_Sniper_1'], 'rail': ['Body_Sniper_3', 'Body_Front_Sniper_3', 'Barrel_Sniper_2', 'Scope_2'],
      'tesla': ['Body_Pistol_1', 'Barrel_Pistol_1', 'Cylinder_Pistol_1']}
FAM = [('gat', 'shred'), ('laser', 'rail'), ('mini', 'hmg'), ('tesla', 'beam'), ('gat', 'mini'), ('laser', 'beam')]
ACC = [(1, .45, .05), (.05, .75, 1), (1, .12, .1), (.45, 1, .2), (1, .8, .1), (.75, .3, 1)]
import glob, os
CARS = sorted(os.path.basename(f)[4:-4] for f in glob.glob('/home/claude/kd/cars/car_*.glb'))
ci = CARS.index(car) if car in CARS else 0
fam = FAM[ci % len(FAM)]; gtype = fam[1] if stage >= 2 else fam[0]
mount = 'fender' if ci % 2 == 0 else 'hood'
acc = ACC[(ci * 7) % len(ACC)]
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
def surf(x, y):
    hit, loc, *_ = sc.ray_cast(dg, mathutils.Vector((x, y, 20)), mathutils.Vector((0, 0, -1)))
    return loc.z if hit else hood.z
def gun(names, x, y, glen):
    before = set(bpy.data.objects); 
    for n in names: bpy.ops.import_scene.gltf(filepath=f'/tmp/parts/q/{n}.gltf')
    new = [o for o in bpy.data.objects if o not in before]
    e = bpy.data.objects.new('gun', None); bpy.context.collection.objects.link(e)
    for o in new:
        if o.parent is None: o.parent = e
        if o.type == 'MESH':
            for i, m in enumerate(o.data.materials):
                if not m: continue
                k = m.name.split('.')[0]; nm = m.copy(); nm.name = 'gunM'; o.data.materials[i] = nm
                bs = nm.node_tree.nodes.get('Principled BSDF')
                if not bs: continue
                col = {'Black': (.03, .035, .04), 'Grey': (.18, .19, .2), 'White': (.5, .52, .55), 'LightGrey': (.5, .52, .55)}.get(k, acc)
                bs.inputs['Base Color'].default_value = (*col, 1); bs.inputs['Metallic'].default_value = .5 if col == acc else .85
                bs.inputs['Roughness'].default_value = .3 if col == acc else .26
                if col == acc: bs.inputs['Emission Color'].default_value = (*acc, 1); bs.inputs['Emission Strength'].default_value = .6
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ mathutils.Vector(c) for o in new if o.type == 'MESH' for c in o.bound_box]
    lo = [min(p[i] for p in pts) for i in range(3)]; hi = [max(p[i] for p in pts) for i in range(3)]
    k = glen / max(.001, hi[0] - lo[0]); e.scale = (k, k, k)
    # muzzle at x, the gun's upper half above the paint, the rest sunk into the body
    zt = max(surf(x - glen * f, y) for f in (.15, .3, .45)); h = (hi[2] - lo[2]) * k
    e.location = (x - hi[0] * k, y - (lo[1] + hi[1]) / 2 * k, zt - lo[2] * k - h * .6)
    return x
glen = BL * (.27 + .03 * stage) * (1.12 if gtype in ('rail', 'beam') else 1)
gy = W * (.64 if mount == 'fender' else .3)
mx = front.x - glen * (.12 if mount == 'fender' else .2)
for sd in (-1, 1): gun(QH[gtype], mx, sd * gy, glen)
if stage >= 1 and BL > 3.9:
    part('p_rockets', roof + mathutils.Vector((-.15, .4 * KS, 0)), 0, .36 * KS)
    part('p_rockets', roof + mathutils.Vector((-.15, -.4 * KS, 0)), 0, .36 * KS)
if stage >= 2:

    if BL > 3.9: part('p_ram', front + mathutils.Vector((.05, 0, 0)), 0, W * .75 * KS)
    part('p_turbo', rear + mathutils.Vector((-.05, 0, .1)), math.pi, .7 * KS)

# paint and finish
for m in bpy.data.materials:
    if not m.use_nodes: continue
    b = m.node_tree.nodes.get('Principled BSDF')
    if not b: continue
    n = m.name.split('.')[0]
    if n in ('paint', 'paintT') or n.startswith('stripe'):
        b.inputs['Base Color'].default_value = (0.72, 0.72, 0.72, 1)
        b.inputs['Metallic'].default_value = .35; b.inputs['Roughness'].default_value = .28
        b.inputs['Coat Weight'].default_value = .8
    if n == 'kitP':
        b.inputs['Base Color'].default_value = (0.09, 0.1, 0.11, 1); b.inputs['Metallic'].default_value = .7; b.inputs['Roughness'].default_value = .35
    if n.startswith('glass'):
        b.inputs['Base Color'].default_value = (.02, .04, .07, 1); b.inputs['Roughness'].default_value = .05; b.inputs['Metallic'].default_value = .6
        b.inputs['Alpha'].default_value = 1

# render setup: Cycles, transparent background so the game can put the car on any floor
sc.render.engine = 'CYCLES'; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'
sc.render.film_transparent = True; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
world = bpy.data.worlds.new('w'); sc.world = world; world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (.16, .18, .22, 1); world.node_tree.nodes['Background'].inputs[1].default_value = .7
def light(name, loc, energy, size, col=(1, 1, 1)):
    d = bpy.data.lights.new(name, 'AREA'); d.energy = energy; d.size = size; d.color = col
    o = bpy.data.objects.new(name, d); bpy.context.collection.objects.link(o); o.location = loc
    o.rotation_euler = (mathutils.Vector((0, 0, 0)) - mathutils.Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
light('key', (3, 4, 7), 2200, 5); light('fill', (-5, -3, 3), 500, 6, (.7, .8, 1)); light('rim', (-6, 4, 2.5), 900, 3, (1, .85, .75))
cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); bpy.context.collection.objects.link(cam); sc.camera = cam

def aim(target):
    cam.rotation_euler = (mathutils.Vector(target) - cam.location).to_track_quat('-Z', 'Y').to_euler()

# frame sizes from the body, so every stage of a car lines up
bd = objs['car_body'].dimensions
LEN, WID = bd.x + 1.6, max(bd.y, 2.0) + 1.4
PPM = 100
import json, os
def shots(tag):
    # menu picture: three-quarter view from the front left, distance scaled to the car
    k = max(1.0, bd.x / 5.12)
    cam_d.type = 'PERSP'; cam_d.lens = 50
    cam.location = (8.6 * k, 6.9 * k, 4.6 * k); aim((0, 0, .5 * k))
    sc.render.resolution_x, sc.render.resolution_y = 960, 576
    sc.render.filepath = f'{out}/{car}_s{stage}_menu{tag}.png'; bpy.ops.render.render(write_still=True)
    # race sprite: straight down, orthographic, car facing right
    cam_d.type = 'ORTHO'; cam_d.ortho_scale = LEN
    cam.location = (0, 0, 30); cam.rotation_euler = (0, 0, 0)
    sc.render.resolution_x, sc.render.resolution_y = int(round(LEN * PPM / 2)) * 2, int(round(WID * PPM / 2)) * 2
    sc.render.filepath = f'{out}/{car}_s{stage}_top{tag}.png'; bpy.ops.render.render(write_still=True)
def spin(tag):
    k = max(1.0, bd.x / 5.12); r = math.hypot(8.6, 6.9) * k; a0 = math.atan2(6.9, 8.6)
    cam_d.type = 'PERSP'; cam_d.lens = 60
    sc.render.resolution_x, sc.render.resolution_y = 640, 384
    for i in range(SPIN):
        a = a0 + i * 2 * math.pi / SPIN
        cam.location = (r * math.cos(a), r * math.sin(a), 4.6 * k); aim((0, 0, .5 * k))
        sc.render.filepath = f'{out}/{car}_s{stage}_spin{i:02d}{tag}.png'; bpy.ops.render.render(write_still=True)
if SPIN:
    sc.view_settings.exposure = .45; sc.view_settings.look = 'AgX - Base Contrast'
    spin('')
else:
    shots('')

# paint mask: paint glows white, everything else black
sc.cycles.samples = 8; sc.cycles.use_denoising = False; sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'; sc.view_settings.exposure = 0
world.node_tree.nodes['Background'].inputs[1].default_value = 0
for m in bpy.data.materials:
    if not m.use_nodes: continue
    nt = m.node_tree; outn = [x for x in nt.nodes if x.type == 'OUTPUT_MATERIAL']
    if not outn: continue
    n = m.name.split('.')[0]; isp = n in ('paint', 'paintT') or n.startswith('stripe')
    e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (1, 1, 1, 1) if isp else (0, 0, 0, 1); e.inputs[1].default_value = 1
    nt.links.new(e.outputs[0], outn[0].inputs[0])
for o in bpy.data.objects:
    if o.type == 'LIGHT': o.hide_render = True
spin('_m') if SPIN else shots('_m')
wh = [[round(o.location.x * 10, 2), round(o.location.y * 10, 2)] for n, o in objs.items() if n.startswith('wheel_')]
r0 = max((o.dimensions.z for n, o in objs.items() if n.startswith('wheel_')), default=.68) / 2
if not SPIN: json.dump({'len': LEN, 'wid': WID, 'ppm': PPM, 'wheels': wh, 'wr': round(r0 * 10, 2), 'gx': round(mx * 10, 2), 'gy': round(gy * 10, 2), 'gun': gtype}, open(f'{out}/{car}_s{stage}.json', 'w'))
print('DONE', car, stage)
