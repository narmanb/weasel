"""Sculpts food, prey and scenery. Each prop: a colour-carrying distance field -> smooth coloured mesh.
Colour alpha = gloss (or fur length for critters)."""
import sys, struct, numpy as np
from multiprocessing import Pool
from sdf import *

def C(h, a=0.3):
    h = h.lstrip('#'); c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]); c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    return np.array([*c, a], np.float32)
class F:
    """union of coloured parts"""
    def __init__(s, k=0.02): s.d = None; s.k = k
    def add(s, d, c, k=None, ck=0.03):
        c = np.broadcast_to(np.asarray(c, np.float32), d.shape + (4,))
        if s.d is None: s.d, s.c = d.copy(), c.copy(); return s
        t = sstep(ck, -ck, d - s.d)[..., None]; s.c = s.c * (1 - t) + c * t
        k = s.k if k is None else k; s.d = smin(s.d, d, k) if k > 0 else np.minimum(s.d, d); return s
    def cut(s, d, c=None, k=0.02):
        if c is not None:
            t = sstep(-0.02, 0.02, -d - s.d)[..., None]; s.c = s.c * (1 - t) + np.asarray(c, np.float32) * t
        s.d = smax(s.d, -d, k); return s
def xyz(p): return p[..., 0], p[..., 1], p[..., 2]
def cyl(p, c, r, h, e=0.03):
    x, y, z = xyz(p - v(*c)); q = np.stack([np.sqrt(x * x + z * z) - r + e, np.abs(y) - h + e], -1)
    return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - e
def torus(p, c, R, r):
    x, y, z = xyz(p - v(*c)); return np.sqrt((np.sqrt(x * x + z * z) - R) ** 2 + y * y) - r
def noise(p, s=1.0, seed=0):
    x, y, z = xyz(p * s + seed * 1.7)
    return (np.sin(x * 1.7 + 1.3 * np.sin(y * 1.1 + z)) + np.sin(y * 2.1 + 1.1 * np.sin(z * 1.3 + x)) + np.sin(z * 1.9 + 1.2 * np.sin(x * 1.2 + y))) / 3
def fbm(p, s=1.0, seed=0): return noise(p, s, seed) * .55 + noise(p, s * 2.1, seed + 3) * .3 + noise(p, s * 4.3, seed + 7) * .15
def cmix(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]

def cheese(p):
    x, y, z = xyz(p); a = 0.42
    R = np.sqrt(x * x + (z + .8) ** 2); f = np.maximum(R - 1.65, np.abs(y) - .42)
    w = np.maximum(np.abs(x) * np.cos(a) - (z + .8) * np.sin(a), f); w = smax(np.abs(x) * np.cos(a) - (z + .8) * np.sin(a), f, .08) - .02
    body = cmix(C('f7c948', .45), C('e8932a', .5), sstep(1.56, 1.62, R)); body = cmix(body, C('fbdc7a', .45), sat(fbm(p, 3) * .5 + .2))
    o = F().add(w, body)
    for c, r in [((.34, .1, .35), .17), ((-.36, -.12, .1), .13), ((.05, .42, .3), .16), ((-.15, .43, -.15), .10), ((.44, -.18, .62), .11), ((-.42, .2, .52), .15), ((.22, .42, .62), .10), ((.12, -.05, -.62), .09)]:
        o.cut(sphere(p, c, r), C('e0a02c', .3), .03)
    return o
