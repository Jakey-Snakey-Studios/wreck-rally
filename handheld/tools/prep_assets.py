# Prepares Wreck Rally web assets for the R36S port: downsized PNGs, OGG sounds, car stats JSON.
import json, re, os, subprocess, sys
from PIL import Image
SRC = sys.argv[1]; OUT = sys.argv[2]
os.makedirs(OUT + '/cars', exist_ok=True)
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

PX = 3.0; keep = []
for c in cars:   # car list for data.json; the race sprites themselves come from render_cars.js
    slug = c['name'].lower().replace(' ', '-')
    if not os.path.exists('%s/dr/%s_s0_top.webp' % (SRC, slug)) or 'l' not in c: continue
    c['slug'] = slug; keep.append(c)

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
          'boom1', 'boom2', 'boom3', 'boost', 'click', 'pick', 'cash', 'tick', 'go', 'rank', 'sting', 'skid', 'horn', 'jump',
          'thunk', 'missile', 'toomp', 'implode', 'flame', 'splat', 'xbell', 'train', 'wheel']:
    a, d = fxi[k]; ogg(SRC + '/sfx3.mp3', '%s/sfx/%s.ogg' % (OUT, k), a, d)
ogg(SRC + '/blast.mp3', OUT + '/sfx/blast.ogg')
# window.SND: embedded recorded samples (the web game plays 'wood' from here when crates break)
import base64, tempfile
snd = json.loads(re.search(r'window\.SND=(\{.*?\})', s).group(1))
for k in ['wood']:
    tf = tempfile.NamedTemporaryFile(suffix='.mp3', delete=False); tf.write(base64.b64decode(snd[k])); tf.close()
    ogg(tf.name, '%s/sfx/%s.ogg' % (OUT, k)); os.unlink(tf.name)
ogg(SRC + '/eng.wav', OUT + '/sfx/engine.ogg')
for m in ['high-energy-rock', 'action-rock', 'fast-and-strong', 'battle', 'thrash-metal', 'burning-up']:
    ogg('%s/music/%s.mp3' % (SRC, m), '%s/music/%s.ogg' % (OUT, m), q='3', mono=False)

json.dump({'cars': keep, 'tracks': tracks, 'themes': th, 'atlas': atlm, 'px': PX},
          open(OUT + '/data.json', 'w'), indent=1)
print(len(keep), 'cars;', len(tracks), 'tracks;', len(th), 'themes')
