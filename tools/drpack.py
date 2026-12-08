# Pack the pre-renders for the game: crop menu pictures, turn paint masks into alpha, save WebP, write one meta file.
import json, os, glob
from PIL import Image
SRC, DST = '/tmp/rr2', '/home/claude/wreck/dr'
os.makedirs(DST, exist_ok=True)
meta = {}
for js in sorted(glob.glob(f'{SRC}/*_s[0-2].json')):
    base = os.path.basename(js)[:-5]; car, st = base.rsplit('_s', 1)
    m = json.load(open(js))
    # menu picture: crop to the car with a margin
    a = Image.open(f'{SRC}/{base}_menu.png').convert('RGBA'); am = Image.open(f'{SRC}/{base}_menu_m.png').convert('L')
    bb = a.getbbox(); pad = 24
    box = (max(0, bb[0] - pad), max(0, bb[1] - pad), min(a.width, bb[2] + pad), min(a.height, bb[3] + pad))
    a = a.crop(box); am = am.crop(box)
    a.save(f'{DST}/{base}_menu.webp', quality=86, method=6)
    pm = Image.new('LA', a.size, 255); pm.putalpha(am); pm.convert('RGBA').save(f'{DST}/{base}_menu_p.webp', quality=80, method=6)
    t = Image.open(f'{SRC}/{base}_top.png').convert('RGBA'); tm = Image.open(f'{SRC}/{base}_top_m.png').convert('L')
    t.save(f'{DST}/{base}_top.webp', quality=88, method=6)
    pt = Image.new('LA', t.size, 255); pt.putalpha(tm); pt.convert('RGBA').save(f'{DST}/{base}_top_p.webp', quality=80, method=6)
    m['mw'], m['mh'] = a.size; m['tw'], m['th'] = t.size
    meta.setdefault(car, {})[st] = m
json.dump(meta, open(f'{DST}/meta.json', 'w'), separators=(',', ':'))
tot = sum(os.path.getsize(f) for f in glob.glob(f'{DST}/*'))
print(len(meta), 'cars', round(tot / 1e6, 2), 'MB')
