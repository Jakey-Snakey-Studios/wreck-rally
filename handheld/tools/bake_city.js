// Bakes Scrap City with the web game's own buildCity()/paintTile() in Chromium:
//  - city.json: the seeded city (layout, blocks, buildings, trees, lamps, props, lights, events...) for Godot
//  - g_<i>_<j>.webp: every ground tile, painted exactly as the web paints it on demand (1024 world px at 0.7 scale),
//    without the shop spots (they are reshuffled each visit, so Godot draws them live).
// Usage: node bake_city.js <web repo> <out dir> [probe]
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [WEB, OUT, MODE] = process.argv.slice(2);
(async () => {
  const b = await chromium.launch({ args: ['--allow-file-access-from-files'] }), p = await b.newPage({ viewport: { width: 800, height: 600 } });
  p.on('pageerror', e => console.log('pageerror', e.message));
  const hook = 'window.__bake={ok:()=>!!(ATLok&&TXI.asph&&TXI.asph.complete&&TXI.grass),build:()=>buildCity(),tile:(T,i,j)=>paintTile(T,i,j),L:()=>cityLayout()};\n';
  const tmp = path.resolve(WEB) + '/.bake_city_tmp.html';
  fs.writeFileSync(tmp, fs.readFileSync(WEB + '/index.html', 'utf8').replace('function buildCity(){', hook + 'function buildCity(){').replace('for(const b of blds)if(!b.neon&&!b.canopy', 'for(const b of blds)b.neo0=b.neon;for(const b of blds)if(!b.neon&&!b.canopy'));
  try { await p.goto('file://' + tmp + '?smash=0') } finally { setTimeout(() => fs.unlinkSync(tmp), 3000) }
  await p.waitForFunction(() => window.__bake.ok(), null, { timeout: 30000 });
  await p.waitForTimeout(1500);
  fs.mkdirSync(OUT, { recursive: true });
  const info = await p.evaluate(() => { const T = window.__bake.build(); window.__T = T; T.spots0 = T.spots; T.spots = [];
    return { W: T.W, H: T.H, TS: T.TS, gs: T.gs, tw: T.tw, tH: T.tH } });
  console.log(JSON.stringify(info));
  if (MODE === 'probe') {
    const t0 = Date.now();
    const r = await p.evaluate(() => { const T = window.__T, out = [];
      for (const [i, j] of [[20, 5], [25, 8], [3, 3]]) { const t = window.__bake.tile(T, i, j); out.push([i, j, t.cv.width, t.cv.toDataURL('image/webp', .85)]) } return out });
    for (const q of r) { fs.writeFileSync(`${OUT}/probe_${q[0]}_${q[1]}.webp`, Buffer.from(q[3].split(',')[1], 'base64')); console.log(q[0], q[1], q[2], q[3].length * .75 | 0) }
    console.log('ms', Date.now() - t0); await b.close(); return;
  }
  // city data: plain values only (functions, canvases and caches dropped; Sets and Maps as arrays; buildings by index)
  const data = await p.evaluate(() => { const T = window.__T, L = T.L, bi = new Map(T.blds.map((f, k) => [f, k]));
    const keep = {}; for (const k of Object.keys(T)) { const v = T[k]; if (typeof v === 'function' || k === 'g' || k === 'tiles' || k === 'act' || k === 'pool' || k === 'L' || k === 'lightSet' || k === 'th' || k === 'def') continue; keep[k] = v }
    keep.spots = T.spots0; keep.th = T.th; keep.def = T.def;
    const Lk = {}; for (const k of Object.keys(L)) { const v = L[k]; if (typeof v === 'function') continue; Lk[k] = v instanceof Set ? [...v] : v }
    keep.L = Lk;
    return JSON.stringify(keep, (k, v) => { if (k === '_q' || k === 'cv') return undefined; if (k === 'fp' && Array.isArray(v)) return v.map(f => bi.get(f)); if (v instanceof Set) return [...v]; if (v instanceof Map) return [...v]; return v }) });
  fs.writeFileSync(OUT + '/city.json', data); console.log('city.json', data.length);
  // roof textures (T.pool: roofCv, night tint applied)
  const pool = await p.evaluate(() => window.__T.pool.map(c => c.toDataURL('image/png')));
  pool.forEach((d, k) => fs.writeFileSync(`${OUT}/roof${k}.png`, Buffer.from(d.split(',')[1], 'base64')));
  if (MODE === 'data') { await b.close(); return }
  // ground tiles
  let n = 0;
  for (let j = 0; j < info.tH; j++) {
    const row = await p.evaluate(j => { const T = window.__T, out = []; for (let i = 0; i < T.tw; i++) out.push(window.__bake.tile(T, i, j).cv.toDataURL('image/webp', .85)); return out }, j);
    row.forEach((d, i) => { fs.writeFileSync(`${OUT}/g_${i}_${j}.webp`, Buffer.from(d.split(',')[1], 'base64')); n++ });
  }
  console.log('tiles', n);
  await b.close();
})();
