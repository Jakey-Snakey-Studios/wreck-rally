// W3: Blender-built 3D cars for the menus. Loads three.js lazily, keeps one
// renderer, builds a dressed car (paint, decals, upgrades, weapons) per look
// and draws it into any 2D canvas. window.W3 is the public API.
import * as THREE from 'three';
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js';
import {RoomEnvironment} from 'three/addons/environments/RoomEnvironment.js';
import {MeshoptDecoder} from 'three/addons/libs/meshopt_decoder.module.js';

const W3 = window.W3 = window.W3 || {};
const base = W3.base || 'models/';
const ld = new GLTFLoader(); ld.setMeshoptDecoder(MeshoptDecoder);
const files = {}, cars = {}, parts = {};
let R = null, scene, cam, turn, key, glowL, shadowPlane;
// a failed start or a draw error is not final: try again every few seconds, a handful of times
let w3tries = 0; setInterval(() => { if (W3.fail && w3tries < 8) { w3tries++; W3.fail = 0 } }, 4000);

function boot() {
  if (R) return true;
  try {
    const cv = document.createElement('canvas');
    R = new THREE.WebGLRenderer({canvas: cv, antialias: true, alpha: true, preserveDrawingBuffer: true});
  } catch (e) { R = null; W3.fail = 1; return false }
  // if the browser drops the 3D context (too many tabs, GPU reset), keep the page alive and let it come back
  R.domElement.addEventListener('webglcontextlost', ev => { ev.preventDefault(); W3.lost = 1 }, false);
  R.domElement.addEventListener('webglcontextrestored', () => { W3.lost = 0; for (const k in tops) delete tops[k] }, false);
  R.toneMapping = THREE.NeutralToneMapping; R.toneMappingExposure = 1.06;
  R.shadowMap.enabled = true; R.shadowMap.type = THREE.PCFSoftShadowMap;
  R.setClearColor(0x000000, 0);
  scene = new THREE.Scene();
  scene.environment = new THREE.PMREMGenerator(R).fromScene(new RoomEnvironment(), .04).texture;
  scene.environmentIntensity = 1.0;
  cam = new THREE.PerspectiveCamera(26, 1, .1, 100);
  key = new THREE.DirectionalLight(0xffffff, 2.7); key.position.set(4, 8, 5); key.castShadow = true;
  key.shadow.mapSize.set(1024, 1024); Object.assign(key.shadow.camera, {left: -5, right: 5, top: 5, bottom: -5});
  key.shadow.radius = 5; key.shadow.bias = -.0006; scene.add(key);
  const rim = new THREE.DirectionalLight(0x9db8ff, 1.3); rim.position.set(-6, 3, -5); scene.add(rim);
  const fill = new THREE.DirectionalLight(0xffe2cc, 1.1); fill.position.set(-3, 3, 6); scene.add(fill);
  scene.add(new THREE.HemisphereLight(0xc8d6ea, 0x2a2a2a, .8));
  const sh = shadowPlane = new THREE.Mesh(new THREE.CircleGeometry(7, 48), new THREE.ShadowMaterial({opacity: .55}));
  sh.rotation.x = -Math.PI / 2; sh.position.y = .002; sh.receiveShadow = true; scene.add(sh);
  turn = new THREE.Group(); scene.add(turn);
  glowL = new THREE.PointLight(0x2f9bff, 0, 6, 1.5); glowL.position.set(0, .15, 0); turn.add(glowL);
  W3.ok = 1; return true;
}

function load(path) {
  // fetch with revalidation so an updated model always replaces the browser's saved copy (no query strings: the host may not serve them)
  if (!files[path]) files[path] = (async () => {
    let r;
    try { r = await fetch(base + path, {cache: 'no-cache'}) } catch (e) { r = null }
    if (!r || !r.ok) r = await fetch(base + path);
    if (!r.ok) throw new Error('model ' + path + ' ' + r.status);
    const txt = await r.text();
    return await new Promise((res, rej) => ld.parse(txt, base, g => res(g.scene), rej));
  })();
  return files[path];
}
W3.slug = n => n.toLowerCase().replace(/[^a-z0-9]+/g, '-');
const PARTS = ['gun_mg', 'gun_mg2', 'gun_hmg', 'gun_mini', 'gun_shred', 'gun_laser', 'gun_beam', 'rockets', 'mines', 'turbo', 'blower', 'hub_spike'];
W3.preload = names => { for (const n of names) load('car_' + W3.slug(n) + '.json').catch(() => {}); for (const p of PARTS) load('p_' + p + '.json').catch(() => {}) };
function have(path) { const p = files[path]; if (!p) { load(path).catch(() => {}); return null } return p.done || (p.then(v => p.done = v), null) }