def strawberry(p):
    x, y, z = xyz(p); r = np.sqrt(x * x + z * z); prof = .72 * np.sqrt(sat((y + 1.0) / 1.55)) * sstep(.95, .25, y) ** .4
    d = smax(ellipsoid(p, (0, .05, 0), (.78, .92, .78)), (r - (.16 + .62 * sat((y + .95) / 1.2))) * .8, .2)
    th = np.arctan2(z, x); u = th * 7 / np.pi * 1.0; row = np.floor(y * 5); du = (u + row * .5) % 1 - .5; dv = (y * 5) % 1 - .5
    seed = sstep(.26, .1, np.sqrt((du * .8) ** 2 + dv ** 2)); d = d + seed * .018
    c = cmix(C('d9152b', .8), C('f3d36b', .5), sstep(.2, .1, np.sqrt((du * 1.2) ** 2 + (dv * .9) ** 2))); c = cmix(c, C('f2a08a', .7), sstep(.55, .85, y) * .8)
    o = F().add(d, c)
    for i in range(7):
        a = i * 2 * np.pi / 7; q = p - v(0, .80, 0); q = q @ roty(a)
        o.add(ellipsoid(q, (0, -.03 - 0 * i, .30), (.13, .035, .34), rotx(.35)), C('4f9a2f', .35), .02)
    return o.add(capsule(p, (0, .8, 0), (.06, 1.05, .03), .05, .04), C('6aa83a', .3))
def blueberry(p):
    d = ellipsoid(p, (0, 0, 0), (.95, .86, .95)); c = cmix(C('2c3f86', .35), C('7d92cf', .1), sat(fbm(p, 2.2) * .9 + .15)); o = F().add(d, c)
    x, y, z = xyz(p); th = np.arctan2(z, x); r = np.sqrt(x * x + z * z)
    o.add(torus(p, (0, .84, 0), .27 + .05 * np.cos(th * 5), .06), C('1f2a5c', .3), .05); return o.cut(sphere(p, (0, 1.0, 0), .22), C('1a2350', .2), .05)
def sausage(p):
    x, y, z = xyz(p); q = np.stack([x + .32 * (z * z) - .15, y, z], -1); d = capsule(q, (0, 0, -.75), (0, 0, .75), .30); d = d + .010 * np.sin(z * 9)
    c = cmix(C('a8431f', .85), C('6e2412', .7), sstep(.35, .6, fbm(p, 2.6))); g = sstep(.05, .0, np.abs(((z + x * .8) * 2.4) % 1 - .5) - .06) * sstep(0, .15, y); c = cmix(c, C('3d150c', .5), g * .85)
    o = F().add(d, c)
    for s in (-1, 1): o.add(capsule(q, (0, 0, s * 1.02), (0, .03, s * 1.18), .10, .05), C('d79a66', .5), .08)
    return o
def drumstick(p):
    m = ellipsoid(p, (0, .05, -.35), (.60, .56, .72)); m = smin(m, capsule(p, (0, 0, .1), (0, 0, .72), .30, .15), .3) + .018 * noise(p, 7)
    c = cmix(C('c9742a', .85), C('8a3d12', .75), sat(fbm(p, 2.2) * .9 + .3)); o = F().add(m, c)
    bone = smin(capsule(p, (0, 0, .5), (0, 0, 1.25), .10, .085), np.minimum(sphere(p, (.09, .0, 1.33), .125), sphere(p, (-.09, .0, 1.33), .125)), .06); return o.add(bone, C('f6ead2', .5), .03)
def melon(p):
    x, y, z = xyz(p); q = p @ rotx(-.45); X, Y, Z = xyz(q); d = smax(length(q * v(1, 1, .92)) - 1.0, Y - .02, .05)
    r = np.sqrt(X * X + (Z * .92) ** 2); th = np.arctan2(Z, X)
    rind = cmix(C('2d6b2a', .55), C('9ccb63', .5), sstep(.1, .6, np.sin(th * 9 + 1.2 * noise(q, 3)) * .8 + .1)); flesh = cmix(C('ee3f4b', .7), C('f8e9d0', .5), sstep(.84, .90, r)); flesh = cmix(flesh, C('6cae4a', .5), sstep(.94, .97, r)); flesh = cmix(flesh, C('f9727a', .7), sat(fbm(p, 5) * .5))
    o = F().add(d, cmix(rind, flesh, sstep(-.06, -.03, Y)))
    rng = np.random.default_rng(2)
    for i in range(17):
        a = i * 2.4; R = .22 + .55 * np.sqrt((i + .5) / 17); s = ellipsoid(q, (R * np.cos(a), .02, R * np.sin(a) / .92), (.035, .025, .06), roty(-a + np.pi / 2)); o.add(s, C('241410', .8), .01, .012)
    return o
