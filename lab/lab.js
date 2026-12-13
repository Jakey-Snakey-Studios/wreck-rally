// Wreck Rally · Physics Lab (Dec 12, 2026)
// A test block of town for the PC game's destruction feel on iPad and iPhone. Three tricks, the same as the Godot build:
//  1. FROZEN UNTIL HIT: every wall brick, fence board, window pane and roof panel is a fixed collider drawn into one baked
//     picture. It costs nothing until something hits it; then it becomes a real physics piece.
//  2. A CAP ON MOVING PIECES: at most CAP pieces move at once. A piece that has slowed down (or the oldest, when the cap is
//     hit) settles: it is stamped into the rubble picture and its physics body is removed.
//  3. A PLOUGH: at speed, pieces just ahead of the car's nose break before the car touches them, so it smashes through
//     instead of stopping dead.
import RAPIER from './rapier2d.mjs';

const M = Math, TAU = M.PI * 2, rnd = (a, b) => a + M.random() * (b - a), clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const DEV = window.JSS_DEV || {dpr: M.min(2, devicePixelRatio || 1), phone: false, tab: false};
const MOBILE = !!(DEV.phone || DEV.tab || matchMedia('(pointer:coarse)').matches);
const CAP = MOBILE ? 110 : 260;          // moving pieces at once
const SETTLE_T = 3.2;                     // seconds before a slow piece settles into rubble
const PX = 4;                             // baked pictures: pixels per metre
const WW = 220, WH = 150;                 // town size in metres
const $ = id => document.getElementById(id);
const cv = $('cv'), g = cv.getContext('2d');
let W = 0, H = 0, DPR = DEV.dpr || 1;

// ---------------------------------------------------------------- pictures
const load = src => new Promise(r => { const i = new Image(); i.onload = () => r(i); i.onerror = () => r(null); i.src = src });
function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c }
let IMG = {};

// ---------------------------------------------------------------- town layout (metres; x right, y down)
const ROADS = [[0, 62, WW, 14], [96, 0, 14, WH]];            // x, y, w, h
const PIECES = [];                                         // every breakable piece
const KIND = {
 brick: {col: ['#9a4b34', '#a5543a', '#8c4330'], m: 2.2, hp: 5, line: '#5a2a1c', snd: 'brick'},
 board: {col: ['#e9e2d2', '#f1ebdd', '#ddd5c3'], m: .5, hp: 1, line: '#9c9484', snd: 'wood'},
 post: {col: ['#cfc7b4'], m: .8, hp: 2, line: '#8a826f', snd: 'wood'},
 glass: {col: ['#8fd3f0cc', '#a8e2f8cc'], m: .3, hp: .5, line: '#e9fbff', snd: 'glass', shard: 1},
 pier: {col: ['#7d7a75', '#86837d'], m: 3, hp: 7, line: '#4a4844', snd: 'brick'},
 roof: {col: ['#5b5f66', '#646870', '#565a61'], m: 1.6, hp: 4, line: '#33363b', snd: 'metal', over: 1},
 roofR: {col: ['#8a3b2e', '#93412f', '#7f3528'], m: 1.6, hp: 4, line: '#4c1f17', snd: 'wood', over: 1},
 crate: {col: ['#b07a44', '#a56f3b'], m: .9, hp: 2, line: '#6b4421', snd: 'wood'},
 awning: {col: ['#d63a3a', '#f2efe8'], m: .4, hp: 1, line: '#7a1f1f', snd: 'cloth'},
 fruit: {col: ['#f2a03a', '#e0452e', '#9bd04a', '#f2d24a'], m: .15, hp: .2, line: '#0000', snd: 'soft', round: 1},
 barrel: {col: ['#2f6fb0', '#c43a2a'], m: 1.2, hp: 3, line: '#1a1a1a', snd: 'metal', round: 1},
 sign: {col: ['#f4c21b'], m: .6, hp: 1.5, line: '#7a5f00', snd: 'metal'},
};
function piece(k, x, y, w, h, a = 0, col) { const K = KIND[k]; PIECES.push({k, x, y, w, h, a, col: col || K.col[(PIECES.length * 7 + (x * 3 | 0)) % K.col.length], hp: K.hp, st: 0, b: null, t: 0}) }
// a run of pieces along a line
function run(k, x0, y0, x1, y1, len, thick, gap = .05) { const L = M.hypot(x1 - x0, y1 - y0), n = M.max(1, M.round(L / (len + gap))), a = M.atan2(y1 - y0, x1 - x0), sl = L / n;
 for (let i = 0; i < n; i++) { const t = (i + .5) / n; piece(k, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, sl - gap, thick, a) } }