// ---------------------------------------------------------------- decals
const SPONSORS = ['GRAVY-TEK', 'TURBO DINGUS', 'BIG SAUCE DYNAMICS', 'HONK SYSTEMS', 'CRUNCHO 2099', 'NAP KING', 'MEAT TORNADO', 'SOGGY TOAST', 'BUMPER BOYS', 'CHAIR WAX CORP'];
function cvs(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c }
function lum(h) { const c = new THREE.Color(h); return c.r * .3 + c.g * .59 + c.b * .11 }
function flames(g, w, h, col, dir) {
  const cs = col === 'rainbow' ? ['#ff3b3b', '#ffb020', '#ffe14a'] : col ? [col, '#ffffff', col] : ['#ffb020', '#ff3b1a', '#ffe14a'];
  for (let k = 0; k < 7; k++) {
    g.fillStyle = cs[k % 3]; g.beginPath(); const y0 = h * (.18 + k * .1), len = w * (.45 + .4 * Math.sin(k * 2.3) ** 2);
    g.moveTo(0, y0 - h * .07); g.bezierCurveTo(len * .4, y0 - h * .2, len * .7, y0 + h * .02, len, y0 - h * .05);
    g.bezierCurveTo(len * .7, y0 + h * .12, len * .4, y0 + h * .08, 0, y0 + h * .08); g.fill();
  }
}
function decalTex(kind, where, lk, idx, xt) {
  const k = [kind, where, lk.col, lk.cos.sc, lk.cos.flame, idx, xt, JSON.stringify(decalTex.meta || {})].join('|');
  if (decalTex.c[k]) return decalTex.c[k];
  const hood = where === 'H', da = Math.max(2, Math.min(6, (decalTex.meta || {}).da || 4)), ha = Math.max(.5, Math.min(2, (decalTex.meta || {}).ha || 1));
  const w = hood ? 512 : 1024, h = hood ? Math.round(512 / ha) : Math.round(1024 / da), c = cvs(w, h), g = c.getContext('2d');
  const sc = lk.cos.sc || '#f4f4f4', dark = lum(lk.col) > .55, ink = dark ? '#111317' : '#ffffff', acc = '#ffd23f';
  const num = String((idx % 99) + 1);
  const roundel = (x, y, r) => { g.fillStyle = '#f4f4f4'; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); g.lineWidth = r * .1; g.strokeStyle = '#111317'; g.stroke();
    g.fillStyle = '#111317'; g.font = `italic 900 ${r * 1.25}px system-ui,Arial Black,sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.fillText(num, x, y + r * .06) };
  if (xt === 'taxi' && !hood) {
    for (let i = 0; i < 24; i++) for (let j = 0; j < 2; j++) { g.fillStyle = (i + j) % 2 ? '#111317' : '#f4f4f4'; g.fillRect(i * w / 24, h * .42 + j * h * .08, w / 24, h * .08) }
  }
  if (kind === 'flames') { if (hood) { g.save(); g.translate(w, 0); g.rotate(Math.PI / 2); flames(g, h, w, lk.cos.flame, 1); g.restore() } else { g.save(); flames(g, w, h, lk.cos.flame, 1); g.restore() } }
  else if (kind === 'check') {
    const n = hood ? 8 : 16, s = w / n;
    for (let i = 0; i < n; i++) for (let j = 0; j < (hood ? 8 : 2); j++) { g.fillStyle = (i + j) % 2 ? '#111317' : '#f4f4f4'; g.fillRect(i * s, (hood ? 0 : h * .38) + j * s, s, s) }
  } else if (kind === 'bolt') {
    g.fillStyle = acc; g.strokeStyle = '#111317'; g.lineWidth = 10; g.beginPath();
    if (hood) { g.moveTo(w * .55, 0); g.lineTo(w * .3, h * .55); g.lineTo(w * .5, h * .5); g.lineTo(w * .4, h); g.lineTo(w * .72, h * .38); g.lineTo(w * .52, h * .42); g.lineTo(w * .7, 0) }
    else { g.moveTo(0, h * .45); g.lineTo(w * .45, h * .3); g.lineTo(w * .42, h * .5); g.lineTo(w, h * .35); g.lineTo(w * .5, h * .72); g.lineTo(w * .53, h * .55); g.lineTo(0, h * .62) }
    g.closePath(); g.stroke(); g.fill();
  } else if (kind === 'num') {
    if (hood) roundel(w / 2, h / 2, Math.min(w, h) * .36); else roundel(w * .5, h * .5, h * .42);
  } else if (!hood && (decalTex.meta || {}).tier < .03) {
    // hand-painted number on the junker
    g.fillStyle = '#f4f4f4'; g.globalAlpha = .9; g.font = `900 ${h * .7}px 'Comic Sans MS',system-ui,sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.save(); g.translate(w * .72, h * .52); g.rotate(-.12); g.fillText(num, 0, 0); g.restore();
  } else if (!hood && xt !== 'taxi') {
    // default arcade-racer livery: two speed slashes, a sponsor and a small number
    g.fillStyle = sc; g.globalAlpha = .9;
    for (let s = 0; s < 2; s++) { g.beginPath(); const x0 = w * (.08 + s * .09); g.moveTo(x0, h); g.lineTo(x0 + w * .05, h); g.lineTo(x0 + w * .2, 0); g.lineTo(x0 + w * .15, 0); g.fill() }
    g.globalAlpha = 1; g.fillStyle = ink; g.font = `italic 900 ${h * .24}px system-ui,Arial Black,sans-serif`; g.textBaseline = 'middle';
    g.fillText(SPONSORS[idx % SPONSORS.length], w * .36, h * .4);
    g.font = `italic 800 ${h * .13}px system-ui,Arial,sans-serif`; g.fillStyle = acc; g.fillText('RACING TEAM', w * .37, h * .66);
    roundel(w * .88, h * .5, h * .3);
  } else if (hood && xt !== 'taxi') {
    g.fillStyle = ink; g.globalAlpha = .85; g.font = `italic 900 ${w * .1}px system-ui,Arial Black,sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.save(); g.translate(w * .5, h * .78); g.rotate(-Math.PI / 2); g.restore();
  }
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4;
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  if (hood) { t.repeat.set(1, -1); t.offset.set(0, 1) } else { t.repeat.set(-1, -1); t.offset.set(1, 1) }
  return decalTex.c[k] = t;
}
decalTex.c = {};

// ---------------------------------------------------------------- dressing
const FIN = {'': [.25, .3, 1, .06], metal: [.75, .28, 1, .1], pearl: [.35, .25, 1, .05], matte: [.05, .7, 0, 1], chrome: [1, .05, 1, .02]};
function paintMat(col, fin) {
  const f = FIN[fin] || FIN[''];
  const m = new THREE.MeshPhysicalMaterial({color: new THREE.Color(fin === 'chrome' ? '#e9edf2' : col), metalness: f[0], roughness: f[1], clearcoat: f[2], clearcoatRoughness: f[3]});
  if (fin === 'pearl') { m.iridescence = .7; m.iridescenceIOR = 1.6; m.sheen = .5; m.sheenColor = new THREE.Color('#ffffff') }
  return m;
}
function dress(src, o) {
  const g = src.clone(true), lk = o.look, cs = lk.cos || {}, u0 = o.up || {}, vis = o.vis || {};
  const up = {engine: u0.engine ?? u0.e ?? 0, tires: u0.tires ?? u0.t ?? 0, armor: u0.armor ?? u0.a ?? 0, exhaust: u0.exhaust ?? u0.x ?? 0, guns: u0.guns ?? u0.g ?? 0, susp: u0.susp ?? u0.s ?? 0};
  const pm = paintMat(lk.col, cs.fin || ''), sc = cs.sc || '#f4f4f4';
  const p2 = pm.clone(); p2.color = new THREE.Color(lk.col).multiplyScalar(cs.fin === 'chrome' ? .7 : .38);
  const stripe = (on) => { if (!on) return pm; const m = paintMat(sc, cs.fin === 'chrome' ? '' : cs.fin || ''); return m };
  const st = +cs.stripe || 0, neon = st === 4;
  const sC = neon ? new THREE.MeshStandardMaterial({color: '#19c7d4', emissive: '#19c7d4', emissiveIntensity: 1.6}) : stripe(st === 1);
  const sT = stripe(st === 2), sS = stripe(st === 3);
  const kit = o.kit || {p: '#5f656d', a: '#ffd84a', r: '#c9ccd0'};
  const kp = new THREE.MeshStandardMaterial({color: kit.p, metalness: .7, roughness: .45}), ka = new THREE.MeshStandardMaterial({color: kit.a, metalness: .1, roughness: .45}), kr = new THREE.MeshStandardMaterial({color: kit.r, metalness: .9, roughness: .3});
  const rimCol = cs.rim === 'neon' ? null : cs.rim || '#a9afb8';
  const rimM = cs.rim === 'neon' ? new THREE.MeshStandardMaterial({color: '#19c7d4', emissive: '#19c7d4', emissiveIntensity: 1.4}) : new THREE.MeshStandardMaterial({color: rimCol, metalness: cs.rim ? .3 : 1, roughness: cs.rim ? .35 : .2});
  const glow = cs.glow;
  const decal = cs.decal || '';
  const meta = JSON.parse((g.getObjectByName('car_body') || {userData: {}}).userData.meta || '{}');
  const replace = {paint: pm, paint2: p2, stripeC: sC, stripeT: sT, stripeS: sS, kitP: kp, kitA: ka, kitR: kr, rim: rimM, livery: st ? (neon ? sC : stripe(true)) : p2};
  g.traverse(m => {
    if (!m.isMesh) return; m.castShadow = true; m.receiveShadow = true;
    const swap = mt => {
      if (!mt) return mt; const n = mt.name;
      const nb = n.split('.')[0];
      if (nb === 'paintT') { const m2 = pm.clone(); m2.map = mt.map || null; if (mt.normalMap) m2.normalMap = mt.normalMap; return m2 }
      if (nb === 'glassX') return glassFor(meta.glass);
      if (replace[n]) return replace[n];
      if (n === 'glass') return glassFor(meta.glass, meta.seen);
      if (n === 'accent' && glow && glow !== 'rainbow') { const a = mt.clone(); a.color.set(glow); a.emissive.set(glow); return a }
      if (n === 'glowU') return new THREE.MeshStandardMaterial({color: '#000', emissive: glow === 'rainbow' ? '#ff3bd0' : glow || '#000', emissiveIntensity: 3, transparent: true, opacity: .9});
      if (n.startsWith('decal')) {
        const where = n.slice(5);
        decalTex.meta = meta; const t = decalTex(decal, where, lk, o.idx || 0, meta.xt);
        return new THREE.MeshStandardMaterial({map: t, transparent: true, roughness: .35, metalness: .1, polygonOffset: true, polygonOffsetFactor: -2, depthWrite: false});
      }
      return mt;
    };
    m.material = Array.isArray(m.material) ? m.material.map(swap) : swap(m.material);
  });
  // keep lamps and neon saturated instead of blowing out to white
  const EI = {headlight: 1.5, taillight: 1.0, accent: 1.25, led: 1.3, glowfire: 1.15, amber: 1.1, glowcyan: 1.2, glowpurple: 1.2, taxisign: 1.1};
  g.traverse(m => { if (m.isMesh) for (const mt of (Array.isArray(m.material) ? m.material : [m.material])) if (mt && EI[mt.name] && !mt.userData.ei) { mt.emissiveIntensity = EI[mt.name]; mt.userData.ei = 1 } });
  // ---------- upgrades: every level adds its own visible part, each one bigger than the last ----------
  const show = new Set();
  const roof = {wing: 'opt_wing', bar: 'opt_bar', rack: 'opt_rack', scoop: 'opt_rscoop', jet: 'opt_jet'}[cs.roof]; if (roof) show.add(roof);
  const front = {bull: 'opt_bull', plow: 'opt_plow', jaw: 'opt_jaw'}[cs.front]; if (front && meta.xt !== 'plow') show.add(front);
  if (glow) show.add('opt_glow');
  const e = up.engine || 0, a = up.armor || 0, xl = up.exhaust || 0, tl = up.tires || 0, sl = up.susp || 0;
  const rkl = +vis.rk || 0, mnl = +vis.mn || 0, tbl = +vis.tb || 0, spl = +vis.spk || 0;
  if (e === 1 || e === 2) show.add('opt_scoop');
  if (a >= 1) { show.add('opt_armorL'); show.add('opt_armorR') } if (a >= 2) show.add('opt_cage'); if (a >= 3) show.add('opt_rubber');
  if (xl >= 2) { show.add('opt_pipeL'); show.add('opt_pipeR') }
  if (front === 'opt_bull' && a >= 3) show.delete('opt_bull');
  g.traverse(n => { if (n.name.startsWith('opt_')) n.visible = show.has(n.name) });
  // tires: bigger and wider every level, the body rides up on them
  const TK = [1, 1.12, 1.25, 1.4, 1.55][tl] || 1, TW = [1, 1.15, 1.3, 1.45, 1.6][tl] || 1;
  g.traverse(n => { if (n.name.startsWith('wheel_')) { const s0 = n.userData.s0 || (n.userData.s0 = n.scale.clone()); n.scale.set(s0.x * TK, s0.y * TK, s0.z * TW) } });
  const lift = (meta.wr || .35) * (TK - 1) + [0, .06, .12, .2][sl];
  // part builders
  const A = {}; g.traverse(n => { if (n.name.startsWith('A_')) A[n.name] = n.position.clone() });
  const add = (name, at, dx = 0, dy = 0, dz = 0, s = 1, ry = 0, rx = 0) => {
    const p = have('p_' + name + '.json'); if (!p || !at) return 0;
    const c = p.clone(true); c.traverse(m => { if (m.isMesh) { m.castShadow = true; if (m.material && m.material.name === 'armor') m.material = kp } });
    c.position.set(at.x + dx, at.y + dy, at.z + dz); c.scale.setScalar(s); c.rotation.set(rx, ry, 0, 'YXZ'); g.add(c); return 1;
  };
  const mesh = (geo, mat, x, y, z, rx = 0, ry = 0, rz = 0, par = g) => { const m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.rotation.set(rx, ry, rz); m.castShadow = true; par.add(m); return m };
  const cylX = (r, len, mat, x, y, z, r2) => mesh(new THREE.CylinderGeometry(r2 ?? r, r, len, 18), mat, x, y, z, 0, 0, Math.PI / 2);
  const cylY = (r, len, mat, x, y, z, r2) => mesh(new THREE.CylinderGeometry(r2 ?? r, r, len, 18), mat, x, y, z);
  const boxM = (w, h, d, mat, x, y, z) => mesh(new THREE.BoxGeometry(w, h, d), mat, x, y, z);
  const glowM = (c, k = 2.4) => UPM['g' + c + k] || (UPM['g' + c + k] = new THREE.MeshStandardMaterial({color: c, emissive: c, emissiveIntensity: k}));
  const CH = upMat('chrome'), GM = upMat('gun'), BL = upMat('nos'), RD = upMat('coilR'), YL = upMat('coilY'), HZ = upMat('hz');
  let ok = 1;
  const low = P => P && P.y < (meta.gz || 9) - .3;
  const hoodOK = low(A.A_hood), deckFree = low(A.A_deck);
  const roofBusy = !!roof && roof !== 'opt_wing';
  const W = meta.W || .9, L = meta.L || 2.4, yb = meta.yb || .4, wr = meta.wr || .35, ww = meta.ww || .25;
  const R0 = A.A_rear || new THREE.Vector3(-L, yb + .2, 0);
  // main guns: a pair on the hood corners (or the front bumper on cab-over shapes)
  if (o.gun) {
    const gk = o.gun === 'mg' && (up.guns || 0) >= 2 ? 'gun_mg2' : 'gun_' + o.gun, glv = up.guns || 0;
    const base = hoodOK ? A.A_hood : A.A_front, hx = hoodOK ? base.x - .05 : base.x - .3, hy = hoodOK ? base.y - .04 : base.y + .12;
    for (const sd of [-1, 1]) {
      const at = new THREE.Vector3(hx, hy, sd * W * (hoodOK ? .52 : .62));
      const n0 = g.children.length; ok &= add(gk, at, 0, 0, 0, .62);
      const gun = g.children.length > n0 ? g.children[g.children.length - 1] : null;
      if (gun) gunLayers(gun, glv, sd, o.gun);
    }
  }
  // engine: 1 hood scoop, 2 big chrome ram-air scoop, 3 supercharger, 4 twin-stack blower with glowing stacks
  if (e === 2) { let sb = null; g.traverse(n => { if (n.name === 'opt_scoop') { n.updateMatrixWorld(true); sb = new THREE.Box3().setFromObject(n) } });
    if (sb && !sb.isEmpty()) { const c = sb.getCenter(new THREE.Vector3()); for (const sz of [-1, 1]) { cylX(.07, .14, CH, sb.max.x + .02, c.y + .02, sz * .13, .08); mesh(new THREE.CircleGeometry(.06, 16), upMat('gun'), sb.max.x + .095, c.y + .02, sz * .13, 0, Math.PI / 2) } } }
  if (e >= 3) {
    const at = hoodOK ? A.A_hood : deckFree ? A.A_deck : null;
    if (at) { ok &= add('blower', at, .02, -.03, 0, e >= 4 ? 1.1 : .9);
      if (e >= 4) for (const sx of [-1, 1]) for (const sz of [-1, 1]) { cylY(.045, .22, CH, at.x + sx * .1, at.y + .42, sz * .1); cylY(.035, .02, glowM('#ff8a2a'), at.x + sx * .1, at.y + .535, sz * .1) } }
  }
  // exhaust: 1 chrome tail tips, 2 side pipes, 3 afterburner tips with glowing rings and heat shields
  if (xl >= 1) for (const sz of [-1, 1]) {
    const r = xl >= 3 ? .085 : .06; cylX(r, .2, CH, R0.x + .02, yb + .12, sz * W * .45, r * .9);
    if (xl >= 3) { mesh(new THREE.TorusGeometry(r * .8, .018, 8, 20), glowM('#ff6a1a'), R0.x - .085, yb + .12, sz * W * .45, 0, Math.PI / 2); boxM(.5, .015, .09, CH, -L * .25, yb + .02, sz * (W * 1.03 + .08)) }
  }
  // armour 4: armoured roof plate with glowing seams
  if (a >= 4) { const rz = (meta.gz || 1.4) + .02, rw = (meta.roofw || .6); boxM(.9, .04, rw * 1.5, GM, meta.gx || 0, rz, 0); for (const sz of [-1, 1]) boxM(.9, .02, .025, glowM('#19c7d4'), meta.gx || 0, rz + .025, sz * rw * .7) }
  // suspension: coilovers inside each wheel, red then yellow then glowing cyan
  if (sl >= 1) g.traverse(n => { if (!n.name.startsWith('wheel_') || n.userData.coil) return; n.userData.coil = 1;
    const side = n.position.z < 0 ? -1 : 1, mat = sl >= 3 ? glowM('#19c7d4') : sl >= 2 ? YL : RD;
    // coilover tucked just inside the tire, under the fender, never outside the body
    const zo = n.position.z - side * (ww * TW * .5 + .06), h = wr * TK * .95 + [0, .06, .12, .2][sl], cm = sl >= 3 ? glowM('#19c7d4', 1.1) : mat;
    cylY(.022, h, CH, n.position.x, n.position.y + h / 2, zo);
    for (let k = 0; k < 6; k++) mesh(new THREE.TorusGeometry(.05, .014, 6, 14), cm, n.position.x, n.position.y + h * (.28 + k * .1), zo, Math.PI / 2, 0, 0);
    cylY(.045, .05, GM, n.position.x, n.position.y + h, zo) });
  // tires 3+: glowing rim rings; 4: neon tread lines
  if (tl >= 3) g.traverse(n => { if (!n.name.startsWith('wheel_')) return; const s0 = n.userData.s0 || n.scale;
    for (const f of [-1, 1]) { const t = mesh(new THREE.TorusGeometry(wr * .55 / s0.x, .02 / s0.x, 8, 28), glowM(tl >= 4 ? '#ff2fd0' : '#19c7d4', 1.2), 0, 0, f * ww * .5 / s0.z, 0, 0, 0, n); t.castShadow = false }
    if (tl >= 4) for (const f of [-1, 1]) { const t = mesh(new THREE.TorusGeometry(wr * .98 / s0.x, .012 / s0.x, 6, 36), glowM('#19c7d4', .9), 0, 0, f * ww * .3 / s0.z, 0, 0, 0, n); t.castShadow = false } });
  // rockets: 1 one pod a side, 2 bigger pods, 3 double-stacked pods with glowing warheads
  if (rkl) { const s = rkl >= 2 ? .66 : .5; for (const sd of [-1, 1]) { ok &= add('rockets', A.A_roof, roofBusy ? -.3 : 0, -.02, sd * (meta.roofw || .6) * .5, s);
    if (rkl >= 3) { ok &= add('rockets', A.A_roof, roofBusy ? -.3 : 0, .17, sd * (meta.roofw || .6) * .5, s); boxM(.06, .06, .06, glowM('#ff3b2f'), (A.A_roof.x + (roofBusy ? -.3 : 0)) + .32, A.A_roof.y + .3, sd * (meta.roofw || .6) * .5) } } }
  // nitro: 1 one bottle, 2 twin bottles, 3 twin with chrome feed lines and glowing caps, 4 quad rack
  if (tbl) { const at = deckFree ? A.A_deck : R0, top = deckFree, n = tbl >= 4 ? 4 : tbl >= 2 ? 2 : 1, y = top ? at.y + .1 : yb + .42, x = top ? at.x - .05 : R0.x + .1;
    for (let k = 0; k < n; k++) { const z = (k - (n - 1) / 2) * .19; cylX(.075, .55, BL, x, y, z); cylX(.05, .07, CH, x + .3, y, z); if (tbl >= 3) cylX(.06, .03, glowM('#2f9bff'), x + .345, y, z);
      if (tbl >= 3) mesh(new THREE.TorusGeometry(.078, .012, 6, 18), CH, x - .15, y, z, 0, Math.PI / 2) }
    if (tbl >= 2) boxM(.5, .03, n * .19 + .05, GM, x, y - .08, 0) }
  // mines: 1 small dispenser, 2 bigger, 3 twin dispensers, 4 twin with hazard beacon
  if (mnl) { const s = mnl >= 2 ? .72 : .58; if (mnl >= 3) for (const sz of [-1, 1]) ok &= add('mines', R0, -.02, -.12, sz * W * .4, s, Math.PI / 2, 0); else ok &= add('mines', R0, -.02, -.12, 0, s, Math.PI / 2, 0);
    if (mnl >= 4) { cylY(.05, .08, HZ, R0.x - .05, yb + .55, 0); cylY(.04, .05, glowM('#ffb020'), R0.x - .05, yb + .62, 0) } }
  // spikes: 1 hub spikes, 2 bigger hub spikes and bumper spikes, 3 plus sill blades
  if (spl) { g.traverse(n => { if (n.name.startsWith('wheel_') && !n.userData.spk) { n.userData.spk = 1; const side = n.position.z < 0 ? -1 : 1; ok &= add('hub_spike', n.position, 0, 0, side * (ww * TW * .5), spl >= 2 ? .85 : .6, side < 0 ? 0 : Math.PI) } });
    const F = A.A_front || new THREE.Vector3(L, yb + .2, 0);
    if (spl >= 2) for (let k = -2; k <= 2; k++) mesh(new THREE.ConeGeometry(.05, .22, 10), CH, F.x + .12, F.y - .05, k * W * .3, 0, 0, -Math.PI / 2);
    if (spl >= 3) for (const sd of [-1, 1]) for (let k = 0; k < 5; k++) mesh(new THREE.ConeGeometry(.04, .16, 8), CH, -L * .45 + k * L * .22, yb + .02, sd * (W + .1), sd * Math.PI / 2, 0, 0) }
  // the body rides up on bigger tires and lifted suspension
  if (lift) for (const ch of g.children) ch.position.y += lift;
  g.userData.ok = ok; g.userData.meta = meta; g.userData.glow = glow; g.userData.dull = dullOf(g);
  return g;
}

// visible gun damage levels, stacked onto each hood gun: ammo box, shield, cooling fins, barrel shroud, glowing muzzle
const GUNCOL = {mg: '#ffae20', mini: '#ffd24a', hmg: '#ff6a2a', shred: '#ffe58a', laser: '#2fd0ff', beam: '#ff2e4e'};
const LM = {};
function lmat(k) { if (LM[k]) return LM[k]; const d = {ammo: ['#4d5a2c', .2, .7], plate: ['#3a3f46', .8, .4], fin: ['#9aa3ad', .9, .25], shroud: ['#24272c', .7, .35], hz: ['#f2c230', .1, .5]}[k]; return LM[k] = new THREE.MeshStandardMaterial({color: d[0], metalness: d[1], roughness: d[2]}) }
function gunLayers(gun, lv, sd, gk) {
  if (!lv) return;
  gun.updateMatrixWorld(true); const bb = new THREE.Box3().setFromObject(gun), inv = gun.matrixWorld.clone().invert();
  const lo = bb.min.clone().applyMatrix4(inv), hi = bb.max.clone().applyMatrix4(inv);
  const x0 = Math.min(lo.x, hi.x), x1 = Math.max(lo.x, hi.x), y0 = Math.min(lo.y, hi.y), y1 = Math.max(lo.y, hi.y), z0 = Math.min(lo.z, hi.z), z1 = Math.max(lo.z, hi.z);
  const L = x1 - x0, H = y1 - y0, Wd = z1 - z0, cz = (z0 + z1) / 2, out = sd > 0 ? z1 : z0;
  const box = (w, h, d, x, y, z, m) => { const b = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), m); b.position.set(x, y, z); b.castShadow = true; gun.add(b); return b };
  // 1: ammo box on the outer side
  box(L * .16, H * .22, Wd * .22, x0 + L * .32, y0 + H * .55, out + sd * Wd * .1, lmat('ammo'));
  box(L * .165, H * .04, Wd * .225, x0 + L * .32, y0 + H * .67, out + sd * Wd * .1, lmat('hz'));
  // 2: armour shield in front of the gunner box
  if (lv >= 2) { box(L * .03, H * .38, Wd * .75, x0 + L * .6, y0 + H * .62, cz, lmat('plate')); box(L * .035, H * .05, Wd * .76, x0 + L * .6, y0 + H * .82, cz, lmat('hz')) }
  // 3: cooling fins on top
  if (lv >= 3) for (let k = 0; k < 3; k++) box(L * .02, H * .12, Wd * .4, x0 + L * (.3 + k * .06), y1 + H * .04, cz, lmat('fin'));
  // 4: barrel shroud
  if (lv >= 4) { const c = new THREE.Mesh(new THREE.CylinderGeometry(H * .11, H * .12, L * .3, 14), lmat('shroud')); c.rotation.z = Math.PI / 2; c.position.set(x1 - L * .22, y0 + H * .55, cz); c.castShadow = true; gun.add(c) }
  // 5: glowing muzzle ring
  if (lv >= 5) { const col = GUNCOL[gk] || '#ffae20'; const r = new THREE.Mesh(new THREE.TorusGeometry(H * .11, H * .035, 8, 18), new THREE.MeshStandardMaterial({color: col, emissive: col, emissiveIntensity: 2.2})); r.rotation.y = Math.PI / 2; r.position.set(x1 + L * .01, y0 + H * .55, cz); gun.add(r) }
}

const UPM = {};
function upMat(k) { if (UPM[k]) return UPM[k]; const d = {chrome: ['#e8ebef', 1, .18], gun: ['#2a2d33', .8, .4], nos: ['#1f6fe0', .4, .3], coilR: ['#d8261b', .3, .4], coilY: ['#f2c230', .3, .4], hz: ['#f2c230', .1, .5]}[k]; return UPM[k] = new THREE.MeshStandardMaterial({color: d[0], metalness: d[1], roughness: d[2]}) }
const glassC = {};
function glassFor(hex, seen) { hex = hex || '#0a1626'; const k = hex + (seen ? 's' : ''); return glassC[k] || (glassC[k] = new THREE.MeshPhysicalMaterial({color: hex, metalness: .55, roughness: .05, clearcoat: 1,  name: 'glassT'})) }
function glows(m) { return m && m.emissive && m.emissiveIntensity > .2 && (m.emissive.r + m.emissive.g + m.emissive.b) > .15 }
function dullOf(g) { const set = new Set(); g.traverse(n => { if (n.isMesh) for (const m of (Array.isArray(n.material) ? n.material : [n.material])) if (!glows(m)) set.add(m) }); return [...set] }

function keyOf(o) { return [o.name, o.look.col, JSON.stringify(o.look.cos), JSON.stringify(o.up || {}), JSON.stringify(o.vis || {}), o.gun || '', JSON.stringify(o.kit || {}), o.idx].join('|') }
function carFor(o) {
  const k = keyOf(o); let c = cars[k];
  if (c && c.userData.ok) return c;
  const src = have('car_' + W3.slug(o.name) + '.json'); if (!src) return c || null;
  c = dress(src, o); cars[k] = c;
  const ks = Object.keys(cars); if (ks.length > 40) delete cars[ks[0]];
  return c;
}
W3.ready = o => { if (!boot()) return false; return !!carFor(o) };

// draw the car into a 2D context; o: {name, look, up, vis, gun, kit, idx}, view: {yaw, t, zoom, lift}
W3.draw = (g2, W, H, o, view) => {
  if (W3.lost || !boot()) return false;
  const c = carFor(o); if (!c) return false;
  const dpr = 1;
  if (R.domElement.width !== W || R.domElement.height !== H) { R.setSize(W, H, false); cam.aspect = W / H; cam.updateProjectionMatrix() }
  turn.clear(); turn.add(glowL); turn.add(c);
  const m = c.userData.meta || {L: 2.4};
  glowL.intensity = c.userData.glow ? 3 : 0;
  if (c.userData.glow) glowL.color.set(c.userData.glow === 'rainbow' ? new THREE.Color().setHSL((view.t || 0) * .2 % 1, 1, .55) : c.userData.glow);
  turn.rotation.y = view.yaw || 0;
  // frame by the car's real size: long cars by length, tall trucks by height
  if (!c.userData.ext) { const bb = new THREE.Box3(); c.traverse(n => { if (n.isMesh && n.visible && !n.name.startsWith('opt_glow')) bb.expandByObject(n) }); c.userData.ext = bb.isEmpty() ? null : [Math.max(-bb.min.x, bb.max.x), Math.max(-bb.min.z, bb.max.z), bb.max.y] }
  const ext = c.userData.ext, Lh = Math.max(m.L || 2.4, ext ? ext[0] : 0), Wh = Math.max(m.W || 1, ext ? ext[1] : 0), top = Math.max((m.gz || 1.4) + .25, ext ? ext[2] : 0);
  const reach = Math.hypot(Lh, Wh) * 2 + .3;
  const span = (view.fit ? reach : Math.max(5.6, reach)) * (view.zoom || 1), tn = Math.tan(cam.fov * Math.PI / 360), asp = W / H;
  const pit = view.pit || .34;
  const tall = (top * Math.cos(pit) + reach * .5 * Math.sin(pit)) * 1.25 * (view.zoom || 1);
  const d = Math.max(span / (2 * tn * asp), span * .62 / (2 * tn), tall / (2 * tn));
  const lift = view.lift == null ? top * .36 : Math.max(view.lift, top * .33);
  cam.position.set(0, lift + Math.sin(pit) * d, Math.cos(pit) * d); cam.lookAt(0, lift, 0);
  R.render(scene, cam);
  g2.drawImage(R.domElement, 0, 0, W, H);
  if (view.bloom !== false) bloom(g2, W, H, c, 0, 0);
  return true;
};
const halves = [];
function bloom(g2, W, H, car, x0, y0, k = 1) {
  const dull = car.userData.dull || [];
  for (const m of dull) m.colorWrite = false;
  shadowPlane.visible = false;
  R.render(scene, cam2 || cam);
  for (const m of dull) m.colorWrite = true;
  shadowPlane.visible = true;
  // halve step by step so thin neon lines blur instead of sparkling
  let src = R.domElement, sw = W, shh = H; const lv = [];
  for (let i = 0; i < 4; i++) { const cvn = halves[i] || (halves[i] = cvs(8, 8)); sw = Math.max(4, sw >> 1); shh = Math.max(4, shh >> 1); cvn.width = sw; cvn.height = shh; const gx = cvn.getContext('2d'); gx.imageSmoothingEnabled = true; gx.drawImage(src, 0, 0, sw, shh); src = cvn; lv.push(cvn) }
  g2.save(); g2.globalCompositeOperation = 'lighter'; g2.imageSmoothingEnabled = true; g2.imageSmoothingQuality = 'high';
  g2.globalAlpha = .34 * k; g2.drawImage(lv[1], x0, y0, W, H); g2.globalAlpha = .3 * k; g2.drawImage(lv[2], x0, y0, W, H); g2.globalAlpha = .26 * k; g2.drawImage(lv[3], x0, y0, W, H); g2.restore();
}
let cam2 = null;
W3.snap = (o, W, H, view) => { const c = cvs(W, H); return W3.draw(c.getContext('2d'), W, H, o, view || {yaw: -2.3}) ? c : null };

// ---- top-down sprites for the race view, cut from the very same dressed model
const tops = {}, topCam = new THREE.OrthographicCamera(-1, 1, 1, -1, .1, 60);
topCam.position.set(0, 30, 0); topCam.up.set(0, 0, -1); topCam.lookAt(0, 0, 0);
let lastTop = 0;
W3.top = (o, ppu) => {
  if (W3.fail) return null;
  const k0 = keyOf(o) + '|' + (ppu || 40); if (tops[k0]) { tops[k0].used = performance.now(); return tops[k0] }
  if (W3.lost || !boot()) return null;
  ppu = ppu || 40;
  const k = keyOf(o) + '|' + ppu; let t = tops[k];
  if (t) { t.used = performance.now(); return t }
  if (!boot()) return null;
  const now = performance.now(); if (now - lastTop < (W3.gap || 34)) return null;   // at most one new sprite per frame
  const c = carFor(o); if (!c || !c.userData.ok) return null;
  lastTop = now;
  turn.clear(); turn.add(c); turn.rotation.y = 0; turn.updateMatrixWorld(true);
  const bb = new THREE.Box3();
  c.traverse(n => { if (n.isMesh && n.visible && !(n.parent && n.parent.visible === false) && !n.name.startsWith('opt_glow')) { let p = n, vis = true; while (p && p !== c) { if (!p.visible) vis = false; p = p.parent } if (vis) bb.expandByObject(n) } });
  const ex = Math.max(Math.abs(bb.min.x), Math.abs(bb.max.x)) + .12, ez = Math.max(Math.abs(bb.min.z), Math.abs(bb.max.z)) + .12;
  const Wp = Math.ceil(ex * 2 * ppu), Hp = Math.ceil(ez * 2 * ppu);
  R.setSize(Wp, Hp, false);
  Object.assign(topCam, {left: -ex, right: ex, top: ez, bottom: -ez}); topCam.updateProjectionMatrix();
  shadowPlane.visible = false; glowL.intensity = 0;
  const ex0 = R.toneMappingExposure, ei0 = scene.environmentIntensity, ki0 = key.intensity; R.toneMappingExposure = .6; scene.environmentIntensity = .28; key.intensity = 1.5; key.position.set(8, 5.5, 5);
  R.render(scene, topCam);
  const cv = cvs(Wp, Hp), g = cv.getContext('2d'); g.drawImage(R.domElement, 0, 0);
  cam2 = topCam; bloom(g, Wp, Hp, c, 0, 0, .55); cam2 = null;
  R.toneMappingExposure = ex0; scene.environmentIntensity = ei0; key.intensity = ki0; key.position.set(4, 8, 5);
  shadowPlane.visible = true;
  const m = c.userData.meta || {};
  const wp = []; c.traverse(n => { if (n.name.startsWith('wheel_')) { const q = n.getWorldPosition(new THREE.Vector3()); wp.push({x: q.x * 10, y: q.z * 10}) } });
  t = tops[k] = {cv, w: ex * 20, h: ez * 20, mx: ((m.gx || 0) + 1.05) * 10, used: now, dark: null, wp, wr: (m.wr || .35) * 10, ww: (m.ww || .25) * 10};
  const ks = Object.keys(tops); if (ks.length > 90) { ks.sort((a, b) => tops[a].used - tops[b].used); for (const q of ks.slice(0, 20)) delete tops[q] }
  return t;
};
// black cut-out of a sprite, for damage and wreck shading
W3.dark = t => { if (!t.dark) { const d = cvs(t.cv.width >> 1, t.cv.height >> 1), g = d.getContext('2d'); g.drawImage(t.cv, 0, 0, d.width, d.height); g.globalCompositeOperation = 'source-in'; g.fillStyle = '#0d0b0a'; g.fillRect(0, 0, d.width, d.height); t.dark = d } return t.dark };
W3.loaded = 1;
dispatchEvent(new Event('w3ready'));
