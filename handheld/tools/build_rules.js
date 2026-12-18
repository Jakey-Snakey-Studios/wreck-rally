// Copies the web game's rule tables (drivers, AI tiers, worlds, prizes, guns, specials) into data.json unchanged.
// Usage: node build_rules.js <extracted.js> <data.json>
const fs = require('fs'), vm = require('vm');
const ctx = { M: Math, Math, TAU: Math.PI * 2 };
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(process.argv[2], 'utf8').replace(/^const /gm, 'var '), ctx);
const d = JSON.parse(fs.readFileSync(process.argv[3], 'utf8'));
d.rules = { DRV: ctx.DRV, DX: ctx.DX, AIT: ctx.AIT, TIERS: ctx.TIERS, WORLDS: ctx.WORLDS, WS: ctx.WS, GUN0: ctx.GUNS[0],
  SPTR: ctx.SPTR, SPCD: ctx.SPCD, SPN: ctx.SPN, PKC: ctx.PKC, CT: ctx.CT, CARS: ctx.CARS.map(c => ({ name: c.name, tr: c.tr, price: c.price, spd: c.spd, acc: c.acc, grip: c.grip, hp: c.hp, l: c.l, w: c.w, col: c.col })) };
fs.writeFileSync(process.argv[3], JSON.stringify(d));
console.log(Object.keys(d.rules).map(k => k + ':' + JSON.stringify(d.rules[k]).length).join(' '));
console.log(JSON.stringify(d.rules.GUN0), d.rules.CARS.length);
