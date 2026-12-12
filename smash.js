// Wreck Rally · Smash Zones (Dec 12, 2026). On for everyone; ?smash=0 turns it off on a device (remembered), ?smash=1 back on. Brings the Physics Lab into Scrap City: open blocks (vacant lots, building sites,
// junkyards, yards, plazas, parks, car lots) fill with fences, brick walls, crate stacks, barrels and market stalls.
// Same tricks as the lab and the PC build:
//  1. FROZEN UNTIL HIT: intact pieces are fixed colliders drawn into one baked picture per block. Zero cost until hit.
//  2. A CAP ON MOVING PIECES: at most CAP move at once; slow ones settle into a rubble picture and leave the physics.
//  3. CARS PLOUGH THROUGH: Wreck Rally keeps its own car handling. Each nearby car has a matching kinematic body that
//     pushes loose pieces, and anything it overlaps at speed breaks, slowing the car a little by the piece's weight.
// Zones are built as you drive near (seeded, so a block always looks the same) and cleared when far behind.
(() => {
 const q = new URLSearchParams(location.search).get('smash');
 let on = true; try { if (q === '0') localStorage.setItem('wr_smash', '0'); if (q === '1') localStorage.removeItem('wr_smash'); on = localStorage.getItem('wr_smash') !== '0' } catch (e) { on = q !== '0' }   // on for everyone since Dec 12 (Jacob); ?smash=0 turns it off on this device
 const S = window.SMASH = {on, ready: false, live: false};
 if (!on) return;
 const M = Math, TAU = M.PI * 2, PPM = 10;            // 10 game pixels per metre (a car is 42 px, about 4.2 m)
 const DEV = window.JSS_DEV || {}, MOBILE = !!(DEV.phone || DEV.tab || matchMedia('(pointer:coarse)').matches);
 const CAP = MOBILE ? 110 : 200, ZPX = MOBILE ? 5 : 6, NEAR = 1150, FAR = 1900, TS = 192;   // TS: picture tile size in pixels
 let RAPIER = null;
 import('./lab/rapier2d.mjs').then(async m => { RAPIER = m.default; await RAPIER.init(); S.ready = true; if (S.want) S.start(S.want) }).catch(e => console.warn('smash: physics failed to load', e));

 const KIND = {
  brick: {col: ['#8f4a36', '#9b5139', '#844230'], m: 2.2, slow: .03, line: '#4e2418', snd: 'wall'},
  pier: {col: ['#6f6c68', '#7a7772'], m: 3, slow: .045, line: '#3c3a37', snd: 'wall'},
  board: {col: ['#d9d2c2', '#e4ddcd', '#cdc5b3'], m: .5, slow: .006, line: '#857d6d', snd: 'wood'},
  post: {col: ['#bdb5a2'], m: .8, slow: .01, line: '#77705f', snd: 'wood'},
  crate: {col: ['#a87542', '#9c6a39', '#b17d48'], m: .9, slow: .012, line: '#5f3b1c', snd: 'wood', x: 1},
  barrel: {col: ['#2f6fb0', '#c43a2a', '#3a8a3a', '#d8a020'], m: 1.2, slow: .016, line: '#151515', snd: 'crash', round: 1},
  awning: {col: ['#d63a3a', '#f2efe8', '#2f7bff', '#f2efe8'], m: .4, slow: .003, line: '#5a1a1a', snd: 'wood'},
  fruit: {col: ['#f2a03a', '#e0452e', '#9bd04a', '#f2d24a'], m: .15, slow: 0, line: '#0000', snd: 'wood', round: 1},
  tire: {col: ['#1e1f22'], m: 1, slow: .012, line: '#444', snd: 'crash', round: 1, ring: 1},
  glass: {col: ['#8fd3f0d0', '#a8e2f8d0'], m: .3, slow: .003, line: '#e9fbff', snd: 'crash', shard: 1},
  plank: {col: ['#7a5a3a', '#86643f'], m: .6, slow: .008, line: '#4a3220', snd: 'wood'},
  leg: {col: ['#2a2d33'], m: .5, slow: .006, line: '#111', snd: 'crash'},
  log: {col: ['#5a3f28', '#4a3524'], m: 6, slow: .05, line: '#2a1c10', snd: 'wood'},
  bush: {col: ['#3f7a35', '#4a8a3e', '#356a2e', '#5a9a48'], m: .4, slow: .004, line: '#0000', snd: 'none', round: 1, soft: 1, shard: 1},
  leaf: {col: ['#1f5a2a', '#2f7a3a', '#2a6a30'], m: .25, slow: 0, line: '#0000', snd: 'none', round: 1, soft: 1},
  binb: {col: ['#2f6b3a'], m: .6, slow: .006, line: '#1a3a20', snd: 'crash', round: 1},
  trash: {col: ['#d9d2c2', '#8a8a8a', '#c43a2a', '#e0c040'], m: .05, slow: 0, line: '#0000', snd: 'none'},
 };
 const OPEN = {vacant: 1, site: 1, junk: 1, yard: 1, lot: 1, plaza: 1, park: 1, gas: 1, court: 1};
 const QB = [];   // blocks waiting to be built, one per step
 let A = null, world = null, EQ = null, fixedB = null, zones = new Map(), active = [], proxies = new Map(), PEND = [], BY = new Map(), scanT = 0, smashedMe = 0;
 S.stats = {smashed: 0, peak: 0, zones: 0, pieces: 0, ms: 0, steps: 0};

 S.start = api => {
  S.stop(); S.want = api; if (!S.ready) return; const R = api.R(); if (!R || !R.o || !R.o.city || R.o.demo) return;
  A = api; world = new RAPIER.World({x: 0, y: 0}); EQ = new RAPIER.EventQueue(true); fixedB = world.createRigidBody(RAPIER.RigidBodyDesc.fixed());
  smashedMe = 0; S.live = true; scanT = 0;
 };
 S.stop = () => { S.live = false; QB.length = 0; if (world) { try { world.free() } catch (e) {} } world = null; zones.clear(); active.length = 0; proxies.clear(); BY.clear(); PEND.length = 0 };

 // ---------------------------------------------------------------- zone content (metres, block-local)
 function rng(seed) { let s = (seed * 2654435761) >>> 0 || 1; return () => ((s = (s ^ (s << 13)) >>> 0, s = (s ^ (s >>> 17)) >>> 0, s = (s ^ (s << 5)) >>> 0) / 4294967296) }
 function buildZone(b) {
  const W = b.w / PPM, H = b.h / PPM, r = rng((b.id || 0) * 31 + (b.seed || 7) * 7 + 11), P = [], rn = (a, c) => a + r() * (c - a);
  const piece = (k, x, y, w, h, a = 0) => { if (x < .5 || y < .5 || x > W - .5 || y > H - .5) return; const K = KIND[k]; P.push({k, x, y, w, h, a, col: K.col[M.floor(r() * K.col.length)], st: 0}) };
  const run = (k, x0, y0, x1, y1, len, th, gap) => { const L = M.hypot(x1 - x0, y1 - y0), n = M.max(1, M.round(L / (len + gap))), a = M.atan2(y1 - y0, x1 - x0); for (let i = 0; i < n; i++) { const t = (i + .5) / n; piece(k, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, L / n - gap, th, a) } };
  const fence = (x0, y0, x1, y1) => { const L = M.hypot(x1 - x0, y1 - y0), n = M.max(1, M.round(L / 2.4)); for (let i = 0; i <= n; i++) piece('post', x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, .3, .3); run('board', x0, y0, x1, y1, .55, .16, .1) };
  const wall = (x0, y0, x1, y1) => run('brick', x0, y0, x1, y1, 1.1, .45, .06);
  const stack = (x, y, n, m) => { for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) piece('crate', x + i * 1.05, y + j * 1.05, 1, 1, rn(-.06, .06)) };
  const barrels = (x, y, n) => { for (let i = 0; i < n; i++) piece('barrel', x + (i % 4) * 1.25, y + M.floor(i / 4) * 1.25, 1.1, 1.1) };
  const tires = (x, y) => { for (let i = 0; i < 6; i++) piece('tire', x + (i % 3) * 1.1, y + M.floor(i / 3) * 1.1, 1, 1) };
  const stall = (x, y) => { run('awning', x - 2, y - 1.4, x + 2, y - 1.4, .7, .5, .05); run('awning', x - 2, y - .8, x + 2, y - .8, .7, .5, .05); run('crate', x - 1.8, y, x + 1.8, y, .8, .7, .1); for (let i = 0; i < 7; i++) piece('fruit', x + rn(-1.6, 1.6), y + rn(-.25, .25), .3, .3) };
  const bench = (x, y, a) => { const ca = M.cos(a), sa = M.sin(a); for (const o of [-.22, .22]) piece('plank', x - sa * o, y + ca * o, 3.1, .3, a); for (const o of [-1.2, 1.2]) piece('leg', x + ca * o, y + sa * o, .25, .7, a) };
  const shed = (x, y, w, h) => { wall(x, y, x + w, y); wall(x + w, y, x + w, y + h); wall(x, y + h, x + w * .35, y + h); wall(x + w * .65, y + h, x + w, y + h); wall(x, y, x, y + h); stack(x + 1, y + 1, 2, 2) };
  const k = b.kind, inset = 2.2, x0 = inset, y0 = inset, x1 = W - inset, y1 = H - inset;
  const spots = n => { const o = []; for (let i = 0; i < n * 6 && o.length < n; i++) { const x = rn(x0 + 4, x1 - 8), y = rn(y0 + 4, y1 - 8); if (o.every(q => M.hypot(q[0] - x, q[1] - y) > 9)) o.push([x, y]) } return o };
  if (k === 'yard' || k === 'park') {   // picket fence round the edge with gates, a garden shed in yards
   const gx = (x1 - x0) * rn(.3, .6) + x0, gy = (y1 - y0) * rn(.3, .6) + y0;
   fence(x0, y0, gx - 2.5, y0); fence(gx + 2.5, y0, x1, y0); fence(x0, y1, x1, y1); fence(x0, y0, x0, gy - 2.5); fence(x0, gy + 2.5, x0, y1); fence(x1, y0, x1, y1);
   if (k === 'yard' && W > 16 && H > 14) shed(x1 - 9, y1 - 8, 6, 5);
   if (k === 'park') { const ponds = b.ponds || [], n = M.min(40, M.floor(W * H / 45)); for (let i = 0; i < n; i++) { const x = rn(3, W - 3), y = rn(3, H - 3), gx = b.x + x * PPM, gy = b.y + y * PPM; if (ponds.some(q => ((gx - q[0]) / (q[2] + 20)) ** 2 + ((gy - q[1]) / (q[3] + 20)) ** 2 < 1)) continue; const d = rn(.9, 2.2); piece('bush', x, y, d, d) } }
   for (const [x, y] of spots(k === 'park' ? 2 : 1)) stall(x + 2, y + 2);
  } else if (k === 'plaza' || k === 'court') {   // market day: stalls in rows, planters and crates
   if (k === 'plaza') for (let q = 0; q < 6; q++) { const a = q / 6 * TAU + .3, cx0 = W / 2 + M.cos(a) * 7, cy0 = H / 2 + M.sin(a) * 7; bench(cx0, cy0, a + M.PI / 2) }
   for (const [x, y] of spots(M.min(6, M.floor(W * H / 160)))) stall(x + 2, y + 2);
   for (const [x, y] of spots(2)) stack(x, y, 2, 2);
  } else if (k === 'gas' || k === 'lot') {   // barrels, tyre stacks and a fenced side
   fence(x0, y1, x1, y1); for (const [x, y] of spots(3)) r() < .5 ? barrels(x, y, 8) : tires(x, y);
   for (const [x, y] of spots(2)) stack(x, y, 3, 2);
  } else {   // vacant, site, junk: half-built brick walls, crate stacks, barrels, tyres
   const n = M.min(4, 1 + M.floor(W * H / 400)); for (const [x, y] of spots(n)) { const L = rn(6, 14), v = r() < .5; wall(x, y, v ? x : x + L, v ? y + L : y) }
   for (const [x, y] of spots(M.min(5, 1 + M.floor(W * H / 300)))) { const t = r(); t < .45 ? stack(x, y, 3, 3) : t < .75 ? barrels(x, y, 8) : tires(x, y) }
   if (k === 'site' && W > 18) { wall(x0 + 2, y0 + 2, x0 + 2, y0 + 14); run('glass', x0 + 3, y0 + 2, x0 + 13, y0 + 2, .9, .14, .02) }
  }
  // keep pieces out of any building drawn on the block (some 'vacant' blocks still have shops on them)
  const bl = (A.R().T.blds || []).filter(q => q.x < b.x + b.w && q.x + q.w > b.x && q.y < b.y + b.h && q.y + q.h > b.y);
  if (bl.length) { const pad = 12; for (let i = P.length - 1; i >= 0; i--) { const p = P[i], gx = b.x + p.x * PPM, gy = b.y + p.y * PPM; if (bl.some(q => gx > q.x - pad && gx < q.x + q.w + pad && gy > q.y - pad && gy < q.y + q.h + pad)) P.splice(i, 1) } }
  if (!P.length) return null;
  // colliders: fixed, on the shared fixed body (frozen until hit)
  const z = {b, x: b.x, y: b.y, W, H, P, cv: null, rub: null};
  for (const p of P) { const K = KIND[p.k]; const d = (K.round ? RAPIER.ColliderDesc.ball(p.w / 2) : RAPIER.ColliderDesc.cuboid(p.w / 2, p.h / 2)).setTranslation(b.x / PPM + p.x, b.y / PPM + p.y).setRotation(p.a).setActiveEvents(RAPIER.ActiveEvents.COLLISION_EVENTS); p.c = world.createCollider(d, fixedB); p.z = z; BY.set(p.c.handle, p) }
  bake(z); S.stats.pieces += P.length; return z;
 }
 // a rubble patch (no intact pieces) for things that were not in a zone: fallen trees, smashed benches and bins
 function patchAt(gx, gy) { const S0 = 240, kx = M.floor(gx / S0), ky = M.floor(gy / S0), key = 'p' + kx + ',' + ky; let z = zones.get(key);
  if (!z) { z = {b: {x: kx * S0, y: ky * S0, w: S0, h: S0}, x: kx * S0, y: ky * S0, W: S0 / PPM, H: S0 / PPM, P: [], patch: 1, T: new Map()}; zones.set(key, z) }
  return z }
 // throw a set of loose pieces (metres, world) as if just broken
 function burst(list, vx, vy, by, snd, gx, gy) { for (const [k, x, y, w, h, a, col] of list) { const K = KIND[k], b = world.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(x, y).setRotation(a).setLinearDamping(K.soft ? 3.2 : 2.2).setAngularDamping(2.5).setLinvel(vx * (.6 + M.random() * .5) + (M.random() - .5) * 5, vy * (.6 + M.random() * .5) + (M.random() - .5) * 5).setAngvel((M.random() - .5) * 10));
   world.createCollider((K.round ? RAPIER.ColliderDesc.ball(w / 2) : RAPIER.ColliderDesc.cuboid(w / 2, h / 2)).setDensity(K.m / (w * h)).setFriction(.6).setRestitution(.1), b); active.push({k, col: col || K.col[M.floor(M.random() * K.col.length)], w, h, b, z: null, t: 0}) }
  const v = A.vol(gx, gy); try { if (snd === 'wood' && v > .1) A.sfx.wood(); else if (snd === 'crash' && v > .1) A.sfx.crash(.35 * v); else if (snd === 'wall' && v > .1) A.sfx.wall(.6) } catch (e) {}
  if (by && by.player) { const cam = A.cam(); cam.sh = M.max(cam.sh, snd === 'wall' ? 4 : 2) } while (active.length > CAP) settle(active[0]) }
 // the game's own prop grid (200 px cells), so we only look at props close by
 function near(R, x, y) { const G = R.pgr; if (!G) return R.props; const ks = new Set(), o = []; for (const dx of [-40, 40]) for (const dy of [-40, 40]) ks.add((M.floor((x + dx) / 200) + 2000) * 8192 + M.floor((y + dy) / 200) + 2000); for (const k of ks) { const a = G.get(k); if (a) for (const p of a) o.push(p) } return o }
 // trees: a car at speed (or enough gunfire) brings one down; the tree is hidden and its trunk and leaves fly
 function fellTree(t, vx, vy, by) { if (t.down) return; t.down = 1; t.k = undefined; t.r = 0; t.ht = 0; S.stats.smashed++;
  const x = t.x / PPM, y = t.y / PPM, a = M.atan2(vy, vx) || 0, L = M.max(2.4, (t.r0 || 14) / PPM * 2.2), list = [['log', x + M.cos(a) * L / 2, y + M.sin(a) * L / 2, L, .55, a]];
  const n = (t.r0 || 14) > 18 ? 7 : 5, cr = (t.r0 || 14) / PPM; for (let i = 0; i < n; i++) list.push(['leaf', x + M.cos(a) * L + (M.random() - .5) * cr * 1.6, y + M.sin(a) * L + (M.random() - .5) * cr * 1.6, cr * (.6 + M.random() * .5), 0, 0]);
  burst(list, vx * .7, vy * .7, by, 'wood', t.x, t.y); try { A.debris(t.x, t.y, 8, '#2f7a3a', vx * PPM * .3, vy * PPM * .3) } catch (e) {} }
 // street benches and bins (the game's own props) come apart too
 function breakProp(p, vx, vy, by) { if (p.dead) return; p.dead = 1; S.stats.smashed++; const x = p.x / PPM, y = p.y / PPM, a = p.a || 0, ca = M.cos(a), sa = M.sin(a); let list;
  if (p.ty === 'bench') list = [['plank', x - sa * .22, y + ca * .22, 3.1, .3, a], ['plank', x + sa * .22, y - ca * .22, 3.1, .3, a], ['leg', x + ca * 1.2, y + sa * 1.2, .25, .7, a], ['leg', x - ca * 1.2, y - sa * 1.2, .25, .7, a]];
  else { list = [['binb', x, y, 1.6, 0, a]]; for (let i = 0; i < 6; i++) list.push(['trash', x + (M.random() - .5), y + (M.random() - .5), .35, .25, M.random() * 3]) }
  burst(list, vx, vy, by, p.ty === 'bench' ? 'wood' : 'crash', p.x, p.y) }
 function dropZone(z) { for (const p of z.P) if (p.st === 0 && p.c) { BY.delete(p.c.handle); try { world.removeCollider(p.c, false) } catch (e) {} } for (const q of active.slice()) if (q.z === z) settle(q, true); for (const t of z.T.values()) t.c.width = 0; z.T.clear(); S.stats.pieces -= z.P.length }

 // ---------------------------------------------------------------- baked pictures per zone
 function canvas(w, h) { const c = document.createElement('canvas'); c.width = M.max(1, M.ceil(w)); c.height = M.max(1, M.ceil(h)); return c }
 function drawPiece(g, p, x, y, a, w = p.w) { const K = KIND[p.k]; g.save(); g.translate(x, y); g.rotate(a);
  if (K.soft) { g.globalAlpha *= .9; g.fillStyle = p.col; g.beginPath(); g.arc(0, 0, w / 2, 0, TAU); g.fill(); g.fillStyle = '#ffffff14'; g.beginPath(); g.arc(-w * .12, -w * .12, w * .32, 0, TAU); g.fill(); g.restore(); return }
  if (K.round) { g.fillStyle = '#0006'; g.beginPath(); g.arc(.12, .16, w / 2, 0, TAU); g.fill(); g.fillStyle = p.col; g.beginPath(); g.arc(0, 0, w / 2, 0, TAU); g.fill(); if (K.line !== '#0000') { g.strokeStyle = K.line; g.lineWidth = .08; g.stroke(); g.beginPath(); g.arc(0, 0, w / (K.ring ? 4.5 : 3.2), 0, TAU); if (K.ring) { g.fillStyle = '#0a0a0a'; g.fill() } else g.stroke() } }
  else { g.fillStyle = '#0006'; g.fillRect(-w / 2 + .12, -p.h / 2 + .16, w, p.h); g.fillStyle = p.col; g.fillRect(-w / 2, -p.h / 2, w, p.h); g.strokeStyle = K.line; g.lineWidth = .07; g.strokeRect(-w / 2, -p.h / 2, w, p.h);
   if (K.x) { g.beginPath(); g.moveTo(-w / 2, -p.h / 2); g.lineTo(w / 2, p.h / 2); g.moveTo(w / 2, -p.h / 2); g.lineTo(-w / 2, p.h / 2); g.stroke() }
   if (p.k === 'glass') { g.fillStyle = '#ffffffa0'; g.fillRect(-w / 2, -p.h / 2, w * .3, p.h * .45) } }
  g.restore() }
 // each zone's picture is cut into TS-pixel tiles (intact pieces and rubble in one layer), made only where something is drawn
 function tileFor(z, i, j) { const k = j * 1000 + i; let t = z.T.get(k); if (!t) { const c = canvas(TS, TS), g = c.getContext('2d'); g.setTransform(ZPX, 0, 0, ZPX, -i * TS, -j * TS); z.T.set(k, t = {c, g, i, j}) } return t }
 function eachTile(z, x, y, r, make, fn) { const i0 = M.max(0, M.floor((x - r) * ZPX / TS)), i1 = M.floor((x + r) * ZPX / TS), j0 = M.max(0, M.floor((y - r) * ZPX / TS)), j1 = M.floor((y + r) * ZPX / TS);
  for (let j = j0; j <= j1; j++) for (let i = i0; i <= i1; i++) { const t = make ? tileFor(z, i, j) : z.T.get(j * 1000 + i); if (t) fn(t.g) } }
 function bake(z) { z.T = new Map(); for (const p of z.P) eachTile(z, p.x, p.y, M.max(p.w, p.h) * .75, true, g => drawPiece(g, p, p.x, p.y, p.a)) }
 function erase(p) { eachTile(p.z, p.x, p.y, M.max(p.w, p.h) * .8, false, g => { g.save(); g.translate(p.x, p.y); g.rotate(p.a); g.globalCompositeOperation = 'destination-out'; g.fillRect(-p.w / 2 - .15, -p.h / 2 - .15, p.w + .4, p.h + .4); g.restore() }) }
 function stamp(z, q, x, y, a) { eachTile(z, x, y, M.max(q.w, q.h) * .75, true, g => { g.globalAlpha = .9; drawPiece(g, q, x, y, a, q.w); g.globalAlpha = 1 }) }

 // ---------------------------------------------------------------- breaking and settling
 function release(p, vx, vy, by) {   // vx, vy in metres per second
  if (p.st !== 0) return; const K = KIND[p.k]; p.st = 1; S.stats.smashed++;
  BY.delete(p.c.handle); world.removeCollider(p.c, false); p.c = null; erase(p);
  const wx = p.z.x / PPM + p.x, wy = p.z.y / PPM + p.y, n = K.shard ? 3 : 1, R = A.R();
  for (let s = 0; s < n; s++) { const sw = n > 1 ? p.w / 3 : p.w, ox = n > 1 ? (s - 1) * sw * M.cos(p.a) : 0, oy = n > 1 ? (s - 1) * sw * M.sin(p.a) : 0;
   const b = world.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(wx + ox, wy + oy).setRotation(p.a).setLinearDamping(2.2).setAngularDamping(2.5)
    .setLinvel(vx * (.7 + M.random() * .4) + (M.random() - .5) * 4, vy * (.7 + M.random() * .4) + (M.random() - .5) * 4).setAngvel((M.random() - .5) * 14));
   world.createCollider((K.round ? RAPIER.ColliderDesc.ball(sw / 2) : RAPIER.ColliderDesc.cuboid(sw / 2, p.h / 2)).setDensity(K.m / (p.w * p.h)).setFriction(.6).setRestitution(.15), b);
   active.push({k: p.k, col: p.col, w: sw, h: p.h, b, z: p.z, t: 0}) }
  // feedback through the game's own effects and recorded sounds
  const gx = wx * PPM, gy = wy * PPM, v = A.vol(gx, gy);
  try { if (K.snd === 'wood' && v > .15) A.sfx.wood(); else if (K.snd === 'wall' && v > .1) A.sfx.wall(M.min(1, .35 + v * .4)); else if (K.snd === 'crash' && v > .15) A.sfx.crash(.3 * v) } catch (e) {}
  try { A.debris(gx, gy, K.shard ? 5 : 3, p.k === 'glass' ? '#dff6ff' : K.col[0], vx * PPM * .3, vy * PPM * .3) } catch (e) {}
  if (by && by.player && R) { smashedMe++; if (smashedMe % 40 === 0) { try { A.pop(gx, gy - 30, 'SMASH x' + smashedMe, '#ffb22e', 1); R.pk.push({x: gx, y: gy, ty: 'cash', rt: 0, once: 1, v: 50 * ((R.o.tier || 0) + 1)}) } catch (e) {} } if (K.m > 1.5) { const cam = A.cam(); cam.sh = M.max(cam.sh, 3) } }
  while (active.length > CAP) settle(active[0]);
 }
 function settle(q, gone) { const i = active.indexOf(q); if (i >= 0) active.splice(i, 1); if (!q.b) return; if (!gone && !q.z) { const t = q.b.translation(); q.z = patchAt(t.x * PPM, t.y * PPM) } if (!gone && q.z) { const t = q.b.translation(), z = q.z, lx = t.x - z.x / PPM, ly = t.y - z.y / PPM; if (lx > -1 && ly > -1 && lx < z.W + 1 && ly < z.H + 1) stamp(z, q, lx, ly, q.b.rotation()) } try { world.removeRigidBody(q.b) } catch (e) {} q.b = null }

 // ---------------------------------------------------------------- each game step
 const box = new Map();
 S.step = dt => {
  if (!world) return; const R = A.R(); if (!R || !R.me) return; const t0 = performance.now(), me = R.me;
  // stream zones round the player
  if ((scanT -= dt) <= 0) { scanT = .5;
   for (const b of R.T.blocks) { if (!OPEN[b.kind] || b.w < 120 || b.h < 120) continue; const dx = M.max(0, M.abs(me.x - (b.x + b.w / 2)) - b.w / 2), dy = M.max(0, M.abs(me.y - (b.y + b.h / 2)) - b.h / 2), d = M.hypot(dx, dy), key = b.id ?? (b.x + ',' + b.y);
    if (d < NEAR && !zones.has(key)) { if (!QB.includes(b)) QB.push(b) } else if (d > FAR && zones.has(key)) { const z = zones.get(key); if (z) dropZone(z); zones.delete(key) } }
   for (const [key, z] of zones) if (z && z.patch && M.hypot(z.x + 120 - me.x, z.y + 120 - me.y) > FAR + 400) { for (const t of z.T.values()) t.c.width = 0; zones.delete(key) }
   S.stats.zones = zones.size }
  if (QB.length) { const b = QB.shift(), key = b.id ?? (b.x + ',' + b.y); if (!zones.has(key)) zones.set(key, buildZone(b)) }
  // kinematic stand-ins for nearby cars
  const seen = new Set();
  for (const c of R.cars) { if ((c.x - me.x) ** 2 + (c.y - me.y) ** 2 > 900 * 900) continue; seen.add(c); let pb = proxies.get(c);
   if (!pb) { const b = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(c.x / PPM, c.y / PPM).setRotation(c.a)); world.createCollider(RAPIER.ColliderDesc.cuboid(c.l / 2 / PPM, (c.w || 22) / 2 / PPM), b); proxies.set(c, pb = b) }
   pb.setNextKinematicTranslation({x: c.x / PPM, y: c.y / PPM}); pb.setNextKinematicRotation(c.a);
   // the plough: whatever frozen piece the car's body (a little longer at speed) overlaps breaks, and the car pays a little speed for it
   const sp = M.hypot(c.vx, c.vy) / PPM; if (sp < 1.5) continue;
   let sh = box.get(c); if (!sh) box.set(c, sh = new RAPIER.Cuboid(1, 1)); sh.halfExtents = {x: c.l / 2 / PPM + .25 + sp * .02, y: (c.w || 22) / 2 / PPM + .15};
   const hits = []; world.intersectionsWithShape({x: c.x / PPM + M.cos(c.a) * sp * .02, y: c.y / PPM + M.sin(c.a) * sp * .02}, c.a, sh, col => { const p = BY.get(col.handle); if (p) hits.push(p); return true });
   for (const p of hits) { release(p, c.vx / PPM * .9, c.vy / PPM * .9, c); const f = 1 - KIND[p.k].slow * (c.player ? 1 : .6); c.vx *= f; c.vy *= f }
   if (sp > 4 && R.T.q) { const rr = c.l / 2 + 6; for (const t of R.T.q('t', c.x - rr, c.y - rr, c.x + rr, c.y + rr)) { if (t.down) continue; if ((t.x - c.x) ** 2 + (t.y - c.y) ** 2 < (c.l * .45 + 5) ** 2) { t.r0 = t.r0 || t.r; fellTree(t, c.vx / PPM, c.vy / PPM, c); c.vx *= .93; c.vy *= .93 } } }
   if (sp > 3) for (const p of near(R, c.x, c.y)) { if (p.dead || (p.ty !== 'bench' && p.ty !== 'bin')) continue; if ((p.x - c.x) ** 2 + (p.y - c.y) ** 2 < (c.l * .5 + p.r) ** 2) { breakProp(p, c.vx / PPM, c.vy / PPM, c); c.vx *= .985; c.vy *= .985 } } }
  for (const [c, b] of proxies) if (!seen.has(c)) { try { world.removeRigidBody(b) } catch (e) {} proxies.delete(c); box.delete(c) }
  // bullets break what they hit
  for (const bl of R.bul) { if (bl.l <= 0) continue; let hit = null; world.intersectionsWithPoint({x: bl.x / PPM, y: bl.y / PPM}, cc => { const p = BY.get(cc.handle); if (p) { hit = p; return false } return true }); if (hit) { release(hit, bl.vx / PPM * .25, bl.vy / PPM * .25, bl.own || null); bl.l = 0; continue }
   if (R.T.q) for (const t of R.T.q('t', bl.x - 8, bl.y - 8, bl.x + 8, bl.y + 8)) { if (t.down || (t.x - bl.x) ** 2 + (t.y - bl.y) ** 2 > 64) continue; t.hp = (t.hp ?? 6) - 1; bl.l = 0; try { A.debris(t.x, t.y, 2, '#4a3524') } catch (e) {} if (t.hp <= 0) { t.r0 = t.r0 || t.r; fellTree(t, bl.vx / PPM * .08, bl.vy / PPM * .08, bl.own) } break }
   if (bl.l > 0) for (const p of near(R, bl.x, bl.y)) { if (p.dead || (p.ty !== 'bench' && p.ty !== 'bin') || (p.x - bl.x) ** 2 + (p.y - bl.y) ** 2 > p.r * p.r) continue; breakProp(p, bl.vx / PPM * .1, bl.vy / PPM * .1, bl.own); bl.l = 0; break } }
  world.timestep = M.min(1 / 30, M.max(1 / 240, dt)); world.step(EQ);
  // a loose piece flying into a frozen one breaks it too
  EQ.drainCollisionEvents((h1, h2, st) => { if (!st) return; let p = BY.get(h1), o = h2; if (!p) { p = BY.get(h2); o = h1 } if (!p) return; const oc = world.getCollider(o), ob = oc && oc.parent(); if (!ob || !ob.isDynamic()) return; const v = ob.linvel(); if (M.hypot(v.x, v.y) * M.min(1, ob.mass() / 1.5 + .2) > 4) PEND.push([p, v.x * .7, v.y * .7]) });
  for (const [p, vx, vy] of PEND) release(p, vx, vy, null); PEND.length = 0;
  for (let i = active.length - 1; i >= 0; i--) { const q = active[i]; q.t += dt; const v = q.b.linvel(); if ((q.t > 3 && v.x * v.x + v.y * v.y < 1) || q.t > 8) settle(q) }
  S.stats.peak = M.max(S.stats.peak, active.length); S.stats.ms += performance.now() - t0; S.stats.steps++;
 };
 // explosions (Dec 12 sweep): frozen pieces in the blast break and fly outward, loose ones get thrown, trees, benches and bins come apart.
 // At most 28 new pieces per blast (40 for the player's Blast move); the moving cap still settles the oldest, so the iPad budget holds.
 let ball = null;
 S.blast = (gx, gy, r, src, cap) => {
  if (!world || !RAPIER) return 0; const R = A.R(); if (!R || !R.me) return 0; if ((gx - R.me.x) ** 2 + (gy - R.me.y) ** 2 > 1400 * 1400) return 0;
  const x = gx / PPM, y = gy / PPM, rm = r / PPM; if (!ball) ball = new RAPIER.Ball(1); ball.radius = rm;
  const hits = []; world.intersectionsWithShape({x, y}, 0, ball, col => { const p = BY.get(col.handle); if (p && p.st === 0) hits.push(p); return hits.length < (cap || 28) });
  for (const p of hits) { const px = p.z.x / PPM + p.x - x, py = p.z.y / PPM + p.y - y, d = M.hypot(px, py) || .1, f = M.max(.25, 1 - d / rm) * 34; release(p, px / d * f, py / d * f, src || null) }
  for (const q of active) { if (!q.b) continue; const t = q.b.translation(), dx = t.x - x, dy = t.y - y, d = M.hypot(dx, dy) || .1; if (d > rm) continue; const f = (1 - d / rm) * 26 * q.b.mass(); q.b.applyImpulse({x: dx / d * f, y: dy / d * f}, true); q.b.setAngvel((M.random() - .5) * 20, true); q.t = 0 }
  if (R.T.q) for (const t of R.T.q('t', gx - r, gy - r, gx + r, gy + r)) { if (t.down || (t.x - gx) ** 2 + (t.y - gy) ** 2 > r * r * .7) continue; const d = M.hypot(t.x - gx, t.y - gy) || 1; t.r0 = t.r0 || t.r; fellTree(t, (t.x - gx) / d * 14, (t.y - gy) / d * 14, src || null) }
  for (const p of near(R, gx, gy)) { if (p.dead || (p.ty !== 'bench' && p.ty !== 'bin') || (p.x - gx) ** 2 + (p.y - gy) ** 2 > r * r) continue; const d = M.hypot(p.x - gx, p.y - gy) || 1; breakProp(p, (p.x - gx) / d * 16, (p.y - gy) / d * 16, src || null) }
  return hits.length };
 // ---------------------------------------------------------------- drawing (game pixels, under the cars)
 S.draw = (cx, cam, vw, vh) => {
  if (!world) return; cx.save(); cx.imageSmoothingEnabled = true;
  const tw = TS / ZPX * PPM; for (const z of zones.values()) { if (!z) continue; const w = z.W * PPM, h = z.H * PPM; if (z.x > cam.x + vw || z.x + w < cam.x - vw || z.y > cam.y + vh || z.y + h < cam.y - vh) continue;
   for (const t of z.T.values()) { const x = z.x + t.i * tw, y = z.y + t.j * tw; if (x > cam.x + vw || x + tw < cam.x - vw || y > cam.y + vh || y + tw < cam.y - vh) continue; cx.drawImage(t.c, x, y, tw, tw) } }
  cx.scale(PPM, PPM); for (const q of active) { const t = q.b.translation(); if (M.abs(t.x * PPM - cam.x) < vw && M.abs(t.y * PPM - cam.y) < vh) drawPiece(cx, q, t.x, t.y, q.b.rotation(), q.w) }
  cx.restore();
 };
 S._z = () => zones; S._fell = (t, vx, vy) => fellTree(t, vx, vy, null);
 S.info = () => ({zones: zones.size, moving: active.length, cap: CAP, smashed: S.stats.smashed, peak: S.stats.peak, pieces: S.stats.pieces, ms: +(S.stats.ms / M.max(1, S.stats.steps)).toFixed(2)});
})();
