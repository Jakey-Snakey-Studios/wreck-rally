import json, subprocess, re, sys, os
from concurrent.futures import ThreadPoolExecutor
cars = json.load(open('cars.json')); G = '/tmp/gt/node_modules/.bin/gltf-transform'
slug = lambda n: re.sub(r'[^a-z0-9]+', '-', n.lower())
def one(c):
    s = slug(c['name']); raw = f'raw/car_{s}.glb'
    r = subprocess.run(['python3', 'carkit.py', '--', json.dumps(c), raw], capture_output=True, text=True)
    if 'META' not in r.stdout: return c['name'], False, r.stderr[-700:]
    for a, x, y in (('dedup', raw, f'/tmp/b_{s}1.glb'), ('resize', f'/tmp/b_{s}1.glb', f'/tmp/b_{s}1r.glb'), ('weld', f'/tmp/b_{s}1r.glb', f'/tmp/b_{s}2.glb'), ('meshopt', f'/tmp/b_{s}2.glb', f'/tmp/b_{s}3.glb')):
        q = subprocess.run([G, a, x, y] + (['--materials', 'false'] if a == 'dedup' else ['--width', '512', '--height', '512'] if a == 'resize' else []), capture_output=True, text=True)
        if q.returncode: return c['name'], False, q.stderr[-300:]
    q = subprocess.run(['python3', '/tmp/glb2json.py', f'/tmp/b_{s}3.glb', f'/home/claude/wreck/models/car_{s}.json'], capture_output=True, text=True)
    return c['name'], q.returncode == 0, q.stderr[-300:]
only = sys.argv[1:]
todo = [c for c in cars if not only or c['name'] in only]
with ThreadPoolExecutor(4) as ex:
    for n, ok, err in ex.map(one, todo): print(n, 'OK' if ok else 'FAIL ' + err)
