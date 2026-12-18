# Prepares Wreck Rally web assets for the R36S port: downsized PNGs, OGG sounds, car stats JSON.
import json, re, os, subprocess, sys
from PIL import Image
SRC = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT + '/cars', exist_ok=True); os.makedirs(OUT + '/tex', exist_ok=True)
os.makedirs(OUT + '/fx', exist_ok=True); os.makedirs(OUT + '/sfx', exist_ok=True); os.makedirs(OUT + '/music', exist_ok=True)
s = open(SRC + '/index.html', encoding='utf-8').read()

def js_array(name):
    i = s.find('const %s=[' % name); a = s.find('[', i); d = 0
    for k in range(a, len(s)):
        if s[k] == '[': d += 1
        elif s[k] == ']':
            d -= 1
            if d == 0: return s[a:k + 1]

def js_objs(txt):  # loose JS object literal list -> dicts of simple fields
    out = []
    for m in re.finditer(r"\{name:(['\"])(.*?)\1(.*?)\}(?=,\s*\n|\s*\n?\])", txt, re.S):
        d = {'name': m.group(2)}
        for f in re.finditer(r"(\w+):(-?[\d.]+|'[^']*'|\"[^\"]*\"|\[\[.*?\]\]|\[[^\[\]]*\])", m.group(3)):
            k, v = f.group(1), f.group(2)
            try: d[k] = json.loads(v.replace("'", '"'))
            except Exception:
                try: d[k] = float(v)
                except ValueError: d[k] = v.strip("'\"")
        out.append(d)
    return out

cars = js_objs(js_array('CARS')); tracks = js_objs(js_array('TRACKS'))
i = s.find('const TH={'); th = {}
for m in re.finditer(r"\n (\w+):\{(.*?)\}(?=,?\n)", s[i:s.find('};', i) + 2]):
    d = {}
    for f in re.finditer(r"(\w+):('[^']*'|\[[^\]]*\]|[\d.]+)", m.group(2)):
        d[f.group(1)] = json.loads(f.group(2).replace("'", '"'))
    th[m.group(1)] = d

# Cars: the web game's drTinted(): base render, paint colour multiplied in plus a 22% screen of the colour,
# kept only where the paint mask is; the top view also gets the game's dark outline. Then scaled to 3 px per unit.
import numpy as np
def tinted(slug, view, col):
    b = Image.open('%s/dr/%s_s0_%s.webp' % (SRC, slug, view)).convert('RGBA')
    m = Image.open('%s/dr/%s_s0_%s_p.webp' % (SRC, slug, view)).convert('RGBA')
    B = np.asarray(b).astype(np.float32) / 255; M = np.asarray(m).astype(np.float32)[..., 3:4] / 255
    c = np.array([int(col[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)
    P = B[..., :3] * c; P = 1 - (1 - P) * (1 - c * 0.22)
    rgb = B[..., :3] * (1 - M) + P * M
    out = np.concatenate([rgb, B[..., 3:4]], -1)
    im = Image.fromarray((out * 255).clip(0, 255).astype(np.uint8), 'RGBA')
    if view == 'top':
        d = max(2, round(im.width / 180)); al = np.asarray(im)[..., 3]
        sh = np.zeros_like(al)
        for dx, dy in [(d, 0), (-d, 0), (0, d), (0, -d), (d, d), (-d, d), (d, -d), (-d, -d)]:
            sh = np.maximum(sh, np.roll(np.roll(al, dy, 0), dx, 1))
        o = Image.new('RGBA', im.size, (8, 8, 12, 0)); o.putalpha(Image.fromarray((sh * 0.85).astype(np.uint8)))
        o.alpha_composite(im); im = o
    return im
PX = 3.0; keep = []
os.makedirs(OUT + '/garage', exist_ok=True)
PLAYER = ['Rustbucket', 'Stinger', 'Bulldog', 'Fang', 'Rattler', 'Juggernaut']
for c in cars:
    slug = c['name'].lower().replace(' ', '-')
    if not os.path.exists('%s/dr/%s_s0_top.webp' % (SRC, slug)) or 'l' not in c: continue
    col = c.get('col', '#888888')
    im = tinted(slug, 'top', col); im = im.crop(im.getbbox())
    sc = c['l'] * PX / im.width
    im = im.resize((max(8, round(im.width * sc)), max(8, round(im.height * sc))), Image.LANCZOS)
    im.save('%s/cars/%s.png' % (OUT, slug), optimize=True)
    if c['name'] in PLAYER:
        g = tinted(slug, 'menu', col); g = g.crop(g.getbbox()); g.thumbnail((300, 190), Image.LANCZOS)
        g.save('%s/garage/%s.png' % (OUT, slug), optimize=True)
    c['slug'] = slug; c['sw'] = im.width; c['sh'] = im.height; keep.append(c)

# Ground textures 512 -> 256 (phone rule: <=512, handheld: 256).
for f in os.listdir(SRC + '/tex'):
    Image.open(SRC + '/tex/' + f).convert('RGB').resize((256, 256), Image.LANCZOS).save(OUT + '/tex/' + f.replace('.webp', '.png'))
# Atlas and explosion flipbook.
Image.open(SRC + '/atlas.webp').save(OUT + '/fx/atlas.png', optimize=True)
fb = Image.open(SRC + '/fx/explflip.webp').convert('RGBA'); fb.resize((576, 576), Image.LANCZOS).save(OUT + '/fx/explflip.png', optimize=True)
atlm = json.loads(re.search(r'const ATLM=(\{.*?\})', s).group(1))
fxi = json.loads(re.search(r'const FXI=(\{.*?\})', s).group(1))

def ogg(src, dst, ss=None, t=None, q='4', mono=True):
    cmd = ['ffmpeg', '-v', 'error', '-y']
    if ss is not None: cmd += ['-ss', str(ss), '-t', str(t)]
    cmd += ['-i', src] + (['-ac', '1'] if mono else []) + ['-c:a', 'libvorbis', '-q:a', q, dst]
    subprocess.run(cmd, check=True)
for k in ['gat1', 'gat2', 'gat3', 'hit1', 'hit2', 'hit3', 'crash1', 'crash2', 'crash3', 'crash4', 'wall', 'thud',
          'boom1', 'boom2', 'boom3', 'boost', 'click', 'pick', 'cash', 'tick', 'go', 'rank', 'sting', 'skid', 'horn', 'jump']:
    a, d = fxi[k]; ogg(SRC + '/sfx3.mp3', '%s/sfx/%s.ogg' % (OUT, k), a, d)
ogg(SRC + '/blast.mp3', OUT + '/sfx/blast.ogg')
ogg(SRC + '/eng.wav', OUT + '/sfx/engine.ogg')
for m in ['high-energy-rock', 'action-rock', 'fast-and-strong', 'battle']:
    ogg('%s/music/%s.mp3' % (SRC, m), '%s/music/%s.ogg' % (OUT, m), q='3', mono=False)

json.dump({'cars': keep, 'tracks': tracks, 'themes': th, 'atlas': atlm, 'px': PX},
          open(OUT + '/data.json', 'w'), indent=1)
print(len(keep), 'cars;', len(tracks), 'tracks;', len(th), 'themes')
# Snow ground: the sand texture in greyscale, lifted to bright (tinted per theme in game).
from PIL import ImageOps
sn = ImageOps.grayscale(Image.open(OUT + '/tex/sand.png')); sn = ImageOps.autocontrast(sn).point(lambda v: 200 + v * 55 // 255)
sn.convert('RGB').save(OUT + '/tex/snow.png')