def wheel(p):
    x, y, z = xyz(p); d = cyl(p, (0, 0, 0), 1.0, .42, .12); d = d + .008 * noise(p, 6); a = np.arctan2(x, z); w = smax(np.abs(x) - z * .55, -.01 - z, .02); cutw = w
    o = F().add(d, cmix(C('c8321f', .7), C('e05a34', .6), sat(fbm(p, 3)))); inner = C('f9d25c', .45)
    o.cut(cutw, inner, .03)
    for c, r in [((.2, .08, .42), .1), ((-.25, -.12, .5), .12), ((.3, -.18, .6), .08), ((-.38, .14, .75), .09)]: o.cut(sphere(p, c, r), C('dba033', .3), .02)
    return o
def donut(p):
    x, y, z = xyz(p); d = torus(p * v(1, 1.12, 1), (0, 0, 0), .66, .36) ; o = F().add(d, cmix(C('d9964a', .4), C('eec07a', .35), sstep(.12, .0, np.abs(y + .02))))
    th = np.arctan2(z, x); lim = .03 + .06 * np.sin(th * 7) + .04 * np.sin(th * 12 + 1); ice = smax(torus(p * v(1, 1.12, 1), (0, .015, 0), .66, .385), -(y - lim), .06); o.add(ice, C('f47fb0', .85), .01, .01)
    rng = np.random.default_rng(4); col = ['ffe14d', '53c7f0', 'ffffff', '7be07b', 'ff5a4d']
    for i in range(46):
        a = rng.uniform(0, 6.28); r = .66 + rng.uniform(-.24, .24); h = np.sqrt(max(.385 ** 2 - (r - .66) ** 2, 0)) / 1.12 + .02; c = v(r * np.cos(a), h, r * np.sin(a)); b = rng.uniform(0, 6.28); e = v(np.cos(b), 0, np.sin(b)) * .05; o.add(capsule(p, tuple(c - e), tuple(c + e), .021), C(col[i % 5], .6), .0, .006)
    return o
def chicken(p):
    m = mirror(p); b = ellipsoid(p, (0, .02, .05), (.70, .56, .90)); b = smin(b, sphere(m, (.24, .22, .22), .42), .25)
    leg = capsule(m, (.52, .02, -.45), (.40, .20, -1.02), .30, .13); b = smin(b, leg, .12); wing = capsule(m, (.66, .08, .35), (.70, -.02, -.12), .15, .11); b = smin(b, wing, .06); b = b + .012 * noise(p, 8)
    c = cmix(C('d38a35', .9), C('8f4513', .85), sat(fbm(p, 2) * 1.0 + .3)); o = F().add(b, c)
    o.add(np.minimum(capsule(m, (.40, .20, -1.0), (.37, .25, -1.26), .065, .06), sphere(m, (.37, .26, -1.29), .1)), C('f6ead2', .4), .03)
    pl = cyl(p, (0, -.58, 0), 1.35, .05, .04); o.add(smin(pl, torus(p, (0, -.54, 0), 1.33, .06), .05), C('f5f1ea', .9), 0)
    rng = np.random.default_rng(3)
    for i in range(16): a = i / 16 * 6.283; o.add(ellipsoid(p, (1.03 * np.cos(a), -.46, 1.1 * np.sin(a)), (.20, .09, .14), roty(-a) @ rotz(.4 * (-1) ** i)), C('5d9e33' if i % 3 else '7fc04a', .4), .02)
    return o
