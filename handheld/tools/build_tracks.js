// Runs the web game's own buildTrack() and trackFeatures() in Node so the handheld port gets the exact same
// track samples, boost pads, jump ramps, shortcuts and railway crossings. Canvas painting is stubbed out.
// Usage: node build_tracks.js <extracted.js> <data.json>
const fs = require('fs'), vm = require('vm');
const code = fs.readFileSync(process.argv[2], 'utf8');
const any = new Proxy(function () {}, { get: (t, k) => k === Symbol.toPrimitive ? () => 0 : any, apply: () => any, set: () => true });
const ctx = { M: Math, Math, TAU: Math.PI * 2, document: { createElement: () => ({ getContext: () => any, width: 0, height: 0 }) },
  paint: () => {}, txRect: () => {}, spr: () => 0, console };
vm.createContext(ctx);
vm.runInContext(code.replace(/^const /gm, 'var ').replace(/^function paint\(/m, 'function __paint('), ctx);
vm.runInContext('paint=function(){}', ctx);
const out = [];
for (let i = 0; i < ctx.TRACKS.length; i++) {
  const def = ctx.TRACKS[i];
  if (!def.pts && !def.arena) { out.push(null); continue }
  const T = ctx.buildTrack(def), r = v => Math.round(v * 1000) / 1000;
  out.push({ N: T.N, W: T.W, H: T.H, cx: r(T.cx), cy: r(T.cy), lim: T.lim,
    pts: T.pts.map(p => [r(p.x), r(p.y), r(p.tx), r(p.ty)]),
    pads: (T.pads || []).map(p => [r(p.x), r(p.y), r(p.a)]), ramps: (T.ramps || []).map(p => [r(p.x), r(p.y), r(p.a)]),
    fences: (T.fences || []).map(p => [r(p.x), r(p.y), r(p.a)]),
    sc: T.sc ? { a: [r(T.sc.a.x), r(T.sc.a.y)], b: [r(T.sc.b.x), r(T.sc.b.y)], w: T.sc.w } : null,
    rail: T.rail ? { x: r(T.rail.x), y: r(T.rail.y), a: r(T.rail.a), S: r(T.rail.S), lc: T.rail.lc, br: T.rail.br } : null });
}
const d = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
d.built = out;
fs.writeFileSync(process.argv[3], JSON.stringify(d));
console.log(out.map((t, i) => t ? `${i}:${t.N}${t.rail ? 'R' : ''}${t.sc ? 'S' : ''}` : i + ':-').join(' '));