function brickWall(x0, y0, x1, y1) { run('brick', x0, y0, x1, y1, 1.1, .45, .06) }
function fence(x0, y0, x1, y1) { const L = M.hypot(x1 - x0, y1 - y0), n = M.round(L / 2.4); for (let i = 0; i <= n; i++) { const t = i / n; piece('post', x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, .3, .3) }
 run('board', x0, y0, x1, y1, .55, .16, .1) }
// a shed or house seen from above: walls round the edge, a roof of panels you can break through
function building(x, y, w, h, roof = 'roof', wall = 'brick') { const tW = wall === 'brick' ? brickWall : (a, b, c, d) => run(wall, a, b, c, d, 1.1, .45, .06);
 tW(x, y, x + w, y); tW(x + w, y, x + w, y + h); tW(x + w, y + h, x, y + h); tW(x, y + h, x, y);
 const nx = M.max(2, M.round(w / 2.2)), ny = M.max(2, M.round(h / 2.2)), pw = (w - .9) / nx, ph = (h - .9) / ny;
 for (let i = 0; i < nx; i++) for (let j = 0; j < ny; j++) piece(roof, x + .45 + pw * (i + .5), y + .45 + ph * (j + .5), pw - .04, ph - .04) }
// a shop front: brick piers with glass panes between, a sign band and stock inside
function shop(x, y, w, d) { const n = M.round(w / 4); for (let i = 0; i <= n; i++) piece('pier', x + w * i / n, y, .8, .8);
 for (let i = 0; i < n; i++) { const x0 = x + w * i / n + .4, x1 = x + w * (i + 1) / n - .4; run('glass', x0, y, x1, y, .9, .14, .02) }
 run('sign', x, y - .9, x + w, y - .9, 1.6, .35, .05); brickWall(x, y, x, y - d); brickWall(x + w, y, x + w, y - d); brickWall(x, y - d, x + w, y - d);
 for (let i = 0; i < n * 2; i++) for (let j = 0; j < 3; j++) piece('crate', x + 1.5 + i * (w - 3) / (n * 2), y - 2.5 - j * 1.6, .9, .9, rnd(-.2, .2)) }
function stall(x, y) { run('awning', x - 2, y - 1.4, x + 2, y - 1.4, .7, .5, .05); run('awning', x - 2, y - .8, x + 2, y - .8, .7, .5, .05); run('crate', x - 1.8, y, x + 1.8, y, .8, .7, .1);
 for (let i = 0; i < 8; i++) piece('fruit', x + rnd(-1.6, 1.6), y + rnd(-.25, .25), .3, .3) }
function crateStack(x, y, n) { for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) piece('crate', x + i * 1.05, y + j * 1.05, 1, 1) }
function buildTown() {
 PIECES.length = 0;
 // north-west: houses with picket fences
 for (let i = 0; i < 3; i++) { const hx = 8 + i * 29; building(hx, 18, 16, 12, 'roofR', 'board'); fence(hx - 3, 50, hx + 22, 50); fence(hx - 3, 12, hx - 3, 50); }
 // north-east: a strip of shops on the main road
 shop(116, 58, 20, 12); shop(140, 58, 20, 12); shop(164, 58, 24, 12);
 for (let i = 0; i < 4; i++) stall(124 + i * 18, 32);
 // south: a warehouse, brick walls, a crate yard and barrels
 building(14, 86, 30, 20, 'roof'); building(54, 92, 26, 16, 'roof');
 brickWall(10, 120, 86, 120); brickWall(10, 140, 86, 140);
 crateStack(118, 92, 5); crateStack(140, 98, 4); for (let i = 0; i < 18; i++) piece('barrel', 166 + (i % 6) * 1.6, 92 + M.floor(i / 6) * 1.6, 1.1, 1.1);
 building(160, 112, 24, 18, 'roofR'); fence(116, 132, 150, 132); brickWall(196, 84, 196, 146);
}

