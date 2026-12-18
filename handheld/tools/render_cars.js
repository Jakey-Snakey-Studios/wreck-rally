// Renders race car sprites with the web game's own drTinted() in Chromium (same multiply, screen, outline and rim light),
// at twice the size the race draws them, plus the sizing data drSprite() uses. Usage: node render_cars.js <web repo> <out dir> <jobs.json>
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [WEB, OUT, JOBS] = process.argv.slice(2);
const html = fs.readFileSync(WEB + '/index.html', 'utf8');
const grab = n => { const i = html.indexOf('function ' + n + '('); let k = html.indexOf('{', html.indexOf(')', i)), d = 0;
  for (let q = k; q < html.length; q++) { if (html[q] === '{') d++; else if (html[q] === '}' && --d === 0) return html.slice(i, q + 1) } };
const meta = JSON.parse(fs.readFileSync(WEB + '/dr/meta.json', 'utf8')), jobs = JSON.parse(fs.readFileSync(JOBS, 'utf8'));
(async () => {
  const b = await chromium.launch({ args: ['--allow-file-access-from-files'] }), p = await b.newPage();
  await p.goto('file://' + path.resolve(WEB) + '/privacy.html');
  await p.addScriptTag({ content: `const M=Math,DR={meta:null,img:{},tint:{}};function drImg(src){return DR.img[src]||null}\n${grab('drTinted')}` });
  fs.mkdirSync(OUT, { recursive: true });
  const info = {};
  for (const j of jobs) {
    const m = meta[j.slug][j.st], k = 1.15 * j.l / ((m.len - 1.6) * 10), w = m.len * 10 * k, h = m.wid * 10 * k;
    info[j.slug] = { l: j.l, w, h, mx: m.gx * k, wheels: m.wheels.map(q => [q[0] * k, -q[1] * k]), wr: m.wr * k };
    for (const col of j.cols) {
      const data = await p.evaluate(async ([slug, st, col, W, H]) => {
        const ld = s => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.src = s });
        for (const s of [`dr/${slug}_s${st}_top.webp`, `dr/${slug}_s${st}_top_p.webp`]) if (!DR.img[s]) DR.img[s] = await ld(s);
        const cv = drTinted(slug, st, 'top', col), o = document.createElement('canvas');
        o.width = Math.round(W * 2); o.height = Math.round(H * 2); const g = o.getContext('2d'); g.imageSmoothingQuality = 'high';
        g.drawImage(cv, 0, 0, o.width, o.height); return o.toDataURL('image/png');
      }, [j.slug, j.st, col, w, h]);
      fs.writeFileSync(`${OUT}/${j.slug}_${col.slice(1)}.png`, Buffer.from(data.split(',')[1], 'base64'));
    }
  }
  fs.writeFileSync(OUT + '/sprites.json', JSON.stringify(info));
  await b.close(); console.log(Object.keys(info).join(' '));
})();