def cake(p):
    x, y, z = xyz(p); th = np.arctan2(z, x); o = F()
    for i, (r, y0, h, c) in enumerate([(1.0, -.72, .30, 'fff2e6'), (.70, -.14, .28, 'ffd9e4'), (.42, .38, .24, 'fff2e6')]):
        o.add(cyl(p, (0, y0, 0), r, h, .06), C(c, .45), 0)
        R = np.sqrt(x * x + z * z); dr = y0 + h - .10 - .07 * np.sin(th * (9 - 2 * i) + i) - .05 * np.sin(th * (15 - 3 * i))
        o.add(smax(cyl(p, (0, y0 + .03, 0), r + .03, h, .07), dr - y, .05), C('f2679a' if i != 1 else 'ffffff', .8), .01, .01)
        n = [16, 12, 8][i]; a = np.round(th / (2 * np.pi / n)) * 2 * np.pi / n; q = p - np.stack([np.cos(a) * r, np.full_like(a, y0 - h + .05), np.sin(a) * r], -1).astype(np.float32); o.add(length(q) - .075, C('ffffff', .5), .02)
        n = [10, 8, 5][i]; a = np.round(th / (2 * np.pi / n)) * 2 * np.pi / n; rr = [.86, .57, .27][i]; q = p - np.stack([np.cos(a) * rr, np.full_like(a, y0 + h + .09), np.sin(a) * rr], -1).astype(np.float32); o.add(length(q) - .068, C('d3122f', .95), .01, .012)
    o.add(ellipsoid(p, (0, .82, 0), (.10, .16, .10)), C('b9753c', .4), 0); o.add(sphere(p, (0, 1.02, .02), .10), C('b9753c', .4), .03); o.add(ellipsoid(mirror(p), (.07, 1.11, .0), (.035, .04, .02)), C('b9753c', .4), .01); o.add(ellipsoid(p, (0, .80, .07), (.07, .12, .06)), C('fff2e6', .4), .01)
    o.add(sphere(mirror(p), (.045, 1.04, .10), .018), C('120a08', .95), 0, .006); return o
def mouse(p):
    m = mirror(p); FUR = 1.0
    b = ellipsoid(p, (0, .02, -.22), (.42, .42, .62)); hd = ellipsoid(p, (0, .07, .48), (.29, .27, .36)); b = smin(b, hd, .2); b = smin(b, capsule(p, (0, .02, .7), (0, -.02, .93), .16, .055), .15); b = smin(b, ellipsoid(m, (.27, -.2, -.42), (.17, .23, .3)), .12)
    x, y, z = xyz(p); c = cmix(C('8f8378', .9), C('efe6dc', .9), sstep(-.10, -.24, y + .1 * z)); c = cmix(c, C('8f8378', .35), sstep(.55, .8, z)); o = F().add(b, c)
    R = frame((.5, .1, .85), (.2, 1, 0)); e = (m - v(.25, .40, .36)) @ R; r = np.sqrt(e[..., 0] ** 2 + e[..., 1] ** 2); ear = np.sqrt(np.maximum(r - .21, 0) ** 2 + (e[..., 2] + .03 - .9 * r * r) ** 2) - .028; ec = cmix(C('8f8378', .12), C('eea7a0', .0), sstep(.21, .15, r) * sstep(-.02, .02, e[..., 2] + .05 - .9 * r * r)); o.add(ear, ec, .03)
    o.add(sphere(p, (0, -.01, .965), .045), C('e88b8b', 0.), .01, .01); o.add(sphere(m, (.17, .15, .665), .062), C('0a0708', 0.), .0, .01)
    for q in [((.17, -.33, .22), (.17, -.40, .36)), ((.27, -.38, -.35), (.27, -.40, -.12))]: o.add(capsule(m, *q, .05, .045), C('e9a79f', 0.), .03)
    pts = [(0, -.12, -.78), (.05, -.26, -1.05), (-.08, -.32, -1.35), (.02, -.30, -1.65), (.12, -.24, -1.92)]
    for i in range(4): o.add(capsule(p, pts[i], pts[i + 1], .05 - .009 * i, .041 - .009 * i), C('e0a097', 0.), .02)
    return o