// ---------------------------------------------------------------- physics
const ROOFS = [];   // roof panels are overhead: no collider; a car driving under one at speed knocks it off
const G_CAR = 0x0001ffff, G_ROOF = 0x00040006;   // roof debris hits other debris, never the car
let world, car, carCol, PI_BY_COL = new Map(), active = [], stats = {smashed: 0, frames: 0, physMs: 0, peakActive: 0};
const CAR = {L: 4.4, W: 2.0, mass: 1500};
async function initPhys() {
 await RAPIER.init();
 world = new RAPIER.World({x: 0, y: 0});
 // town edges
 const edge = (x, y, w, h) => world.createCollider(RAPIER.ColliderDesc.cuboid(w / 2, h / 2).setTranslation(x + w / 2, y + h / 2));
 edge(-2, -2, WW + 4, 2); edge(-2, WH, WW + 4, 2); edge(-2, 0, 2, WH); edge(WW, 0, 2, WH);
 // pieces: fixed colliders on one fixed body (frozen until hit)
 const fixedB = world.createRigidBody(RAPIER.RigidBodyDesc.fixed());
 PI_BY_COL.clear();
 ROOFS.length = 0;
 for (const p of PIECES) { const K = KIND[p.k]; if (K.over) { ROOFS.push(p); continue } const d = (K.round ? RAPIER.ColliderDesc.ball(p.w / 2) : RAPIER.ColliderDesc.cuboid(p.w / 2, p.h / 2)).setTranslation(p.x, p.y).setRotation(p.a).setActiveEvents(RAPIER.ActiveEvents.COLLISION_EVENTS);
  p.c = world.createCollider(d, fixedB); PI_BY_COL.set(p.c.handle, p) }
 // the car
 const bd = RAPIER.RigidBodyDesc.dynamic().setTranslation(103, 140).setRotation(-M.PI / 2).setLinearDamping(.25).setAngularDamping(4).setCcdEnabled(true);
 car = world.createRigidBody(bd); carCol = world.createCollider(RAPIER.ColliderDesc.cuboid(CAR.L / 2, CAR.W / 2).setCollisionGroups(0x0001fffb).setDensity(CAR.mass / (CAR.L * CAR.W)).setFriction(.3).setActiveEvents(RAPIER.ActiveEvents.COLLISION_EVENTS), car);
}
// a frozen piece becomes a real physics piece
function release(p, vx, vy, spin) {
 if (p.st !== 0) return; const K = KIND[p.k]; p.st = 1; p.t = 0; stats.smashed++;
 if (p.c) { world.removeCollider(p.c, false); PI_BY_COL.delete(p.c.handle) } eraseIntact(p);
 const shards = K.shard ? 3 : 1;
 for (let s = 0; s < shards; s++) {
  const q = s === 0 ? p : {k: p.k, w: p.w / 2, h: p.h, col: p.col, st: 1, t: 0};
  const ox = shards > 1 ? (s - 1) * p.w / 3 * M.cos(p.a) : 0, oy = shards > 1 ? (s - 1) * p.w / 3 * M.sin(p.a) : 0;
  const b = world.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(p.x + ox, p.y + oy).setRotation(p.a).setLinearDamping(2.2).setAngularDamping(2.5).setLinvel(vx * rnd(.7, 1.1) + rnd(-2, 2), vy * rnd(.7, 1.1) + rnd(-2, 2)).setAngvel(spin + rnd(-6, 6)));
  const sw = shards > 1 ? p.w / 3 : p.w;
  const cd = (K.round ? RAPIER.ColliderDesc.ball(sw / 2) : RAPIER.ColliderDesc.cuboid(sw / 2, p.h / 2)).setDensity(K.m / (p.w * p.h)).setFriction(.6).setRestitution(.15); if (K.over) cd.setCollisionGroups(G_ROOF); world.createCollider(cd, b);
  q.b = b; q.sw = sw; active.push(q) }
 dust(p.x, p.y, K.shard ? '#dff6ff' : K.col[0], K.shard ? 6 : 4); hitSound(K.snd, p.x, p.y);
 while (active.length > CAP) settle(active[0]);
}
// a moving piece settles: stamped into the rubble picture, physics body removed
function settle(q) { const i = active.indexOf(q); if (i >= 0) active.splice(i, 1); if (!q.b) return; const t = q.b.translation(), a = q.b.rotation();
 stampRubble(q, t.x, t.y, a); world.removeRigidBody(q.b); q.b = null; q.st = 2 }

