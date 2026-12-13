# Wreck Rally recorded sound sprite (sfx3.mp3): every effect is a recording, nothing synthesized.
# Keeps the recorded takes of sfx2.mp3, rebuilds the few that had a synth layer mixed in (gunfire tail,
# crash2/crash4/boom1/boom2/wall) from the pure recordings, swaps the ringing metal bullet hit ("ting") for
# recorded bullets hitting a car, and adds the UI and event sounds that used to be Web Audio tones.
#   uv run --with numpy --with scipy --with imageio-ffmpeg python tools/rec_sfx.py "<Game Assets/Audio>" <scrap-dome/src/rec>
# Prints the FXI index to paste into index.html (and the lab's subset).
import sys, os, json, re, subprocess, numpy as np
from scipy.signal import butter, sosfilt
try: import imageio_ffmpeg; FF = imageio_ffmpeg.get_ffmpeg_exe()
except ImportError: FF = 'ffmpeg'
LIB, REC = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
SR = 32000
def n(d): return int(SR * d)
def load(p, nm=True):
    r = subprocess.run([FF, '-v', 'error', '-i', p, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True)
    x = np.frombuffer(r.stdout, np.float32).astype(float); return x / (np.max(np.abs(x)) + 1e-9) if nm else x
def L(rel): return load(os.path.join(LIB, rel))
def R(name): return load(os.path.join(REC, name))
def hp(x, f): return sosfilt(butter(2, f, 'highpass', fs=SR, output='sos'), x)
def lp(x, f): return sosfilt(butter(2, f, 'lowpass', fs=SR, output='sos'), x)
def fade(y, a=.004, b=.03):
    y = y.copy(); fa = min(len(y), n(a)); fb = min(len(y), n(b))
    if fa: y[:fa] *= np.linspace(0, 1, fa)
    if fb: y[-fb:] *= np.linspace(1, 0, fb) ** 2
    return y
def trim(x, d, a=0.0, f=.03): return fade(x[n(a):n(a) + n(d)], .002, f)
def pk(x, d, lead=.1, f=.06):
    # the loudest d-second window, starting a little before the peak
    e = np.convolve(np.abs(x), np.ones(n(.01)) / n(.01), 'same'); i = int(np.argmax(e)); a = max(0, min(len(x) - n(d), i - int(n(d) * lead)))
    return fade(x[a:a + n(d)], .003, f)
def onsets(x, thr=.3, gap=.08):
    e = np.convolve(np.abs(x), np.ones(n(.004)) / n(.004), 'same'); th = e.max() * thr; out = []; i = 0
    while i < len(e):
        if e[i] > th: out.append(i); i += n(gap)
        else: i += 1
    return out
def loudest_hits(x, k, d, thr=.3):
    o = onsets(x, thr); o = sorted(o, key=lambda i: -np.max(np.abs(x[i:i + n(.03)])))[:k]
    return [fade(x[max(0, i - n(.004)):max(0, i - n(.004)) + n(d)], .002, .05) for i in sorted(o)]
def lay(*parts):
    Ln = max(n(o) + len(p) for o, p in parts); y = np.zeros(Ln)
    for o, p in parts: y[n(o):n(o) + len(p)] += p
    return y
def sat(x, g=1.3): return np.tanh(x * g) / np.tanh(g)
def norm(x, pk=.89): return x / (np.max(np.abs(x)) + 1e-9) * pk
def loop(x, d, xf=.12):
    # a seamless loop: the steadiest d seconds, its end crossfaded into its start
    w = n(.05); e = np.array([np.std(np.abs(x[i:i + n(d)])) / (np.mean(np.abs(x[i:i + n(d)])) + 1e-9) for i in range(0, len(x) - n(d) - n(xf), w)])
    a = int(np.argmin(e)) * w; seg = x[a:a + n(d) + n(xf)].copy(); c = n(xf); t = np.linspace(0, 1, c)
    out = seg[:n(d)].copy(); out[:c] = seg[n(d):n(d) + c] * np.sqrt(1 - t) + seg[:c] * np.sqrt(t); return out

# ---- the existing sprite, cut by its index
FXI = json.loads('{"gat1": [0.15, 0.2], "gat2": [0.5, 0.2012], "gat3": [0.8511, 0.2081], "hit1": [1.2092, 0.1994], "hit2": [1.5586, 0.22], "hit3": [1.9286, 0.22], "crash1": [2.2986, 0.2865], "crash2": [2.7351, 0.36], "crash3": [3.2451, 0.8], "crash4": [4.1951, 0.8366], "wall": [5.1817, 0.55], "thud": [5.8817, 0.3], "wheel": [6.3317, 0.4199], "boom1": [6.9016, 1.3], "boom2": [8.3516, 1.46], "boom3": [9.9616, 0.5916], "missile": [10.7032, 0.7], "salvo": [11.5532, 0.77], "toomp": [12.4732, 0.45], "thunk": [13.0732, 0.45], "fwpop": [13.6732, 0.8], "zap": [14.6232, 0.6], "freeze": [15.3732, 0.9], "horn": [16.4232, 1.0], "pound": [17.5732, 0.9], "blink": [18.6232, 0.47], "rail": [19.2432, 0.96], "lock": [20.3532, 0.94], "strike": [21.4432, 1.61], "hole": [23.2032, 3.0], "implode": [26.3532, 1.26], "flame": [27.7632, 0.8], "tow": [28.7132, 0.6], "splat": [29.4632, 0.5], "spit": [30.1132, 0.44], "ghost": [30.7032, 1.5], "wail": [32.3532, 0.9], "spin": [33.4032, 1.4], "wind": [34.9532, 1.6], "roar": [36.7032, 1.2], "jet": [38.0532, 2.0], "shield": [40.2032, 0.5], "boost": [40.8532, 0.6], "flip": [41.6032, 0.9], "boing": [42.6532, 0.55]}')   # sfx2.mp3's index (0.9.7)
old = load(os.path.join(ROOT, 'sfx2.mp3'), False)   # the 0.9.7 sprite as shipped (git show 3ffcad7:sfx2.mp3 > sfx2.mp3); kept takes are not re-levelled
S = {k: old[n(a):n(a) + n(d)].copy() for k, (a, d) in FXI.items()}

# ---- gunfire: the recorded machine gun rounds, each with a recorded hall tail (Indoor Gun Acoustics MP5) instead of synth noise
mg = R('machinegun.opus'); ons = onsets(mg, .35, .045)
cand = sorted(range(2, len(ons) - 2), key=lambda k: -np.max(np.abs(mg[ons[k]:ons[k + 1]])))[:3]
mp5 = L('Weapons/Pole Position - The Indoor Gun Acoustics 2 Library/MP5 9mm - FIRING - Large Hall - Bursts - 1m Side - MKH8060.wav')
mo = onsets(mp5, .5, .06); tail = mp5[mo[-1] + n(.05):mo[-1] + n(.25)].copy(); tail = fade(lp(tail, 3000) / (np.max(np.abs(tail)) + 1e-9), .01, .08)
for j, k in enumerate(cand):
    a0 = ons[k] - n(.003); shot = mg[a0:ons[k + 1] - n(.004)].copy(); shot *= np.linspace(1, .55, len(shot))
    S['gat%d' % (j + 1)] = norm(sat(lay((0, shot * 1.1), (len(shot) / SR - .004, tail * .35)), 1.5), .95)
# ---- bullet hits: a hammer on an oil barrel (Pole Position, Metal Hit Sweeteners), Jacob's pick (Dec 12) over the ringing metal take
BAR = L('Impacts and Destruction/Pole Position - The Metal Hit Sweeteners Library/Oil Barrel - HIT - Hammer - Take 2.wav')
ob = sorted(onsets(BAR, .3, .08), key=lambda i: -np.max(np.abs(BAR[i:i + 300])))[:3]
hits = [fade(BAR[max(0, i - n(.002)):max(0, i - n(.002)) + n(.2)], .001, .05) for i in sorted(ob)]
for i, h in enumerate(hits): S['hit%d' % (i + 1)] = norm(lp(h, 5000), .9)
# ---- crashes, wall and booms that had the old synth version mixed under them: recordings only now
S['crash2'] = norm(trim(R('metal_03.opus'), .36))
S['crash4'] = norm(sat(lay((0, trim(R('metal_05.opus'), .84)), (.02, trim(R('bfh1_glass_breaking_01.opus'), .76) * .55))))
S['wall'] = norm(trim(R('metal_06.opus'), .55))
S['boom1'] = norm(sat(lay((0, trim(R('explosion-w1.opus'), 1.3, f=.3)), (0, trim(R('explosion-t1.opus'), .6, f=.15) * .3))))
S['boom2'] = norm(sat(lay((0, trim(R('explosion-w2.opus'), 1.3, f=.3)), (0, trim(R('explosion-t1.opus'), .6, f=.15) * .3))))
# ---- rebuilt takes sit at the old loudness (RMS match, soft-clipped), so the mix doesn't change
def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9
OLD = {k: old[n(a):n(a) + n(d)] for k, (a, d) in FXI.items()}
for k in ['gat1', 'gat2', 'gat3', 'hit1', 'hit2', 'hit3', 'crash2', 'crash4', 'wall', 'boom1', 'boom2']:
    g = 1.0
    for _ in range(8): y = np.tanh(S[k] * g); g *= min(4, rms(OLD[k]) / rms(y))
    S[k] = np.tanh(S[k] * g)
# ---- UI and events (were Web Audio tones)
S['click'] = norm(pk(L('Racing and Vehicles/344 Audio - Car Foley Vol. 1/VEHInt_LIGHTING CONTROL, RELEASE, HEADLIGHT FLASH_344 Audio_Car Foley Vol 1.wav'), .14, .1, .04), .8)
S['pick'] = norm(pk(L('Mechanical and Steampunk/BluezoneCorp - Industrial Lever Switch/Bluezone_BC0302_industrial_lever_switch_small_003.wav'), .3, .08, .08), .85)
S['cash'] = norm(pk(L('Anime, Arcade and UI/Freesound CC0/drop-coins-2_FlatHill_211454.mp3'), .55, .05, .2), .85)
S['tick'] = norm(pk(L('Mechanical and Steampunk/BluezoneCorp - Industrial Lever Switch/Bluezone_BC0302_industrial_lever_switch_014.wav'), .3, .06, .1), .9)
S['go'] = norm(pk(L('Racing and Vehicles/Pole Position - The Vehicle Doors and More Library/Man Lions Coach - VAR SFX - Horn Various - Mono - RSM191.wav'), .7, .05, .15), .9)
S['rank'] = norm(pk(L('Impacts and Destruction/Mechanical Wave - Cinematic Feel/DSGNBoom_Cinematic Hit_MWSFX_CF 05.wav'), 1.2, .05, .4), .9)
S['sting'] = norm(pk(L('Impacts and Destruction/Rogue Waves - Metal Tensions/MUSCStngr_Pick Scrape Down, Short, Overdriven_RogueWaves_MetalTensions.wav'), .8, .05, .25), .85)
S['jack'] = norm(pk(L('Racing and Vehicles/Bryan Gold - 1967 Corvette Convertible Work-Up/VEHDoor_1967 Corvette EXT-Drivers Door Open & Close 03_GoldSND_M1C 101419_aayuRl#mUfTk.wav'), .6, .15, .15), .9)
S['jump'] = norm(pk(L('Impacts and Destruction/Rescopic Sound - Distinct Whooshes/WHSH_Airy-Whoosh Wind Gust 11_RSCPC_DW.wav'), .5, .4, .15), .7)
S['beam'] = norm(pk(L('Impacts and Destruction/BluezoneCorp - High Voltage/Bluezone_BC0299_electricity_surge_discharge_electrical_arc_crackling_002_01.wav'), .2, .2, .04), .8)
RV = 'Racing and Vehicles/Freesound CC0/'
S['xbell'] = norm(pk(L(RV + 'railway-crossing-bell_mycompasstv_457125.mp3'), 3.0, .3, .4), .8)
S['train'] = norm(pk(L(RV + 'train-passing-155-horn-engine_FunWithSound_593092.mp3'), 4.0, .35, 1.0), .9)
S['skid'] = norm(loop(hp(L(RV + 'chrysler-tire-squeal-02_audible-edge_71737.mp3'), 400), 1.2), .8)

# ---- pack: silent gaps between takes, JSON index, phone EQ untouched (the takes are already levelled)
GAP = n(.15); idx = {}; out = [np.zeros(GAP)]; pos = GAP
for k, x in S.items():
    x = np.clip(x, -.99, .99); idx[k] = [round(pos / SR, 4), round(len(x) / SR, 4)]; out += [x, np.zeros(GAP)]; pos += len(x) + GAP
y = np.concatenate(out); pcm = (y * 32767).astype(np.int16).tobytes()
subprocess.run([FF, '-y', '-v', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '1', '-i', '-', '-b:a', '80k', os.path.join(ROOT, 'sfx3.mp3')], input=pcm, check=True)
print(json.dumps(idx))