def beetle(p):
    m = mirror(p); x, y, z = xyz(p); b = ellipsoid(p, (0, .02, -.15), (.52, .40, .72)); b = smax(b, -(y + .12), .08); seam = sstep(.03, .0, np.abs(x)) * sstep(.3, .15, z); b = b + .03 * seam + .01 * sstep(.6, 1, np.sin(x * 26)) * (z < .25)
    c = cmix(C('167a5a', 1.), C('2f56b0', 1.), sat(.5 + .8 * noise(p, 2.4))); c = cmix(c, C('07140f', .8), seam); o = F().add(b, c); o.add(smax(ellipsoid(p, (0, .0, .52), (.36, .27, .24)), -(y + .12), .05), C('0f4a3c', 1.), .02); o.add(ellipsoid(p, (0, -.03, .78), (.20, .16, .18)), C('10201c', .9), .02); o.add(sphere(m, (.13, .03, .88), .05), C('050505', 1.), 0, .01)
    for i, zz in enumerate([.38, .02, -.38]):
        k = (.62 + .1 * (i == 1), .02, zz + [.18, 0, -.18][i]); f = (.86 + .06 * (i == 1), -.38, zz + [.32, .02, -.34][i]); o.add(capsule(m, (.32, -.12, zz), k, .05, .04), C('0c1a16', .8), .01); o.add(capsule(m, k, f, .04, .022), C('0c1a16', .8), .01)
    o.add(capsule(m, (.08, .03, .92), (.26, .14, 1.16), .02, .016), C('0c1a16', .8), .01); return o
def rock(seed, sc):
    def f(p):
        q = p / v(*sc); d = (length(q) - 1.0) * min(sc)
        rng = np.random.default_rng(seed)
        for i in range(11):
            n = rng.normal(size=3); n[1] = abs(n[1]) * .7; n /= np.linalg.norm(n); d = smax(d, q @ n.astype(np.float32) * min(sc) - rng.uniform(.62, .84) * min(sc), .10)
        d = d - .05 * fbm(p, 2.4, seed) - .012 * noise(p, 13, seed); y = p[..., 1]
        c = cmix(C('8d867c', .15), C('b8ada0', .15), sat(fbm(p, 2.2, seed) * 1.2 + .4)); c = cmix(c, C('5c5a55', .15), sstep(.3, .6, fbm(p, 5, seed + 4))); c = cmix(c, C('6f8f3a', .05), sstep(.1, .45, y / sc[1] + .7 * fbm(p, 1.8, seed + 2) - .25)); return F().add(d, c)
    return f
def stump(p):
    x, y, z = xyz(p); th = np.arctan2(z, x); r = np.sqrt(x * x + z * z); y1 = sat((-y + .1) / .8)
    R = .72 + .30 * y1 ** 2 * (.75 + .55 * np.cos(th * 5 + .4)) + .03 * np.sin(th * 13 + 2 * np.sin(y * 4)) + .015 * np.sin(th * 29 + y * 3)
    d = smax((r - R) * .75, y - .55 - .03 * noise(p, 3), .06); d = np.maximum(d, -y - .9); bark = cmix(C('5b3f2b', .1), C('8a6646', .1), sat(.5 + .5 * np.sin(th * 13 + 2 * np.sin(y * 4)) + .3 * noise(p, 6))); bark = cmix(bark, C('6d9138', .05), sstep(.15, .5, fbm(p, 2.2, 5) + .25 * y1)); top = cmix(C('d9b27c', .2), C('b1824e', .2), sat(.5 + .5 * np.sin((r + .04 * noise(p, 3)) * 52))); return F().add(d, cmix(bark, top, sstep(.50, .54, y) * sstep(.70, .66, r)))