// ---------------------------------------------------------------- input
const inp = {thr: 0, steer: 0, brake: 0, hb: 0}, keys = {};
addEventListener('keydown', e => { keys[e.code] = 1; if (e.code === 'KeyR') resetCar() });
addEventListener('keyup', e => { keys[e.code] = 0 });
const touch = {stick: null, gas: 0, brake: 0};
function bindTouch() {
 const st = $('stick'), knob = $('knob');
 const pos = e => { const r = st.getBoundingClientRect(), x = clamp((e.clientX - (r.left + r.width / 2)) / (r.width / 2), -1, 1); knob.style.transform = `translateX(${x * r.width * .32}px)`; touch.stick = x };
 st.addEventListener('pointerdown', e => { st.setPointerCapture(e.pointerId); pos(e) }); st.addEventListener('pointermove', e => { if (touch.stick !== null) pos(e) });
 const end = () => { touch.stick = null; knob.style.transform = '' }; st.addEventListener('pointerup', end); st.addEventListener('pointercancel', end);
 for (const [id, k] of [['gas', 'gas'], ['brk', 'brake']]) { const b = $(id); b.addEventListener('pointerdown', e => { b.setPointerCapture(e.pointerId); touch[k] = 1; b.classList.add('on') }); const up = () => { touch[k] = 0; b.classList.remove('on') }; b.addEventListener('pointerup', up); b.addEventListener('pointercancel', up) }
}
function readInput() {
 const gp = navigator.getGamepads ? [...navigator.getGamepads()].find(p => p) : null;
 let thr = (keys.KeyW || keys.ArrowUp ? 1 : 0) + touch.gas, brk = (keys.KeyS || keys.ArrowDown ? 1 : 0) + touch.brake, st = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0);
 if (touch.stick !== null) st = touch.stick; if (MOBILE && touch.stick === null && !touch.brake && $('auto').checked) thr = M.max(thr, 1);
 if (gp) { if (M.abs(gp.axes[0]) > .15) st = gp.axes[0]; thr = M.max(thr, gp.buttons[7] ? gp.buttons[7].value : 0); brk = M.max(brk, gp.buttons[6] ? gp.buttons[6].value : 0) }
 inp.thr = clamp(thr, 0, 1); inp.brake = clamp(brk, 0, 1); inp.steer = clamp(st, -1, 1); inp.hb = keys.Space ? 1 : 0 }
function resetCar() { car.setTranslation({x: 103, y: 140}, true); car.setRotation(-M.PI / 2, true); car.setLinvel({x: 0, y: 0}, true); car.setAngvel(0, true) }

