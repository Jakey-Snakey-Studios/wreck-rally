// Bakes each track's ground canvas with the web game's own buildTrack()/paint()/trackFeatures() in Chromium,
// then cuts it into 1024 px tiles for Godot. Usage: node bake_tracks.js <web repo> <out dir> <track indices...>
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [WEB, OUT, ...IDX] = process.argv.slice(2);
(async () => {
  const b = await chromium.launch({ args: ['--allow-file-access-from-files'] }), p = await b.newPage({ viewport: { width: 800, height: 600 } });
  p.on('pageerror', e => console.log('pageerror', e.message));
  // the game's let/const live inside its script block, so a hook is added next to buildTrack() on the way in
  const hook = 'window.__bake={ok:()=>!!(ATLok&&TXI.asph&&TXI.asph.complete),build:i=>buildTrack(TRACKS[i])};\n';
  const tmp = path.resolve(WEB) + '/.bake_tmp.html';
  fs.writeFileSync(tmp, fs.readFileSync(WEB + '/index.html', 'utf8').replace('function buildTrack(def){', hook + 'function buildTrack(def){'));
  try { await p.goto('file://' + tmp + '?smash=0') } finally { setTimeout(() => fs.unlinkSync(tmp), 3000) }
  await p.waitForFunction(() => window.__bake.ok(), null, { timeout: 30000 });
  await p.waitForTimeout(1500);
  fs.mkdirSync(OUT, { recursive: true });
  const info = {};
  for (const i of IDX.map(Number)) {
    const r = await p.evaluate(i => { const T = window.__bake.build(i), cv = T.cv, tiles = [];
      for (let y = 0; y < T.H; y += 1024) for (let x = 0; x < T.W; x += 1024) {
        const w = Math.min(1024, T.W - x), h = Math.min(1024, T.H - y), o = document.createElement('canvas'); o.width = w; o.height = h;
        o.getContext('2d').drawImage(cv, x, y, w, h, 0, 0, w, h); tiles.push([x, y, o.toDataURL('image/png')]) }
      return { W: T.W, H: T.H, tiles } }, i);
    info[i] = { W: r.W, H: r.H, tiles: r.tiles.map(t => [t[0], t[1]]) };
    for (const t of r.tiles) fs.writeFileSync(`${OUT}/t${i}_${t[0]}_${t[1]}.png`, Buffer.from(t[2].split(',')[1], 'base64'));
    console.log(i, r.W, r.H, r.tiles.length);
  }
  fs.writeFileSync(OUT + '/tracks.json', JSON.stringify(info));
  await b.close();
})();