def trunk(p):
    x, y, z = xyz(p); d = None
    q = np.stack([x - .10 * np.sin(y * .9), y, z - .08 * np.sin(y * 1.2 + 1)], -1); th = np.arctan2(q[..., 2], q[..., 0]); r = np.sqrt(q[..., 0] ** 2 + q[..., 2] ** 2); base = sat((.9 - y) / 1.1)
    R = .30 - .045 * y + .28 * base ** 2 * (.8 + .5 * np.cos(th * 5)) + .016 * np.sin(th * 9 + 2 * np.sin(y * 3)); d = smax(smax((r - R) * .75, y - 3.6, .1), -y - .15, .02)
    for a, y0 in [(0.4, 1.9), (2.4, 2.2), (4.5, 1.7)]: d = smin(d, capsule(q, (0, y0, 0), (1.1 * np.cos(a), y0 + 1.1, 1.1 * np.sin(a)), .15, .08), .15)
    c = cmix(C('4f3726', .1), C('8b6a4b', .1), sat(.5 + .5 * np.sin(th * 9 + 2 * np.sin(y * 3)) + .35 * noise(p, 5))); return F().add(d, cmix(c, C('71923c', .05), sstep(.45, .8, fbm(p, 2.6, 2) + .35 * base) * .8))

B = 1.3
JOBS = {  # name: (fn, lo, hi, step, verts)
 'cheese': (cheese, (-.95, -.6, -.95), (.95, .6, 1.0), .035, 1700), 'strawberry': (strawberry, (-1, -1.15, -1), (1, 1.2, 1), .04, 1900), 'blueberry': (blueberry, (-1.1, -1, -1.1), (1.1, 1.1, 1.1), .05, 700),
 'sausage': (sausage, (-.6, -.45, -1.35), (.8, .45, 1.35), .04, 1000), 'drumstick': (drumstick, (-.8, -.75, -1.2), (.8, .8, 1.55), .04, 1300), 'melon': (melon, (-1.15,) * 3, (1.15,) * 3, .045, 3200),
 'wheel': (wheel, (-1.15, -.6, -1.15), (1.15, .6, 1.15), .04, 2200), 'donut': (donut, (-1.15, -.5, -1.15), (1.15, .55, 1.15), .03, 4200), 'chicken': (chicken, (-1.5, -.75, -1.5), (1.5, .8, 1.5), .045, 4200), 'cake': (cake, (-1.2, -1.1, -1.2), (1.2, 1.25, 1.2), .035, 7500),
 'mouse': (mouse, (-.7, -.55, -2.05), (.7, .75, 1.1), .036, 1250), 'beetle': (beetle, (-1.05, -.5, -1.0), (1.05, .55, 1.3), .035, 1900),
 'rock_a': (rock(1, (1.0, .72, .85)), (-B, -.9, -B), (B, 1.1, B), .05, 1800), 'rock_b': (rock(5, (.8, .9, 1.05)), (-B, -1.1, -B), (B, 1.2, B), .05, 1800), 'stump': (stump, (-1.35, -.95, -1.35), (1.35, .75, 1.35), .05, 2600), 'trunk': (trunk, (-1.5, -.2, -1.5), (1.5, 3.8, 1.5), .06, 2600), 'trunk_far': (trunk, (-1.5, -.2, -1.5), (1.5, 3.8, 1.5), .08, 700)}

def make(name):
    fn, a, b, h, n = JOBS[name]; f = lambda q: fn(q).d
    vs, fs = march(f, a, b, h); p, t = remesh(vs, fs, n); p = project(f, p, 5); nr = norm(grad(f, p, .004)); t = fix_winding(p, t, nr); c = fn(p).c
    ao = np.ones(len(p)); 
    for s, w in [(.05, .3), (.14, .3), (.3, .25)]: ao -= sat((s - f(p + nr * s)) / s) * w
    c = c.copy(); c[:, :3] *= (0.35 + 0.65 * sat(ao))[:, None] ** 1.0
    return name, p, nr.astype(np.float32), c.astype(np.float32), t[:, ::-1].astype(np.int32)

