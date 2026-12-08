/* JSS shared module */
(() => {
  const SALT = '99eedd047c71933d9780445d41035052', FP = 'b1ad3c49be3fdbe033ef8368ae677440c5598fa5f6b6a6d9584c017408e006f1', KEY = 'jss_dk';
  const hx = b => [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, '0')).join('');
  const unhx = h => new Uint8Array(h.match(/../g).map(x => parseInt(x, 16)));
  async function stretch(pw) { const C = crypto.subtle, k = await C.importKey('raw', new TextEncoder().encode(pw), 'PBKDF2', false, ['deriveBits']); return new Uint8Array(await C.deriveBits({ name: 'PBKDF2', salt: unhx(SALT), iterations: 600000, hash: 'SHA-256' }, k, 256)) }
  async function good(key) { return hx(await crypto.subtle.digest('SHA-256', key)) === FP }
  let on = false, hooks = { actions: [] }, fails = 0, lockUntil = 0, ready = false, el = null;
  const listeners = [];
  const D = window.JSSDEV = {
    get on() { return on },
    isOn: () => on,
    onChange(fn) { listeners.push(fn); if (ready) fn(on) },
    setup(h) { hooks = Object.assign({ actions: [] }, h); bindLogo(); if (ready && !on && hooks.reset) hooks.reset() },
    open() { on ? panel() : prompt() },
  };
  const tell = () => { for (const f of listeners) try { f(on) } catch (e) {} };
  (async () => {
    try { const k = localStorage.getItem(KEY); if (k && /^[0-9a-f]{64}$/.test(k) && await good(unhx(k))) on = true; else if (k) localStorage.removeItem(KEY) } catch (e) {}
    ready = true; if (!on && hooks.reset) try { hooks.reset() } catch (e) {} tell();
  })();

  // ---- the secret gesture ----
  let taps = [];
  function bindLogo() {
    const sel = hooks.logo; if (!sel) return;
    document.addEventListener('pointerdown', e => {
      const hit = [...document.querySelectorAll(sel)].some(l => { const r = l.getBoundingClientRect(); return r.width && getComputedStyle(l).visibility !== 'hidden' && e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom && (l.closest('[hidden]') == null) && l.offsetParent !== null });
      if (!hit) return;
      const t = performance.now(); taps = taps.filter(x => t - x < 3000); taps.push(t);
      if (taps.length >= 7) { taps = []; D.open() }
    }, true);
  }
  const KON = ['ArrowUp', 'ArrowUp', 'ArrowDown', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'ArrowLeft', 'ArrowRight', 'KeyB', 'KeyA'];
  let ki = 0;
  addEventListener('keydown', e => { ki = e.code === KON[ki] ? ki + 1 : (e.code === KON[0] ? 1 : 0); if (ki === KON.length) { ki = 0; D.open() } }, true);

  // ---- the sheet ----
  function sheet(html) {
    close();
    el = document.createElement('div'); el.id = 'jssdev';
    el.innerHTML = `<style>#jssdev{position:fixed;inset:0;z-index:2147483000;display:grid;place-items:center;background:#000b;font-family:inherit;color:#eef0f4}
#jssdev .p{width:min(92vw,520px);max-height:88vh;overflow:auto;background:#15171c;border:1px solid #ffffff30;border-radius:14px;padding:18px;box-shadow:0 20px 60px #000}
#jssdev h2{margin:0 0 4px;font:inherit;font-size:20px;font-weight:700}#jssdev p{margin:0 0 12px;font-size:14px;color:#a8adb8}
#jssdev .g{display:grid;grid-template-columns:1fr 1fr;gap:8px}#jssdev button{font:inherit;font-size:15px;min-height:46px;border-radius:10px;border:1px solid #ffffff26;background:#232731;color:#fff;cursor:pointer;padding:6px 10px}
#jssdev button.on{background:#2f6b3a;border-color:#5fd17a}#jssdev button.x{background:#3a3f4b}#jssdev input{font:inherit;font-size:17px;width:100%;min-height:46px;border-radius:10px;border:1px solid #ffffff33;background:#0c0d10;color:#fff;padding:0 12px;margin-bottom:10px}
#jssdev .m{min-height:20px;font-size:14px;color:#ffb3a8;margin:6px 0 0}#jssdev .row{display:flex;gap:8px;margin-top:12px}#jssdev .row button{flex:1}</style><div class="p">${html}</div>`;
    el.addEventListener('pointerdown', e => { if (e.target === el) close() });
    document.body.appendChild(el);
    return el;
  }
  function close() { if (el) { el.remove(); el = null } }
  function prompt() {
    const s = sheet(`<h2>Developer Access</h2><p>Enter the studio password.</p><input type="password" autocomplete="off" aria-label="Password"><div class="row"><button class="x" data-a="no">Cancel</button><button data-a="go">Unlock</button></div><div class="m"></div>`);
    const inp = s.querySelector('input'), msg = s.querySelector('.m');
    setTimeout(() => inp.focus(), 50);
    const go = async () => {
      const now = Date.now(); if (now < lockUntil) { msg.textContent = 'Try again in a minute.'; return }
      const v = inp.value; inp.value = ''; if (!v) return; msg.textContent = 'Checking…';
      let key; try { key = await stretch(v) } catch (e) { msg.textContent = 'Not available in this browser.'; return }
      if (await good(key)) { on = true; fails = 0; try { localStorage.setItem(KEY, hx(key)) } catch (e) {} tell(); panel() }
      else { fails++; if (fails >= 5) { fails = 0; lockUntil = now + 60000 } msg.textContent = 'That is not it.' }
    };
    s.addEventListener('click', e => { const a = e.target.dataset && e.target.dataset.a; if (a === 'no') close(); if (a === 'go') go() });
    inp.addEventListener('keydown', e => { if (e.key === 'Enter') go(); e.stopPropagation() });
  }
  function panel() {
    const acts = hooks.actions || [];
    const btn = (a, i) => a.toggle ? `<button data-i="${i}" class="${a.toggle.get() ? 'on' : ''}">${a.label}: ${a.toggle.get() ? 'On' : 'Off'}</button>` : `<button data-i="${i}">${a.label}</button>`;
    const s = sheet(`<h2>Developer</h2><p>${hooks.game || 'This game'} · changes save right away.</p><div class="g">${acts.map(btn).join('')}</div><div class="row"><button class="x" data-a="lock">Lock Developer Mode</button><button data-a="no">Close</button></div><div class="m"></div>`);
    s.addEventListener('click', e => {
      const b = e.target.closest('button'); if (!b) return;
      if (b.dataset.a === 'no') return close();
      if (b.dataset.a === 'lock') { on = false; try { localStorage.removeItem(KEY) } catch (er) {} if (hooks.reset) try { hooks.reset() } catch (er) {} tell(); return close() }
      const a = acts[+b.dataset.i]; if (!a) return;
      try { if (a.toggle) a.toggle.set(!a.toggle.get()); else a.run(); } catch (er) { s.querySelector('.m').textContent = 'That did not work here.'; return }
      if (hooks.save) try { hooks.save() } catch (er) {}
      panel();
      const m = el && el.querySelector('.m'); if (m && a.done) { m.textContent = a.done; m.style.color = '#8fe3a3' }
    });
  }
})();
