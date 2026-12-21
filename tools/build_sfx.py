"""All sound effects, synthesised. Drop-in replacements: put a file with the same name in game/assets/sfx."""
import sys, wave, numpy as np
from scipy.signal import butter, sosfilt
SR = 22050; rng = np.random.default_rng(1)
def t(d): return np.arange(int(SR * d)) / SR
def env(x, a=.005, r=.05):
    n = len(x); e = np.ones(n); na, nr = int(a * SR) + 1, int(r * SR) + 1; e[:na] = np.linspace(0, 1, na); e[-nr:] *= np.linspace(1, 0, nr) ** 1.5; return x * e
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo / SR * 2, min(hi / SR * 2, .99)], 'band', output='sos'), x)
def lp(x, f, o=2): return sosfilt(butter(o, f / SR * 2, output='sos'), x)
def noise(d): return rng.normal(size=int(SR * d))
def osc(f, kind='saw'):
    p = np.cumsum(f) / SR; return 2 * (p % 1) - 1 if kind == 'saw' else np.sin(2 * np.pi * p)
def voice(f0, forms, d, breath=.05):
    src = osc(f0) * .7 + noise(d)[:len(f0)] * breath; o = 0
    for (a, b, g) in forms:
        fc = np.linspace(a, b, 8); seg = np.array_split(np.arange(len(src)), 8); y = np.zeros(len(src))
        for k in range(8):
            w = np.interp(np.arange(len(src)), [seg[k][0] - len(src) / 8, seg[k][0] + len(src) / 16, seg[k][-1] + len(src) / 8], [0, 1, 0]); y += bp(src, fc[k] * .82, fc[k] * 1.2) * w
        o = o + g * y
    return o