def foliage(seed, blobs, n, size):
    """Leaf clusters on soft blobs, with the blob's own normals so the crown lights like one fluffy volume."""
    rng = np.random.default_rng(seed); P = []; N = []; U = []; K = []; T = []
    for i in range(n):
        b = blobs[rng.choice(len(blobs), p=np.array([x[3] ** 2 for x in blobs]) / sum(x[3] ** 2 for x in blobs))]; d = rng.normal(size=3); d /= np.linalg.norm(d); d[1] = d[1] if d[1] > -.55 else -d[1]
        r = b[3] * rng.uniform(.80, 1.05); c = np.array(b[:3]) + d * r
        if any(np.linalg.norm(c - np.array(o[:3])) < o[3] * .72 for o in blobs): continue
        t = rng.normal(size=3); f = d + .55 * rng.normal(size=3); f /= np.linalg.norm(f); x = np.cross(f, t); x /= np.linalg.norm(x); y = np.cross(f, x); s = size * rng.uniform(.7, 1.25); k = len(P); nn = d * .8 + np.array([0, .45, 0]); nn /= np.linalg.norm(nn); sh = rng.uniform(0, 1); dep = sat(np.array([(r / b[3] - .8) / .25]))[0]; hy = c[1]
        for ux, uy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]: P.append(c + (x * ux + y * uy) * s); N.append(nn); U.append(((ux + 1) / 2, (uy + 1) / 2)); K.append((sh, dep, hy, 1))
        T += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    return np.array(P, np.float32), np.array(N, np.float32), np.array(U, np.float32), np.array(K, np.float32), np.array(T, np.int32)

def stick():
    """A six-sided trunk for trees too far away to have bark."""
    P = []; N = []; T = []
    for y, r in [(-.2, .34), (.9, .20), (3.2, .13)]:
        for i in range(6): a = i / 6 * 2 * np.pi; P.append((np.cos(a) * r, y, np.sin(a) * r)); N.append((np.cos(a), .1, np.sin(a)))
    for j in range(2):
        for i in range(6): a = j * 6 + i; b = j * 6 + (i + 1) % 6; T += [(a, b, b + 6), (a, b + 6, a + 6)]
    return np.array(P, np.float32), np.array(N, np.float32), None, np.array([(.075, .045, .025, 1)] * len(P), np.float32), np.array(T, np.int32)

if __name__ == '__main__':
    out = sys.argv[1]; only = sys.argv[2].split(',') if len(sys.argv) > 2 else list(JOBS)
    with Pool(4) as pool: R = pool.map(make, sorted(only, key=lambda k: -JOBS[k][4]), chunksize=1)
    with open(out, 'wb') as fh:
        L = [(n, p, nr, None, c, t) for n, p, nr, c, t in R]
        crown = [(0, 3.6, 0, 1.15), (.95, 3.1, .3, .85), (-.85, 3.2, -.35, .9), (.15, 3.0, -.95, .8), (-.2, 3.05, .95, .85), (.3, 4.4, .1, .75), (-.5, 4.1, .4, .7)]
        L.append(('crown',) + foliage(1, crown, 1700, .27)); L.append(('crown_far',) + foliage(7, crown, 620, .40)); bush = [(0, .45, 0, .62), (.55, .36, .15, .45), (-.5, .38, -.1, .48), (.1, .34, .5, .42), (-.1, .36, -.5, .42)]; L.append(('bush',) + foliage(2, bush, 400, .19))
        L.append(('crown_low',) + foliage(3, crown, 190, .74)); L.append(('bush_low',) + foliage(4, bush, 80, .36)); L.append(('trunk_low',) + stick())
        fh.write(struct.pack('<i', len(L)))
        for n, p, nr, uv, c, t in L:
            fh.write(n.encode().ljust(16, b'\0') + struct.pack('<iii', len(p), len(t), uv is not None)); fh.write(p.astype(np.float32).tobytes() + nr.tobytes() + c.tobytes() + (uv.tobytes() if uv is not None else b'') + t.tobytes())
    print('props', {n: len(p) for n, p, *_ in L})
