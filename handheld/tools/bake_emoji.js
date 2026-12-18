// Bakes the medal emoji the web game shows (🥉 🥈 🥇) to PNGs, from Noto Color Emoji (SIL Open Font License 1.1).
// usage: node bake_emoji.js <godot assets dir>
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
const out = path.join(process.argv[2], 'emoji'); fs.mkdirSync(out, { recursive: true });
const E = { bronze: '🥉', silver: '🥈', gold: '🥇' };
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 80, height: 80 } });
  for (const [k, ch] of Object.entries(E)) {
    await p.setContent(`<html><body style="margin:0;background:transparent"><div id=e style="width:72px;height:72px;font:64px/72px 'Noto Color Emoji';text-align:center">${ch}</div></body></html>`);
    await p.waitForTimeout(100);
    await (await p.$('#e')).screenshot({ path: path.join(out, k + '.png'), omitBackground: true });
  }
  await b.close();
})();
