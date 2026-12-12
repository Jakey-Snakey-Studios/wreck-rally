// Wreck Rally · Smash Zones (test, Dec 12, 2026). Off unless the page is opened with ?smash=1 (remembered on this
// device; ?smash=0 turns it off). Brings the Physics Lab into Scrap City: open blocks (vacant lots, building sites,
// junkyards, yards, plazas, parks, car lots) fill with fences, brick walls, crate stacks, barrels and market stalls.
// Same tricks as the lab and the PC build:
//  1. FROZEN UNTIL HIT: intact pieces are fixed colliders drawn into one baked picture per block. Zero cost until hit.
//  2. A CAP ON MOVING PIECES: at most CAP move at once; slow ones settle into a rubble picture and leave the physics.
//  3. CARS PLOUGH THROUGH: Wreck Rally keeps its own car handling. Each nearby car has a matching kinematic body that
//     pushes loose pieces, and anything it overlaps at speed breaks, slowing the car a little by the piece's weight.
// Zones are built as you drive near (seeded, so a block always looks the same) and cleared when far behind.
(() => {
 const q = new URLSearchParams(location.search).get('smash');
 let on = false; try { if (q === '1') localStorage.setItem('wr_smash', '1'); if (q === '0') localStorage.removeItem('wr_smash'); on = localStorage.getItem('wr_smash') === '1' } catch (e) { on = q === '1' }
 const S = window.SMASH = {on, ready: false, live: false};
 if (!on) return;
 const M = Math, TAU = M.PI * 2, PPM = 10;            // 10 game pixels per metre (a car is 42 px, about 4.2 m)
 const DEV = window.JSS_DEV || {}, MOBILE = !!(DEV.phone || DEV.tab || matchMedia('(pointer:coarse)').matches);
 const CAP = MOBILE ? 110 : 220, ZPX = MOBILE ? 5 : 7, NEAR = 1500, FAR = 2600;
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
 };
 const OPEN = {vacant: 1, site: 1, junk: 1, yard: 1, lot: 1, plaza: 1, park: 1, gas: 1, court: 1};
 let A = null, world = null, EQ = null, fixedB = null, zones = new Map(), active = [], proxies = new Map(), PEND = [], BY = new Map(), scanT = 0, smashedMe = 0;
 S.stats = {smashed: 0, peak: 0, zones: 0, pieces: 0, ms: 0, steps: 0};

 S.start = api => {
  S.stop(); S.want = api; if (!S.ready) return; const R = api.R(); if (!R || !R.o || !R.o.city || R.o.demo) return;
  A = api; world = new RAPIER.World({x: 0, y: 0}); EQ = new RAPIER.EventQueue(true); fixedB = world.createRigidBody(RAPIER.RigidBodyDesc.fixed());
  smashedMe = 0; S.live = true; scanT = 0;
 };
 S.stop = () => { S.live = false; if (world) { try { world.free() } catch (e) {} } world = null; zones.clear(); active.length = 0; proxies.clear(); BY.clear(); PEND.length = 0 };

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
  const shed = (x, y, w, h) => { wall(x, y, x + w, y); wall(x + w, y, x + w, y + h); wall(x, y + h, x + w * .35, y + h); wall(x + w * .65, y + h, x + w, y + h); wall(x, y, x, y + h); stack(x + 1, y + 1, 2, 2) };
  const k = b.kind, inset = 2.2, x0 = inset, y0 = inset, x1 = W - inset, y1 = H - inset;
  const spots = n => { const o = []; for (let i = 0; i < n * 6 && o.length < n; i++) { const x = rn(x0 + 4, x1 - 8), y = rn(y0 + 4, y1 - 8); if (o.every(q => M.hypot(q[0] - x, q[1] - y) > 9)) o.push([x, y]) } return o };
  if (k === 'yard' || k === 'park') {   // picket fence round the edge with gates, a garden shed in yards
   const gx = (x1 - x0) * rn(.3, .6) + x0, gy = (y1 - y0) * rn(.3, .6) + y0;
   fence(x0, y0, gx - 2.5, y0); fence(gx + 2.5, y0, x1, y0); fence(x0, y1, x1, y1); fence(x0, y0, x0, gy - 2.5); fence(x0, gy + 2.5, x0, y1); fence(x1, y0, x1, y1);
   if (k === 'yard' && W > 16 && H > 14) shed(x1 - 9, y1 - 8, 6, 5);
   for (const [x, y] of spots(k === 'park' ? 2 : 1)) stall(x + 2, y + 2);
  } else if (k === 'plaza' || k === 'court') {   // market day: stalls in rows, planters and crates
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
 function dropZone(z) { for (const p of z.P) if (p.st === 0 && p.c) { BY.delete(p.c.handle); try { world.removeCollider(p.c, false) } catch (e) {} } for (const q of active.slice()) if (q.z === z) settle(q, true); if (z.cv) z.cv.width = 0; if (z.rub) z.rub.width = 0; S.stats.pieces -= z.P.length }

 // ---------------------------------------------------------------- baked pictures per zone
 function canvas(w, h) { const c = document.createElement('canvas'); c.width = M.max(1, M.ceil(w)); c.height = M.max(1, M.ceil(h)); return c }
 function drawPiece(g, p, x, y, a, w = p.w) { const K = KIND[p.k]; g.save(); g.translate(x, y); g.rotate(a);
  if (K.round) { g.fillStyle = '#0006'; g.beginPath(); g.arc(.12, .16, w / 2, 0, TAU); g.fill(); g.fillStyle = p.col; g.beginPath(); g.arc(0, 0, w / 2, 0, TAU); g.fill(); if (K.line !== '#0000') { g.strokeStyle = K.line; g.lineWidth = .08; g.stroke(); g.beginPath(); g.arc(0, 0, w / (K.ring ? 4.5 : 3.2), 0, TAU); if (K.ring) { g.fillStyle = '#0a0a0a'; g.fill() } else g.stroke() } }
  else { g.fillStyle = '#0006'; g.fillRect(-w / 2 + .12, -p.h / 2 + .16, w, p.h); g.fillStyle = p.col; g.fillRect(-w / 2, -p.h / 2, w, p.h); g.strokeStyle = K.line; g.lineWidth = .07; g.strokeRect(-w / 2, -p.h / 2, w, p.h);
   if (K.x) { g.beginPath(); g.moveTo(-w / 2, -p.h / 2); g.lineTo(w / 2, p.h / 2); g.moveTo(w / 2, -p.h / 2); g.lineTo(-w / 2, p.h / 2); g.stroke() }
   if (p.k === 'glass') { g.fillStyle = '#ffffffa0'; g.fillRect(-w / 2, -p.h / 2, w * .3, p.h * .45) } }
  g.restore() }
 function bake(z) { z.cv = canvas(z.W * ZPX, z.H * ZPX); const g = z.cv.getContext('2d'); g.scale(ZPX, ZPX); for (const p of z.P) drawPiece(g, p, p.x, p.y, p.a); z.g = g;
  z.rub = canvas(z.W * ZPX, z.H * ZPX); z.gr = z.rub.getContext('2d'); z.gr.scale(ZPX, ZPX) }
 function erase(p) { const g = p.z.g; g.save(); g.translate(p.x, p.y); g.rotate(p.a); g.globalCompositeOperation = 'destination-out'; g.fillRect(-p.w / 2 - .15, -p.h / 2 - .15, p.w + .4, p.h + .4); g.restore() }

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
 function settle(q, gone) { const i = active.indexOf(q); if (i >= 0) active.splice(i, 1); if (!q.b) return; if (!gone) { const t = q.b.translation(), z = q.z, g = z.gr; g.globalAlpha = .9; drawPiece(g, q, t.x - z.x / PPM, t.y - z.y / PPM, q.b.rotation(), q.w); g.globalAlpha = 1 } try { world.removeRigidBody(q.b) } catch (e) {} q.b = null }

 // ---------------------------------------------------------------- each game step
 const box = new Map();
 S.step = dt => {
  if (!world) return; const R = A.R(); if (!R || !R.me) return; const t0 = performance.now(), me = R.me;
  // stream zones round the player
  if ((scanT -= dt) <= 0) { scanT = .5;
   for (const b of R.T.blocks) { if (!OPEN[b.kind] || b.w < 120 || b.h < 120) continue; const dx = M.max(0, M.abs(me.x - (b.x + b.w / 2)) - b.w / 2), dy = M.max(0, M.abs(me.y - (b.y + b.h / 2)) - b.h / 2), d = M.hypot(dx, dy), key = b.id ?? (b.x + ',' + b.y);
    if (d < NEAR && !zones.has(key)) { const z = buildZone(b); zones.set(key, z) } else if (d > FAR && zones.has(key)) { const z = zones.get(key); if (z) dropZone(z); zones.delete(key) } }
   S.stats.zones = zones.size }
  // kinematic stand-ins for nearby cars
  const seen = new Set();
  for (const c of R.cars) { if ((c.x - me.x) ** 2 + (c.y - me.y) ** 2 > 900 * 900) continue; seen.add(c); let pb = proxies.get(c);
   if (!pb) { const b = world.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(c.x / PPM, c.y / PPM).setRotation(c.a)); world.createCollider(RAPIER.ColliderDesc.cuboid(c.l / 2 / PPM, (c.w || 22) / 2 / PPM), b); proxies.set(c, pb = b) }
   pb.setNextKinematicTranslation({x: c.x / PPM, y: c.y / PPM}); pb.setNextKinematicRotation(c.a);
   // the plough: whatever frozen piece the car's body (a little longer at speed) overlaps breaks, and the car pays a little speed for it
   const sp = M.hypot(c.vx, c.vy) / PPM; if (sp < 1.5) continue;
   let sh = box.get(c); if (!sh) box.set(c, sh = new RAPIER.Cuboid(1, 1)); sh.halfExtents = {x: c.l / 2 / PPM + .25 + sp * .02, y: (c.w || 22) / 2 / PPM + .15};
   const hits = []; world.intersectionsWithShape({x: c.x / PPM + M.cos(c.a) * sp * .02, y: c.y / PPM + M.sin(c.a) * sp * .02}, c.a, sh, col => { const p = BY.get(col.handle); if (p) hits.push(p); return true });
   for (const p of hits) { release(p, c.vx / PPM * .9, c.vy / PPM * .9, c); const f = 1 - KIND[p.k].slow * (c.player ? 1 : .6); c.vx *= f; c.vy *= f } }
  for (const [c, b] of proxies) if (!seen.has(c)) { try { world.removeRigidBody(b) } catch (e) {} proxies.delete(c); box.delete(c) }
  // bullets break what they hit
  for (const bl of R.bul) { if (bl.l <= 0) continue; let hit = null; world.intersectionsWithPoint({x: bl.x / PPM, y: bl.y / PPM}, cc => { const p = BY.get(cc.handle); if (p) { hit = p; return false } return true }); if (hit) { release(hit, bl.vx / PPM * .25, bl.vy / PPM * .25, bl.own || null); bl.l = 0 } }
  world.timestep = M.min(1 / 30, M.max(1 / 240, dt)); world.step(EQ);
  // a loose piece flying into a frozen one breaks it too
  EQ.drainCollisionEvents((h1, h2, st) => { if (!st) return; let p = BY.get(h1), o = h2; if (!p) { p = BY.get(h2); o = h1 } if (!p) return; const oc = world.getCollider(o), ob = oc && oc.parent(); if (!ob || !ob.isDynamic()) return; const v = ob.linvel(); if (M.hypot(v.x, v.y) * M.min(1, ob.mass() / 1.5 + .2) > 4) PEND.push([p, v.x * .7, v.y * .7]) });
  for (const [p, vx, vy] of PEND) release(p, vx, vy, null); PEND.length = 0;
  for (let i = active.length - 1; i >= 0; i--) { const q = active[i]; q.t += dt; const v = q.b.linvel(); if ((q.t > 3 && v.x * v.x + v.y * v.y < 1) || q.t > 8) settle(q) }
  S.stats.peak = M.max(S.stats.peak, active.length); S.stats.ms += performance.now() - t0; S.stats.steps++;
 };
 // ---------------------------------------------------------------- drawing (game pixels, under the cars)
 S.draw = (cx, cam, vw, vh) => {
  if (!world) return; cx.save(); cx.imageSmoothingEnabled = true;
  for (const z of zones.values()) { if (!z) continue; const w = z.W * PPM, h = z.H * PPM; if (z.x > cam.x + vw || z.x + w < cam.x - vw || z.y > cam.y + vh || z.y + h < cam.y - vh) continue; cx.drawImage(z.rub, z.x, z.y, w, h); cx.drawImage(z.cv, z.x, z.y, w, h) }
  cx.scale(PPM, PPM); for (const q of active) { const t = q.b.translation(); if (M.abs(t.x * PPM - cam.x) < vw && M.abs(t.y * PPM - cam.y) < vh) drawPiece(cx, q, t.x, t.y, q.b.rotation(), q.w) }
  cx.restore();
 };
 S.info = () => ({zones: zones.size, moving: active.length, cap: CAP, smashed: S.stats.smashed, peak: S.stats.peak, pieces: S.stats.pieces, ms: +(S.stats.ms / M.max(1, S.stats.steps)).toFixed(2)});
})();