// ---------------------------------------------------------------- driving (arcade, like Wreck Rally)
const TOP = 30, ACC = 15;
function drive(dt) {
 const a = car.rotation(), fx = M.cos(a), fy = M.sin(a), v = car.linvel(), vf = v.x * fx + v.y * fy, vs = -v.x * fy + v.y * fx, m = car.mass();
 let F = 0; if (inp.thr > 0) F = ACC * inp.thr * M.max(0, 1 - M.max(0, vf) / TOP); if (inp.brake > 0) F -= vf > .5 ? 22 * inp.brake : 9 * inp.brake * M.max(0, 1 + vf / (TOP * .4));
 if (!inp.thr && !inp.brake) F = -M.sign(vf) * M.min(M.abs(vf) / dt, 2.5);
 // side grip: kill most sideways speed each step (less with the handbrake, for drifts)
 const grip = inp.hb ? 2.5 : 11, ls = -vs * M.min(1, grip * dt);
 car.applyImpulse({x: (fx * F * dt + -fy * ls) * m, y: (fy * F * dt + fx * ls) * m}, true);
 const sp = M.abs(vf), turn = inp.steer * M.min(1, sp / 5) * (vf < -.5 ? -1 : 1) * (2.6 - 1.1 * M.min(1, sp / TOP)) * (inp.hb ? 1.4 : 1);
 const w = car.angvel(); car.setAngvel(w + (turn - w) * M.min(1, 12 * dt), true);
}
// the plough: at speed, frozen pieces just ahead of the nose break before the car reaches them
const _ray = {x: 0, y: 0};
function plough() {
 const a = car.rotation(), t = car.translation(), v = car.linvel(), sp = M.hypot(v.x, v.y); if (sp < 6) return;
 const fx = M.cos(a), fy = M.sin(a), reach = CAR.L / 2 + .35 + sp * .02, cx = t.x + fx * reach, cy = t.y + fy * reach;
 const shape = new RAPIER.Cuboid(.6 + sp * .012, CAR.W / 2 + .25);
 const hits = []; world.intersectionsWithShape({x: cx, y: cy}, a, shape, col => { const p = PI_BY_COL.get(col.handle); if (p && sp > hardness(p) * 1.15) hits.push(p); return true });
 for (const p of hits) release(p, v.x * .9, v.y * .9, rnd(-4, 4));
 // roofs: anything overhead within reach of the car's body gets knocked off
 const rr = (CAR.L / 2 + .6) ** 2; for (const p of ROOFS) { if (p.st !== 0) continue; const dx = p.x - t.x, dy = p.y - t.y; if (dx * dx + dy * dy < rr) release(p, v.x * rnd(.4, .8), v.y * rnd(.4, .8), rnd(-6, 6)) }
}
const hardness = p => M.sqrt(KIND[p.k].hp) * 3.2;   // km/h-ish feel: glass breaks at a crawl, brick piers need real speed
// collision events: anything moving that hits a frozen piece hard enough breaks it (cars, flying bricks, barrels)
const evq = () => world && new RAPIER.EventQueue(true);
let EQ = null;
function events() {
 EQ.drainCollisionEvents((h1, h2, started) => { if (!started) return; let p = PI_BY_COL.get(h1), o = h2; if (!p) { p = PI_BY_COL.get(h2); o = h1 } if (!p) return;
  const oc = world.getCollider(o); const ob = oc && oc.parent(); if (!ob || !ob.isDynamic()) return; const v = ob.linvel(), sp = M.hypot(v.x, v.y), mass = ob.mass();
  if (sp * M.min(1, mass / 400 + .25) > hardness(p)) { PEND.push([p, v.x * .8, v.y * .8, ob === car ? sp : 0]) } });
 // released after the event queue is drained (changing the world inside the drain is not allowed)
 for (const [p, vx, vy, csp] of PEND) { release(p, vx, vy, rnd(-5, 5)); if (csp) { shake(M.min(.6, csp / 40)); const v = car.linvel(); car.setLinvel({x: v.x * .97, y: v.y * .97}, true) } } PEND.length = 0;
}
const PEND = [];