def save(name, x, vol=.8):
    x = np.asarray(x); x = x / (np.abs(x).max() + 1e-9) * vol
    with wave.open(f'{sys.argv[1]}/{name}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def pad(*xs):
    n = max(len(x) for x in xs); return sum(np.pad(x, (0, n - len(x))) for x in xs)
def at(x, s): return np.concatenate([np.zeros(int(s * SR)), x])
# munches: wet crunch pairs
for i in range(4):
    c = lambda s: env(bp(noise(.07) * (rng.random(int(SR * .07)) > .72), 700, 4200) * 2.2 + lp(noise(.07), 420) * 1.5, .002, .05)
    save(f'munch{i+1}', pad(c(0), at(c(1) * .8, .10 + .01 * i), at(c(2) * .5, .21)), .75)
# gulp: falling blip with a throat 'glorp'
for i in range(2):
    T = t(.26); f = 330 * np.exp(-T * 7) + 85 + 60 * np.exp(-((T - .17) / .03) ** 2); save(f'gulp{i+1}', env(osc(f * (1 - .12 * i), 'sin') + .25 * bp(noise(.26), 200, 900) * np.exp(-T * 18), .01, .08), .8)
# weasel 'dook' chatter and squeaks (pitched down by the game as he fattens)
for i in range(4):
    d = [.12, .15, .11, .20][i]; T = t(d); f = 520 * (1 + .5 * np.sin(np.pi * T / d) * [1, .7, 1.3, .9][i]) + 22 * np.sin(2 * np.pi * 38 * T); save(f'dook{i+1}', env(voice(f, [(700, 1250, 1), (1900, 2500, .5), (3300, 3600, .2)], d, .10), .008, .04), .7)
for i in range(3):
    d = [.17, .22, .13][i]; T = t(d); f = np.interp(T / d, [0, .3, 1], [[1100, 1750, 1300], [1500, 1900, 900], [1300, 2100, 1900]][i]) + 30 * np.sin(2 * np.pi * 45 * T); save(f'squeak{i+1}', env(voice(f, [(1500, 2100, 1), (3100, 3500, .5)], d, .06), .006, .05), .6)
# burps
for i in range(3):
    d = [.55, .85, 1.25][i]; T = t(d); f = (78 - 18 * T / d - 8 * i) * (1 + .10 * lp(noise(d), 30) / .05 * .25); g = np.clip(osc(f) + .4, 0, 2) * (.75 + .25 * np.sign(np.sin(2 * np.pi * (21 - 3 * i) * T))); x = 0
    for a, b, k in [(420, 620, 1), (900, 1150, .6), (2300, 2400, .18)]: x = x + k * bp(g, a * .7, b * 1.25)
    save(f'burp{i+1}', env(x + .06 * bp(noise(d), 500, 1800), .03, .16), .85)
# steps, thuds, boings, wobble
for i in range(3): T = t(.09); save(f'step{i+1}', env(lp(noise(.09), 700 + 160 * i) * np.exp(-T * 45), .002, .03), .5)
for i in range(3): T = t(.30); save(f'thud{i+1}', env(np.sin(2 * np.pi * np.cumsum(120 * np.exp(-T * 16) + 44 - 4 * i) / SR) * np.exp(-T * 11) + .25 * lp(noise(.30), 260) * np.exp(-T * 22), .002, .08), .9)
T = t(.62); f = 150 + 95 * np.exp(-T * 3.2) * np.sin(2 * np.pi * (15 - 8 * T) * T) + 60 * np.exp(-T * 9); save('boing', env((np.sin(2 * np.pi * np.cumsum(f) / SR) + .35 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * np.exp(-T * 4), .003, .1), .8)
T = t(.5); save('wobble', env(sum(np.sin(2 * np.pi * np.cumsum((210 + 60 * k) * (1 + .22 * np.sin(2 * np.pi * 7.5 * T))) / SR) / (k + 1) for k in range(3)) * np.exp(-T * 5), .02, .12), .5)
T = t(.12); save('snap', env(bp(noise(.12), 1500, 6000) * np.exp(-T * 60) + .5 * np.sin(2 * np.pi * np.cumsum(900 * np.exp(-T * 30) + 200) / SR) * np.exp(-T * 35), .001, .03), .6)
for i, f0 in enumerate([2400, 2900]): T = t(.10); save(f'mouse{i+1}', env(np.sin(2 * np.pi * np.cumsum(f0 + 700 * np.sin(np.pi * T / .1) + 120 * np.sin(2 * np.pi * 60 * T)) / SR), .008, .03), .35)
# tier-up fanfare: silly kazoo-ish triad
x = []
for k, (n, s) in enumerate([(392, 0), (494, .10), (587, .20), (784, .32)]):
    d = .16 if k < 3 else .55; T = t(d); f = n * (1 + .012 * np.sin(2 * np.pi * 6.5 * T)); x.append(at(env(voice(f, [(900, 1100, 1), (2000, 2300, .6)], d, .02) + .4 * np.sin(2 * np.pi * np.cumsum(f) / SR) * .25, .01, .09), s))
save('tierup', pad(*x), .75)
T = t(.05); save('tap', env(np.sin(2 * np.pi * np.cumsum(620 + 500 * T / .05) / SR), .003, .03), .4)
# garden ambience: breeze and birds, loops
d = 12.0; n = int(SR * d); b = lp(rng.normal(size=n), 520) * (.6 + .4 * np.sin(2 * np.pi * np.arange(n) / n * 2)); b = b / np.abs(b).max() * .22; f = SR // 2; b[:f] = b[:f] * np.linspace(0, 1, f) + b[-f:] * np.linspace(1, 0, f); b = b[:-f]
for _ in range(15):
    s = rng.integers(0, len(b) - SR); f0 = rng.uniform(2600, 4300)
    for k in range(rng.integers(2, 6)): T = t(.075); c = env(np.sin(2 * np.pi * np.cumsum(f0 * (1 + .18 * np.sin(np.pi * T / .075 * rng.uniform(.7, 1.6)))) / SR), .01, .03) * rng.uniform(.02, .07); q = s + int(k * .11 * SR); b[q:q + len(c)] += c[:max(0, len(b) - q)]
save('ambience', b, .35)
