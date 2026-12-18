// Bakes the web game's driver faces with its own face() (12px pixel faces for rivals, the player's head)
// and the player's full driver portrait from drvCanvas() for the After Action Report, on a fresh save.
// Usage: node bake_faces.js <web repo> <out dir>
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [WEB, OUT] = process.argv.slice(2);
(async () => {
  const b = await chromium.launch({ args: ['--allow-file-access-from-files'] }), p = await b.newPage({ viewport: { width: 800, height: 600 } });
  await p.goto('file://' + path.resolve(WEB) + '/index.html?smash=0');
  await p.waitForFunction(() => typeof face === 'function' && typeof drvCanvas === 'function' && typeof drvS === 'function', null, { timeout: 30000 });
  await p.waitForTimeout(2500);
  fs.mkdirSync(OUT, { recursive: true });
  const out = await p.evaluate(() => {
    const r = {};
    for (let i = 0; i < 12; i++) r['d' + i] = face(i);
    r.me = drvCanvas(drvS().look, 80, 80, null, 0, 'head').toDataURL();
    r.portrait = drvCanvas(drvS().look, 240, 280, null, 0, 'full').toDataURL();
    return r;
  });
  for (const k in out) fs.writeFileSync(`${OUT}/${k}.png`, Buffer.from(out[k].split(',')[1], 'base64'));
  await b.close(); console.log(Object.keys(out).join(' '));
})();