// ---------------------------------------------------------------- baked pictures: ground, intact town, rubble
let GROUND, INTACT, RUBBLE, gI, gR;
function bakeGround() {
 GROUND = canvas(WW * PX, WH * PX); const q = GROUND.getContext('2d'); q.scale(PX, PX);
 const pat = (img, s) => { if (!img) return '#555'; const p = q.createPattern(img, 'repeat'); p.setTransform(new DOMMatrix().scale(s / img.width, s / img.width)); return p };
 q.fillStyle = pat(IMG.grass, 12); q.fillRect(0, 0, WW, WH);
 q.fillStyle = pat(IMG.conc, 6); q.fillRect(108, 70, 112, 80); q.fillRect(4, 80, 90, 66); q.fillRect(110, 20, 100, 40);
 q.fillStyle = pat(IMG.asph, 10); for (const [x, y, w, h] of ROADS) q.fillRect(x, y, w, h);
 q.strokeStyle = '#f2d24a'; q.lineWidth = .25; q.setLineDash([3, 3]); q.beginPath(); q.moveTo(0, 69); q.lineTo(WW, 69); q.moveTo(103, 0); q.lineTo(103, WH); q.stroke(); q.setLineDash([]);
 q.fillStyle = '#e8e8e8'; for (let i = 0; i < 6; i++) { q.fillRect(97 + i * 2.2, 58.5, 1.2, 3); q.fillRect(97 + i * 2.2, 76.5, 1.2, 3) }
 // painted light: soft shade under every building and wall, baked once
 q.fillStyle = '#00000038'; q.filter = 'blur(2px)';
 for (const p of PIECES) if (p.k === 'brick' || p.k === 'pier' || p.k === 'roof' || p.k === 'roofR') { q.save(); q.translate(p.x + .5, p.y + .6); q.rotate(p.a); q.fillRect(-p.w / 2, -p.h / 2, p.w, p.h); q.restore() }
 q.filter = 'none';
}
function drawPiece(q, p, x, y, a, w = p.w) { const K = KIND[p.k]; q.save(); q.translate(x, y); q.rotate(a); q.fillStyle = p.col;
 if (K.round) { q.beginPath(); q.arc(0, 0, w / 2, 0, TAU); q.fill(); if (K.line !== '#0000') { q.strokeStyle = K.line; q.lineWidth = .08; q.stroke(); q.beginPath(); q.arc(0, 0, w / 4, 0, TAU); q.stroke() } }
 else { q.fillRect(-w / 2, -p.h / 2, w, p.h); q.strokeStyle = K.line; q.lineWidth = .07; q.strokeRect(-w / 2, -p.h / 2, w, p.h);
  if (p.k === 'roof' || p.k === 'roofR') { q.globalAlpha = .25; q.fillStyle = '#000'; for (let i = -w / 2 + .35; i < w / 2; i += .5) q.fillRect(i, -p.h / 2, .06, p.h); q.globalAlpha = 1 }
  if (p.k === 'crate') { q.beginPath(); q.moveTo(-w / 2, -p.h / 2); q.lineTo(w / 2, p.h / 2); q.moveTo(w / 2, -p.h / 2); q.lineTo(-w / 2, p.h / 2); q.stroke() }
  if (p.k === 'glass') { q.fillStyle = '#ffffff90'; q.fillRect(-w / 2, -p.h / 2, w * .3, p.h * .4) } }
 q.restore() }
function bakeIntact() { INTACT = canvas(WW * PX, WH * PX); gI = INTACT.getContext('2d'); gI.scale(PX, PX); for (const p of PIECES) drawPiece(gI, p, p.x, p.y, p.a);
 RUBBLE = canvas(WW * PX, WH * PX); gR = RUBBLE.getContext('2d'); gR.scale(PX, PX) }
function eraseIntact(p) { gI.save(); gI.translate(p.x, p.y); gI.rotate(p.a); gI.globalCompositeOperation = 'destination-out'; const r = KIND[p.k].round; gI.fillRect(-p.w / 2 - .12, -p.h / 2 - .12, p.w + .24, p.h + .24); gI.restore() }
function stampRubble(q, x, y, a) { gR.globalAlpha = .92; drawPiece(gR, q, x, y, a, q.sw || q.w); gR.globalAlpha = 1 }

// ---------------------------------------------------------------- effects (pooled)
const FX = []; for (let i = 0; i < 160; i++) FX.push({t: 0});
let fxI = 0, shk = 0;
function dust(x, y, col, n) { for (let i = 0; i < n; i++) { const f = FX[fxI = (fxI + 1) % FX.length]; Object.assign(f, {x, y, vx: rnd(-3, 3), vy: rnd(-3, 3), t: rnd(.4, .9), T: .9, r: rnd(.4, 1.1), col}) } }
function shake(s) { shk = M.max(shk, s) }
// sounds: Wreck Rally's own recorded effects, never synthesized. Wall and crash hits come from the game's sprite (sfx3.mp3) at the
// same offsets the game uses (FXI in index.html); wood is the game's own recorded wood sample (window.SND.wood, copied to wood.mp3).
// Glass, barrels and metal use the crash takes, like smash.js does in the game.
const FXI = {crash1: [2.61, 0.2865], crash2: [3.0465, 0.3497], crash3: [3.5462, 0.8], wall: [5.4828, 0.55], thud: [6.1828, 0.3]};
const SNDMAP = {brick: [['wall'], .75, .1], glass: [['crash1', 'crash2'], .55, .07], metal: [['crash2', 'crash3'], .6, .07],
 wood: [['wood'], .55, .12], cloth: [['thud'], .3, .12], soft: [['thud'], .22, .12]};   // kind: [takes, volume, min gap in s]
