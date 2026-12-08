# Pack the turntable renders: one strip per car and stage (24 angles side by side) plus its paint-mask strip.
import json, os, glob
from PIL import Image
SRC, DST = '/tmp/sp', '/home/claude/wreck/dr'
meta = json.load(open(f'{DST}/meta.json'))
done = 0
for f0 in sorted(glob.glob(f'{SRC}/*_spin00.png')):
    base = os.path.basename(f0)[:-len('_spin00.png')]; car, st = base.rsplit('_s', 1)
    fs = sorted(glob.glob(f'{SRC}/{base}_spin[0-9][0-9].png')); n = len(fs)
    if not os.path.exists(f'{SRC}/{base}_spin23_m.png'): continue
    ims = [Image.open(f).convert('RGBA') for f in fs]; ms = [Image.open(f[:-4] + '_m.png').convert('L') for f in fs]
    bb = [i.getbbox() for i in ims]; pad = 10
    box = (max(0, min(b[0] for b in bb) - pad), max(0, min(b[1] for b in bb) - pad), min(ims[0].width, max(b[2] for b in bb) + pad), min(ims[0].height, max(b[3] for b in bb) + pad))
    fw, fh = box[2] - box[0], box[3] - box[1]
    S = Image.new('RGBA', (fw * n, fh)); P = Image.new('LA', (fw * n, fh), (255, 0))
    for k, (i, m) in enumerate(zip(ims, ms)):
        S.paste(i.crop(box), (k * fw, 0)); pm = Image.new('LA', (fw, fh), 255); pm.putalpha(m.crop(box)); P.paste(pm, (k * fw, 0))
    S.save(f'{DST}/{base}_spin.webp', quality=82, method=4); P.convert('RGBA').save(f'{DST}/{base}_spin_p.webp', quality=88, method=4)
    if car in meta and st in meta[car]: meta[car][st]['spin'] = [fw, fh, n]; done += 1
json.dump(meta, open(f'{DST}/meta.json', 'w'), separators=(',', ':'))
print(done, 'strips', round(sum(os.path.getsize(f) for f in glob.glob(f'{DST}/*_spin*.webp')) / 1e6, 2), 'MB')
