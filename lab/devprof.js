
/* Jakey Snakey: device profile + Home Screen fit (v2, Dec 10 2026). Replaces the Dec 9 Home Screen fix, which
   re-measured on every resize and re-scanned the whole page on every HUD change (shaky screen, resolution jumps).
   window.JSS_DEV: the family device this is (iPad mini 6, iPad 10th gen, iPhone Air, iPhone 15 Pro) with a fixed
   render sharpness chosen once at launch. lock = never change resolution during play. */
(function () {
  var sw = Math.min(screen.width, screen.height), sh = Math.max(screen.width, screen.height), dpr = window.devicePixelRatio || 1;
  var ios = /iPad|iPhone|iPod/.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  var P = { id: 'pc', name: 'Computer', dpr: Math.min(dpr, 2), tab: false, phone: false, ios: ios, tex: 1024, msaa: 4, lock: false };
  var F = [['ipad-mini-6', 'iPad mini', 744, 1133, 1.4, 2], ['ipad-10', 'iPad', 820, 1180, 1.3, 2],
           ['iphone-air', 'iPhone Air', 420, 912, 2, 4], ['iphone-15-pro', 'iPhone 15 Pro', 393, 852, 2, 4]];
  for (var i = 0; i < F.length; i++) if (ios && Math.abs(sw - F[i][2]) <= 2 && Math.abs(sh - F[i][3]) <= 2) {
    P = { id: F[i][0], name: F[i][1], dpr: Math.min(dpr, F[i][4]), tab: sw >= 600, phone: sw < 600, ios: true, tex: 512, msaa: F[i][5], lock: true, family: true }; break }
  if (!P.family && ios) P = sw >= 600 ? { id: 'ipad', name: 'iPad', dpr: Math.min(dpr, 1.3), tab: true, phone: false, ios: true, tex: 512, msaa: 2, lock: true }
                                      : { id: 'iphone', name: 'iPhone', dpr: Math.min(dpr, 2), tab: false, phone: true, ios: true, tex: 512, msaa: 2, lock: true };
  else if (!P.family && (matchMedia('(pointer:coarse)').matches)) { P.phone = sw < 600; P.tab = sw >= 600; P.id = P.phone ? 'phone' : 'tablet'; P.name = P.phone ? 'Phone' : 'Tablet'; P.tex = 512; P.dpr = Math.min(dpr, P.phone ? 2 : 1.5) }
  try { var q = new URLSearchParams(location.search); if (q.get('dpr')) P.dpr = +q.get('dpr') } catch (e) {}
  window.JSS_DEV = P;
  // ---- Crash notes: a small record of each session that survives a crash. Three-finger tap shows it.
  (function () {
    var K = 'jss.diag', slug = location.pathname.split('/').filter(Boolean)[0] || 'home', log = [];
    try { log = JSON.parse(localStorage.getItem(K)) || [] } catch (e) {}
    var pv = log[log.length - 1]; if (pv && !pv.end) pv.crash = 1;
    var cur = { slug: slug, dev: P.name, dpr: P.dpr, start: Date.now(), t: 0, fps: 0, err: [], ev: [] }; log.push(cur); while (log.length > 8) log.shift();
    function save() { try { localStorage.setItem(K, JSON.stringify(log)) } catch (e) {} }
    var fr = 0, l0 = performance.now(); (function tk() { fr++; requestAnimationFrame(tk) })();
    setInterval(function () { var n = performance.now(); cur.fps = Math.round(fr * 1000 / (n - l0)); fr = 0; l0 = n; cur.t = Math.round((Date.now() - cur.start) / 1000);
      cur.vw = innerWidth + 'x' + innerHeight; if (window.JSS_DIAG) try { cur.g = JSS_DIAG() } catch (e) {} save() }, 2000);
    window.JSS_NOTE = function (s) { cur.ev.push(Math.round((Date.now() - cur.start) / 1000) + 's ' + s); if (cur.ev.length > 12) cur.ev.shift(); save() };
    addEventListener('error', function (e) { cur.err.push(String(e.message || e).slice(0, 140) + ' @' + String(e.filename || '').split('/').pop() + ':' + e.lineno); if (cur.err.length > 6) cur.err.shift(); save() });
    addEventListener('unhandledrejection', function (e) { cur.err.push('Promise: ' + String(e.reason && (e.reason.message || e.reason)).slice(0, 140)); if (cur.err.length > 6) cur.err.shift(); save() });
    document.addEventListener('webglcontextlost', function () { JSS_NOTE('Graphics Reset') }, true);
    addEventListener('pagehide', function () { cur.end = 1; save() });
    document.addEventListener('visibilitychange', function () { if (document.hidden) { cur.end = 1; save() } else { cur.end = 0; save() } });
    var box = null;
    function show() {
      if (box) { box.remove(); box = null; return }
      box = document.createElement('div'); box.id = 'jssDiag';
      box.style.cssText = 'position:fixed;inset:0;z-index:2147483647;background:rgba(8,9,12,.94);color:#e8ecf2;font:12px/1.45 ui-monospace,Menlo,monospace;padding:18px 22px;overflow:auto;-webkit-user-select:text;user-select:text';
      var h = '<div style="font:700 16px system-ui;margin-bottom:8px">Crash Notes · ' + P.name + ' · Sharpness ' + P.dpr + ' · Tap To Close</div>';
      for (var i = log.length - 1; i >= 0; i--) { var r = log[i], g = r.g ? JSON.stringify(r.g) : '';
        h += '<div style="margin:8px 0;padding:8px 10px;border-left:3px solid ' + (r.crash ? '#ff5a4f' : r === cur ? '#4fc3ff' : '#555') + '">' +
          '<b>' + r.slug + '</b> · ' + new Date(r.start).toLocaleTimeString() + ' · ' + r.t + ' s · ' + r.fps + ' fps · ' + (r.vw || '') + (r.crash ? ' · <b style="color:#ff5a4f">Ended Unexpectedly</b>' : r === cur ? ' · Now' : '') +
          (g ? '<br>' + g.replace(/</g, '&lt;') : '') + (r.ev.length ? '<br>' + r.ev.join(' | ') : '') + (r.err.length ? '<br><span style="color:#ff9a8f">' + r.err.join('<br>').replace(/</g, '&lt;') + '</span>' : '') + '</div>' }
      box.innerHTML = h; box.addEventListener('click', show); document.body.appendChild(box) }
    addEventListener('touchstart', function (e) { if (e.touches.length === 3) show() }, { passive: true, capture: true });
    addEventListener('keydown', function (e) { if (e.key === 'F9') show() });
  })();
  // ---- Home Screen fit: some iOS versions give installed web apps a viewport that stops short of the bottom.
  var sa = (navigator.standalone === true) || (window.matchMedia && (matchMedia('(display-mode: fullscreen)').matches || matchMedia('(display-mode: standalone)').matches));
  if (!sa) return;
  var de = document.documentElement, pr = document.createElement('div');
  pr.style.cssText = 'position:absolute;left:-9px;top:0;width:1px;height:100vh;height:100lvh;visibility:hidden;pointer-events:none';
  de.appendChild(pr);
  var d = Object.getOwnPropertyDescriptor(window, 'innerHeight') || Object.getOwnPropertyDescriptor(Window.prototype, 'innerHeight');
  var raw = function () { return d && d.get ? d.get.call(window) : de.clientHeight };
  var H = 0, st = document.createElement('style'); de.appendChild(st);
  function measure() { // cheap; the page is only touched when the answer actually changes
    var w = window.innerWidth, ih = raw(), p = pr.offsetHeight, cap = (w > ih ? sw : sh) + 2;
    var h = (p > ih + 16 && p - ih < 160 && p <= cap) ? p : 0; if (h === H) return false; H = h; return true }
  try { Object.defineProperty(window, 'innerHeight', { configurable: true, get: function () { return H || raw() } }) } catch (e) {}
  function fit(el) { var c; if (el.dataset.jssFit) { el.style.height = H ? H + 'px' : ''; el.style.bottom = H ? 'auto' : ''; return }
    c = getComputedStyle(el); if (c.position !== 'fixed' || c.top !== '0px' || c.bottom !== '0px') return;
    el.dataset.jssFit = 1; if (H) { el.style.height = H + 'px'; el.style.bottom = 'auto' } }
  function all() { st.textContent = H ? 'html,body{height:' + H + 'px!important;min-height:' + H + 'px}' : '';
    if (!document.body || !H) return; var a = document.body.querySelectorAll('*'); for (var i = 0; i < a.length; i++) fit(a[i]) }
  var pend = [], raf = 0;
  function added(ms) { if (!H) return; for (var i = 0; i < ms.length; i++) for (var n = ms[i].addedNodes, k = 0; k < n.length; k++) if (n[k].nodeType === 1) pend.push(n[k]);
    if (pend.length && !raf) raf = requestAnimationFrame(function () { raf = 0; var p = pend; pend = []; for (var i = 0; i < p.length; i++) if (p[i].isConnected) fit(p[i]) }) }
  function check() { if (measure()) all() }
  measure();
  addEventListener('DOMContentLoaded', function () { all(); try { new MutationObserver(added).observe(document.body, { childList: true }) } catch (e) {} });
  addEventListener('load', function () { check(); all(); setTimeout(check, 400); setTimeout(check, 1200) }); addEventListener('resize', check);
  addEventListener('orientationchange', function () { setTimeout(check, 300); setTimeout(check, 900) });
})();