let AC = null, MG = null, FXB = null, WOODB = null, sndOn = true;
const SLAST = {}; let sVoices = [];
function audioUnlock() { if (AC) { if (AC.state === 'suspended') AC.resume(); return } const C = window.AudioContext || window.webkitAudioContext; if (!C) return;
 AC = new C(); MG = AC.createGain(); MG.gain.value = .8; MG.connect(AC.destination);
 const ld = (u, f) => fetch(u).then(r => r.ok ? r.arrayBuffer() : Promise.reject()).then(b => AC.decodeAudioData(b, f, () => {})).catch(() => {});
 ld('../sfx3.mp3', b => FXB = b); ld('wood.mp3', b => WOODB = b) }
for (const ev of ['pointerdown', 'keydown']) addEventListener(ev, audioUnlock, {passive: true});
function hitSound(kind, x, y) { const S = SNDMAP[kind]; if (!S || !AC || !sndOn) return; const now = AC.currentTime;
 if (now - (SLAST[kind] || -9) < S[2]) return; sVoices = sVoices.filter(t => t > now); if (sVoices.length >= 8) return;   // at most 8 at once
 let v = S[1]; if (car && x !== undefined) { const t = car.translation(); v *= clamp(1.15 - M.hypot(x - t.x, y - t.y) / 60, .15, 1) }
 const take = S[0][M.random() * S[0].length | 0], s = AC.createBufferSource(), gn = AC.createGain(); let dur;
 if (take === 'wood') { if (!WOODB) return; s.buffer = WOODB; dur = WOODB.duration } else { if (!FXB) return; s.buffer = FXB; dur = FXI[take][1] + .05 }
 const rate = rnd(.9, 1.12); s.playbackRate.value = rate; gn.gain.value = v; s.connect(gn); gn.connect(MG);
 try { if (take === 'wood') s.start(now); else s.start(now, M.max(0, FXI[take][0] - .02), dur) } catch (e) { return }
 SLAST[kind] = now; sVoices.push(now + dur / rate) }

// ---------------------------------------------------------------- camera and drawing
let CAM = {x: 103, y: 120, z: 9};
function resize() { const w = innerWidth, h = innerHeight; if (w === W && h === H) return; W = w; H = h; cv.width = M.round(W * DPR); cv.height = M.round(H * DPR); cv.style.width = W + 'px'; cv.style.height = H + 'px' }
function draw(dt) {
 const t = car.translation(), v = car.linvel(), sp = M.hypot(v.x, v.y);
 const ppm = M.min(W, H * 1.5) / (MOBILE ? 44 : 52) * (1 - .12 * M.min(1, sp / TOP));      // pull back with speed
 CAM.x += (t.x + v.x * .35 - CAM.x) * M.min(1, dt * 5); CAM.y += (t.y + v.y * .35 - CAM.y) * M.min(1, dt * 5); CAM.z = ppm;
 shk = M.max(0, shk - dt * 1.4); const sx = shk * shk * rnd(-1, 1) * 1.2, sy = shk * shk * rnd(-1, 1) * 1.2;
 g.setTransform(DPR, 0, 0, DPR, 0, 0); g.fillStyle = '#2b3a22'; g.fillRect(0, 0, W, H);
 g.setTransform(DPR * ppm, 0, 0, DPR * ppm, DPR * (W / 2 - (CAM.x + sx) * ppm), DPR * (H / 2 - (CAM.y + sy) * ppm));
 g.imageSmoothingEnabled = true; g.drawImage(GROUND, 0, 0, WW, WH); g.drawImage(RUBBLE, 0, 0, WW, WH);
 // moving pieces
 for (const q of active) { const p = q.b.translation(); drawPiece(g, q, p.x, p.y, q.b.rotation(), q.sw || q.w) }
 // the car
 const a = car.rotation(); g.save(); g.translate(t.x, t.y); g.rotate(a);
 if (IMG.carC) { const cw = CAR.L * 1.08, ch = cw * IMG.carC.height / IMG.carC.width; g.globalAlpha = .45; g.fillStyle = '#000'; g.fillRect(-CAR.L / 2 + .3, -CAR.W / 2 + .4, CAR.L, CAR.W); g.globalAlpha = 1; g.drawImage(IMG.carC, -cw / 2, -ch / 2, cw, ch) }
 else { g.fillStyle = '#d33'; g.fillRect(-CAR.L / 2, -CAR.W / 2, CAR.L, CAR.W) }
 g.restore();
 g.drawImage(INTACT, 0, 0, WW, WH);   // intact town on top (roofs cover the car when it drives inside)
 for (const f of FX) { if (f.t <= 0) continue; f.t -= dt; f.x += f.vx * dt; f.y += f.vy * dt; g.globalAlpha = M.max(0, f.t / f.T) * .55; g.fillStyle = f.col; g.beginPath(); g.arc(f.x, f.y, f.r * (1.6 - f.t / f.T), 0, TAU); g.fill() }
 g.globalAlpha = 1;
}
// the car's paint: Wreck Rally's top-down render, with its paint mask tinted
function paintCar(base, mask, col) { const c = canvas(base.width, base.height), q = c.getContext('2d'); q.drawImage(base, 0, 0);
 if (mask) { const m = canvas(base.width, base.height), mq = m.getContext('2d'); mq.drawImage(mask, 0, 0); mq.globalCompositeOperation = 'source-in'; mq.fillStyle = col; mq.fillRect(0, 0, m.width, m.height); q.globalCompositeOperation = 'multiply'; q.drawImage(m, 0, 0) } return c }

