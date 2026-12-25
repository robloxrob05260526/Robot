"""《鋼穹》原創配樂產生器：以 numpy 合成五首可無縫循環的曲目。
用法：python3 tools/make_music.py   （需要 numpy、scipy、ffmpeg）"""
import subprocess, sys, os
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), '..', 'public', 'music')
rng = np.random.default_rng(7)

def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def filt(x, f, kind='low', order=2):
    return sosfilt(butter(order, np.clip(np.atleast_1d(f), 20, SR * .45) if kind == 'band' else f, kind, fs=SR, output='sos'), x)
def env(n, a, d, s, r):
    t = np.arange(n) / SR; L = n / SR
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    return e * np.clip((L - t) / max(r, 1e-4), 0, 1)
def saw(f, n, ph=0.0): return 2 * ((np.arange(n) * f / SR + ph) % 1) - 1
def supersaw(f, n, det=.008, v=5):
    return sum(saw(f * (1 + det * (i - v // 2) / (v // 2)), n, rng.random()) for i in range(v)) / v

class Song:
    def __init__(s, bpm, bars):
        s.beat = 60 / bpm; s.n = int(round(bars * 4 * s.beat * SR)); s.bars = bars
        s.bus = {}
    def add(s, bus, beat, x, g=1.0, pan=0.0):
        b = s.bus.setdefault(bus, np.zeros((s.n, 2)))
        i = int(beat * s.beat * SR) % s.n
        l, r = g * np.cos((pan + 1) * np.pi / 4) * 1.414, g * np.sin((pan + 1) * np.pi / 4) * 1.414
        idx = (np.arange(len(x)) + i) % s.n      # 尾音繞回開頭，確保循環無縫
        np.add.at(b, (idx, 0), x * l); np.add.at(b, (idx, 1), x * r)
    def dur(s, beats): return int(beats * s.beat * SR)

# ---- 樂器 ----
def kick():
    n = int(.42 * SR); t = np.arange(n) / SR
    f = 46 + 130 * np.exp(-t * 34)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8.5)
    x[:300] += rng.normal(0, .5, 300) * np.linspace(1, 0, 300)
    return np.tanh(x * 2.2)
def snare(big=False):
    n = int((.5 if big else .28) * SR); t = np.arange(n) / SR
    x = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 26) * .8 + filt(rng.normal(0, 1, n), 1500, 'high') * np.exp(-t * (9 if big else 17)) * .75
    return np.tanh(x * 1.6)
def hat(o=False):
    n = int((.22 if o else .05) * SR); t = np.arange(n) / SR
    return filt(rng.normal(0, 1, n), 7500, 'high') * np.exp(-t * (16 if o else 75))
def tom(f):
    n = int(.6 * SR); t = np.arange(n) / SR
    return np.tanh(np.sin(2 * np.pi * np.cumsum(f * (1 + .7 * np.exp(-t * 20))) / SR) * np.exp(-t * 6) * 2 + filt(rng.normal(0, 1, n), 900) * np.exp(-t * 20))
def crash():
    n = int(2.4 * SR); t = np.arange(n) / SR
    return filt(rng.normal(0, 1, n), 4200, 'high') * np.exp(-t * 2.1)
def bass(m, n, cut=700):
    f = hz(m); x = saw(f, n) + saw(f * 1.006, n) + np.sign(np.sin(2 * np.pi * f / 2 * np.arange(n) / SR)) * .6
    return np.tanh(filt(x, cut) * 1.2) * env(n, .003, .12, .6, .02)
def chug(m, n, mute=True):
    """失真強力和弦：根音＋五度＋八度，雙軌錄音感"""
    x = sum(saw(hz(m + k) * (1 + d), n, rng.random()) for k in (0, 7, 12) for d in (-.002, .002)) / 3
    x = np.tanh(filt(x, 120, 'high') * 7)
    x = filt(filt(x, 1500 if mute else 3800), 90, 'high')
    return x * (env(n, .002, .07, .12, .02) if mute else env(n, .004, .9, .7, .06))
def pad(ms, n, cut=2200):
    x = sum(supersaw(hz(m), n) for m in ms) / len(ms) ** .6
    return filt(x, cut) * env(n, .35, 1, .9, .5)
def brass(ms, n):
    x = sum(supersaw(hz(m), n, .004) for m in ms) / len(ms) ** .6
    return np.tanh(filt(x, 2600) * 1.6) * env(n, .03, .35, .55, .12)
def lead(m, n, vib=True):
    t = np.arange(n) / SR
    f = hz(m) * (1 + (.006 * np.sin(2 * np.pi * 5.6 * t) * np.clip(t * 4 - .6, 0, 1) if vib else 0))
    p = np.cumsum(f * np.ones(n)) / SR
    x = (2 * (p % 1) - 1) * .6 + np.sign(np.sin(2 * np.pi * p * 1.003)) * .35
    return np.tanh(filt(x, 3800) * 1.5) * env(n, .008, .3, .7, .05)
def pluck(m, n):
    x = supersaw(hz(m), n, .005, 3); t = np.arange(n) / SR
    return filt(x, 3000) * np.exp(-t * 9)
def choir(ms, n):
    x = sum(supersaw(hz(m), n, .012) for m in ms) / len(ms) ** .6
    return (filt(x, [500, 900], 'band') + .6 * filt(x, [1000, 1500], 'band')) * 1.6 * env(n, .5, 1, .95, .6)
def bell(m, n):
    t = np.arange(n) / SR; f = hz(m)
    return np.sin(2 * np.pi * f * t + 2.2 * np.exp(-t * 5) * np.sin(2 * np.pi * f * 3.5 * t)) * np.exp(-t * 2.4)

def reverb(x, sec=2.2, cut=5000):
    n = int(sec * SR); t = np.arange(n) / SR
    out = np.zeros_like(x)
    for c in range(2):
        ir = filt(rng.normal(0, 1, n), cut) * np.exp(-t * 6.9 / sec); ir /= np.sqrt((ir ** 2).sum())
        y = fftconvolve(np.concatenate([x[-n:, c], x[:, c]]), ir)[n:n + len(x)]  # 循環殘響
        out[:, c] = y
    return out
def delay(s, x, beats, fb=.38, k=4):
    d = int(beats * s.beat * SR); y = x.copy(); g = fb
    for i in range(1, k + 1):
        y += np.roll(x[:, ::-1] if i % 2 else x, d * i, axis=0) * g; g *= fb
    return y

def finish(s, name, mix, pump=None):
    m = np.zeros((s.n, 2)); wet = np.zeros((s.n, 2))
    duck = np.ones(s.n)
    if pump:
        L = s.dur(1); c = 1 - pump * np.exp(-np.arange(L) / SR * 11)
        for b in range(s.bars * 4):
            i = int(b * s.beat * SR); e = min(i + L, s.n); duck[i:e] = c[:e - i]
    for b, (g, w, d) in mix.items():
        if b not in s.bus: continue
        x = s.bus[b] * g
        if d: x = x * duck[:, None]
        m += x; wet += x * w
    m += reverb(wet)
    m = m / np.percentile(np.abs(m), 99.7) * .95
    m = np.tanh(m) * .86
    p = f'/tmp/{name}.wav'
    from scipy.io import wavfile
    wavfile.write(p, SR, (m * 32767).astype(np.int16))
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', p, '-c:a', 'libmp3lame', '-b:a', '112k', f'{OUT}/{name}.mp3'], check=True)
    print(name, f'{s.n / SR:.3f}s')

def drums(s, bars, pat='drive', fillEvery=8):
    K, S, SB, H, O = kick(), snare(), snare(True), hat(), hat(True)
    for b in bars:
        t = b * 4
        fill = (b + 1) % fillEvery == 0
        kk = {'drive': [0, .75, 1.5, 2, 2.75, 3.5], 'four': [0, 1, 2, 3], 'blast': [i * .25 for i in range(16) if i % 4 != 2], 'half': [0, .5, 2.75]}[pat]
        sn = [2] if pat == 'half' else [1, 3]
        for k in kk:
            if not (fill and k >= 2): s.add('kick', t + k, K)
        for k in sn:
            if not (fill and k >= 2): s.add('snare', t + k, SB if pat == 'half' else S)
        for i in range(16):
            s.add('hat', t + i * .25, O if i % 8 == 6 else H, .9 if i % 2 == 0 else .45, .3)
        if fill:
            for i, k in enumerate([2, 2.25, 2.5, 2.75, 3, 3.25, 3.5, 3.75]):
                s.add('snare', t + k, S, .5 + i * .06)
                s.add('tom', t + k, tom([180, 180, 150, 150, 120, 120, 90, 90][i]), .8, (i - 4) / 6)
        if b % fillEvery == 0: s.add('crash', t, crash())

def battle1():      # 霓虹廢都：電子搖滾，E 小調
    s = Song(152, 32); R = 40
    prog = [0, 0, -4, -2, 0, 0, 3, -2]
    third = {0: 3, -4: 4, -2: 4, 3: 4}
    mel = [[(0, 64, 1.5), (1.5, 67, .5), (2, 71, 2)], [(0, 69, 1), (1, 67, 1), (2, 66, 2)], [(0, 64, 1.5), (1.5, 67, .5), (2, 72, 2)], [(0, 71, .75), (.75, 69, .75), (1.5, 66, 2.5)],
           [(0, 71, 1.5), (1.5, 74, .5), (2, 76, 2)], [(0, 74, 1), (1, 71, 1), (2, 67, 2)], [(0, 67, .75), (.75, 71, .75), (1.5, 74, 1), (2.5, 79, 1.5)], [(0, 78, 1.5), (1.5, 74, 1), (2.5, 69, 1.5)]]
    for b in range(32):
        t = b * 4; r = R + prog[b % 8]; q = third[prog[b % 8]]
        for i in range(16): s.add('bass', t + i * .25, bass(r - 12 + (12 if i % 4 == 3 else 0), s.dur(.23), 600 + 500 * (b % 8) / 8))
        if b >= 4:
            for i, k in enumerate([0, .25, .5, 1, 1.25, 1.75, 2, 2.25, 2.5, 3, 3.5]): s.add('gtr', t + k, chug(r, s.dur(.24)), .9, -.6 if i % 2 else .6)
        if 16 <= b:
            for p in (-.8, .8): s.add('gtr', t, chug(r, s.dur(3.9), False), .55, p)
        s.add('pad', t, pad([r + 12, r + 12 + q, r + 19, r + 24], s.dur(4.3)), 1)
        for i in range(16): s.add('arp', t + i * .25, pluck(r + 24 + [0, 7, 12, 12 + q, 19, 12 + q, 12, 7][i % 8], s.dur(.6)), .8, np.sin(i))
        if 8 <= b < 16 or b >= 24:
            for k, m, d in mel[b % 8]:
                s.add('lead', t + k, lead(m, s.dur(d * .97)))
                if b >= 24: s.add('lead', t + k, lead(m + 12, s.dur(d * .97)), .4, .4)
    drums(s, range(0, 32), 'four'); 
    s.bus['lead'] = delay(s, s.bus['lead'], .75); s.bus['arp'] = delay(s, s.bus['arp'], .75, .3)
    finish(s, 'battle1', dict(kick=(.95, .02, 0), snare=(.5, .15, 0), hat=(.12, .02, 0), tom=(.5, .1, 0), crash=(.2, .2, 0), bass=(.42, 0, 1), gtr=(.3, .06, 1), pad=(.2, .3, 1), arp=(.17, .25, 1), lead=(.27, .22, 0)), .6)

def battle2():      # 赤砂／極凍：軍樂＋重金屬，D 小調
    s = Song(140, 32); R = 38
    prog = [0, 0, -2, -4, 0, 5, -4, -5]; q3 = {0: 3, -2: 4, -4: 4, 5: 3, -5: 4}
    horn = [[(0, 0, 2), (2, 7, 2)], [(0, 8, 1.5), (1.5, 7, 2.5)], [(0, 5, 2), (2, 3, 1), (3, 2, 1)], [(0, 3, 4)], [(0, 0, 2), (2, 7, 2)], [(0, 12, 1.5), (1.5, 10, .5), (2, 8, 2)], [(0, 7, 1), (1, 8, 1), (2, 10, 2)], [(0, 11, 4)]]
    for b in range(32):
        t = b * 4; r = R + prog[b % 8]; q = q3[prog[b % 8]]
        gal = [0, .5, .75, 1, 1.5, 1.75, 2, 2.5, 2.75, 3, 3.5, 3.75]
        for k in gal:
            s.add('bass', t + k, bass(r - 12, s.dur(.24), 800))
            if b >= 8:
                s.add('gtr', t + k, chug(r, s.dur(.22)), .9, -.65); s.add('gtr', t + k, chug(r, s.dur(.22)), .9, .65)
        for i in range(8): s.add('str', t + i * .5, brass([r + 24, r + 24 + q], s.dur(.4)) , .7, -.3)
        s.add('pad', t, choir([r + 12, r + 12 + q, r + 19], s.dur(4.4)))
        if b >= 4 and (b // 8) != 2:
            for k, m, d in horn[b % 8]: s.add('horn', t + k, brass([R + 24 + m, R + 12 + m], s.dur(d * .95)))
        if 16 <= b < 24:
            for i in range(16): s.add('lead', t + i * .25, lead(r + 36 + [0, q, 7, 12, 7, q, 0, -5][(i * 3 + b) % 8], s.dur(.24), False), .8)
        for k in ([0, 1.5, 2, 3, 3.5] if b % 2 else [0, 1.5, 2.5]): s.add('tom', t + k, tom(70 if k == 0 else 95), 1, .2)
    drums(s, range(0, 8), 'half'); drums(s, range(8, 32), 'drive')
    s.bus['lead'] = delay(s, s.bus['lead'], .75, .3)
    finish(s, 'battle2', dict(kick=(.85, .02, 0), snare=(.5, .2, 0), hat=(.1, .02, 0), tom=(.42, .25, 0), crash=(.2, .2, 0), bass=(.4, 0, 1), gtr=(.32, .05, 1), pad=(.3, .4, 0), str=(.14, .3, 0), horn=(.3, .35, 0), lead=(.18, .2, 0)), .35)

def boss():         # 首領戰：高速、半音壓迫、合唱
    s = Song(174, 40); R = 36
    prog = [0, 0, 1, 0, 0, 0, 3, 1, -4, -4, -2, -2, 0, 0, 1, -1]
    for b in range(40):
        t = b * 4; r = R + prog[b % 16]
        for i in range(16): s.add('bass', t + i * .25, bass(r - (0 if i % 8 == 5 else 12), s.dur(.23), 900))
        if b >= 4:
            for i in range(16):
                if i % 8 not in (3, 6): 
                    s.add('gtr', t + i * .25, chug(r + (1 if i == 14 else 0), s.dur(.23)), .9, -.7); s.add('gtr', t + i * .25, chug(r + (1 if i == 14 else 0), s.dur(.23)), .9, .7)
        minor = [r + 12, r + 15, r + 19, r + 24]
        s.add('pad', t, choir(minor, s.dur(4.4)), 1)
        if b >= 8:
            for k in (0, 1.5, 3): s.add('horn', t + k, brass(minor[:3], s.dur(.9 if k < 3 else .8)))
        if b >= 24:
            hi = [84, 83, 79, 75, 84, 86, 87, 83][b % 8]
            s.add('lead', t, lead(hi, s.dur(2.9))); s.add('lead', t + 3, lead(hi - 4 if b % 2 else hi + 3, s.dur(.95)))
        for i in range(16): s.add('arp', t + i * .25, pluck(r + 36 + [0, 1, 3, 7, 3, 1, 0, -1][i % 8], s.dur(.4)), .8, np.sin(i * 1.7))
    drums(s, range(0, 4), 'half', 4); drums(s, range(4, 24), 'drive'); drums(s, range(24, 40), 'blast')
    s.bus['lead'] = delay(s, s.bus['lead'], .75)
    finish(s, 'boss', dict(kick=(.8, .01, 0), snare=(.5, .15, 0), hat=(.1, .02, 0), tom=(.45, .15, 0), crash=(.2, .2, 0), bass=(.4, 0, 1), gtr=(.34, .04, 1), pad=(.42, .4, 0), horn=(.24, .3, 0), lead=(.2, .3, 0), arp=(.13, .2, 0)), .35)

def hangar():       # 機庫：緩慢、遼闊
    s = Song(84, 16); prog = [(45, 3), (41, 4), (48, 4), (43, 4)]
    for b in range(16):
        t = b * 4; r, q = prog[(b // 2) % 4]
        if b % 2 == 0:
            s.add('pad', t, pad([r, r + 7, r + 12, r + 12 + q, r + 19], s.dur(8.6), 1300)); s.add('choir', t, choir([r + 12, r + 19, r + 24], s.dur(8.6)), .5)
        for i in range(8): s.add('arp', t + i * .5, pluck(r + 24 + [0, 7, 12, 12 + q, 14, 12 + q, 7, 12][i], s.dur(1)), .7, np.sin(i * 2))
        if b % 2 == 0:
            for k, m in [(0, 24), (1.5, 31), (3, 24 + q), (5, 26), (6.5, 24)]: s.add('bell', t + k, bell(r + 12 + m - 0, s.dur(4)), .7, .3)
        s.add('kick', t, kick(), .8); s.add('kick', t + 2.5, kick(), .5)
        if b >= 4: s.add('snare', t + 2, snare(True), .5)
        if b >= 8:
            for i in range(8): s.add('hat', t + i * .5, hat(), .6, -.3); s.add('bass', t + i * .5, bass(r - 12, s.dur(.45), 350), .7)
    s.bus['arp'] = delay(s, s.bus['arp'], .75, .5); s.bus['bell'] = delay(s, s.bus['bell'], 1.5, .4)
    finish(s, 'hangar', dict(kick=(.5, .1, 0), snare=(.2, .5, 0), hat=(.08, .1, 0), bass=(.3, 0, 0), pad=(.34, .5, 0), choir=(.3, .5, 0), arp=(.2, .4, 0), bell=(.16, .6, 0)))

def orbit():        # 軌道要塞：冷冽的弦樂與脈衝
    s = Song(160, 32); prog = [(42, 3), (38, 4), (45, 4), (40, 4), (42, 3), (47, 3), (38, 4), (37, 4)]
    mel = [(0, 66, 3), (3, 69, 1), (4, 73, 3), (7, 71, 1), (8, 69, 3), (11, 71, 1), (12, 68, 4), (16, 66, 3), (19, 73, 1), (20, 74, 3), (23, 73, 1), (24, 69, 2), (26, 74, 2), (28, 77, 4)]
    for b in range(32):
        t = b * 4; r, q = prog[b % 8]
        for i in range(16):
            s.add('bass', t + i * .25, bass(r - 12, s.dur(.22), 500 + 60 * i), .9 if i % 4 else .4)
            s.add('arp', t + i * .25, pluck(r + 24 + [0, 12, 7, 12, 12 + q, 12, 7, 12][i % 8], s.dur(.5)), .8, np.sin(i))
        for i in range(8): s.add('str', t + i * .5, brass([r + 12, r + 12 + q, r + 19], s.dur(.42)), .9 if i % 3 == 0 else .45, -.3)
        s.add('pad', t, pad([r + 12, r + 12 + q, r + 19, r + 24], s.dur(4.4), 2600))
        if b >= 16:
            for p in (-.8, .8): s.add('gtr', t, chug(r, s.dur(3.9), False), .7, p)
    for rep in (1, 2, 3):
        for k, m, d in mel:
            s.add('lead', rep * 32 + k, lead(m + (12 if rep == 3 else 0), s.dur(d * .97)))
            if rep >= 2: s.add('choir', rep * 32 + k, choir([m, m - 12], s.dur(d * 1.05)))
    drums(s, range(0, 32), 'four')
    s.bus['lead'] = delay(s, s.bus['lead'], .75)
    finish(s, 'orbit', dict(kick=(.9, .02, 0), snare=(.42, .2, 0), hat=(.11, .02, 0), tom=(.4, .1, 0), crash=(.2, .2, 0), bass=(.4, 0, 1), str=(.2, .25, 1), gtr=(.26, .06, 1), pad=(.22, .3, 1), choir=(.4, .4, 0), arp=(.17, .25, 1), lead=(.24, .3, 0)), .6)

os.makedirs(OUT, exist_ok=True)
ALL = dict(battle1=battle1, battle2=battle2, boss=boss, hangar=hangar, orbit=orbit)
for k in (sys.argv[1:] or ALL): ALL[k]()