// ---------------------------------------------------------------- loop
let last = performance.now(), acc = 0, fpsT = 0, fpsN = 0, FPS = 0;
const STEP = 1 / 60;
function frame(now) {
 requestAnimationFrame(frame); if (window.__labHold) return;
 const dt = M.min(.1, (now - last) / 1000); last = now; readInput();
 acc += dt; let n = 0; const p0 = performance.now();
 while (acc >= STEP && n < 4) { drive(STEP); plough(); world.step(EQ); events(); acc -= STEP; n++ } if (n >= 4) acc = 0;
 for (let i = active.length - 1; i >= 0; i--) { const q = active[i]; q.t += dt; const lv = q.b.linvel(); if ((q.t > SETTLE_T && lv.x * lv.x + lv.y * lv.y < 1) || q.t > 8) settle(q) }
 stats.physMs += performance.now() - p0; stats.frames++; stats.peakActive = M.max(stats.peakActive, active.length);
 draw(dt);
 fpsN++; fpsT += dt; if (fpsT > .5) { FPS = fpsN / fpsT; fpsN = 0; fpsT = 0; hud() }
}
function hud() { const v = car.linvel(); $('hud').innerHTML = `<b>${M.round(M.hypot(v.x, v.y) * 3.6)}</b> km/h · Smashed <b>${stats.smashed}</b> · Moving <b>${active.length}</b>/${CAP} · ${FPS.toFixed(0)} fps · physics ${(stats.physMs / M.max(1, stats.frames)).toFixed(1)} ms` }
async function resetTown() { window.__labHold = 1; for (const q of active.slice()) { if (q.b) world.removeRigidBody(q.b) } active.length = 0; world.free(); buildTown(); await initPhys(); EQ = evq(); bakeGround(); bakeIntact(); stats.smashed = 0; window.__labHold = 0 }

async function boot() {
 resize(); addEventListener('resize', resize);
 const [asph, conc, grass, carB, carP] = await Promise.all(['../tex/asph.webp', '../tex/conc.webp', '../tex/grass.webp', '../dr/stinger_s0_top.webp', '../dr/stinger_s0_top_p.webp'].map(load));
 IMG = {asph, conc, grass}; if (carB) IMG.carC = paintCar(carB, carP, '#d8322a');
 buildTown(); await initPhys(); EQ = evq(); bakeGround(); bakeIntact(); bindTouch();
 $('reset').onclick = resetTown; $('rc').onclick = resetCar; $('load').remove();
 const sb = $('snd'); sb.onclick = () => { sndOn = !sndOn; sb.textContent = sndOn ? 'Sound On' : 'Sound Off'; sb.setAttribute('aria-pressed', sndOn) };
 window.__lab = {get world() { return world }, car, PIECES, active, stats, get FPS() { return FPS }, release, CAP, inp, keys, touch, drive: s => { Object.assign(keys, s) }};
 requestAnimationFrame(t => { last = t; requestAnimationFrame(frame) });
}
boot().catch(e => { $('load').textContent = 'Could not start the physics: ' + e.message; console.error(e) });
