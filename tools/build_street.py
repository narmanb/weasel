"""Sculpts what fills the street: cars, bins, lamps, gnomes, rubble... and the people who live there.
UV = (tint mask, signed distance to window glass); UV2 = (signed distance to black trim, to the lamps). Those edges stay razor sharp at any size.
People: UV = (limb, which garment), so one shader can make a whole crowd run, wave and scream."""
import sys, struct, numpy as np
from multiprocessing import Pool
from sdf import *
from build_props import C, F, xyz, cyl, torus, noise, fbm, cmix
import build_city as bc

def rbox(p, c, h, r): return box(p, c, h, r)
def cylx(p, c, r, h, e=.05): q = p - v(*c); return cyl(q[..., [1, 0, 2]], (0, 0, 0), r, h, e)
def cylz(p, c, r, h, e=.05): q = p - v(*c); return cyl(q[..., [0, 2, 1]], (0, 0, 0), r, h, e)
PAINT = C('ffffff', .85); RUBBER = C('1b1a1c', .15); CHROME = C('c9ced2', .95); BLACK = C('17181b', .5)

# ------------------------------------------------------------------------------------------------ cars (front = +z, wheels on y=0)
def car(kind):
    L, WZ, WR = {'hatch': (3.35, 2.15, .70), 'pickup': (4.4, 2.75, .82), 'van': (4.3, 2.75, .78), 'bus': (8.6, 5.6, 1.0)}[kind]
    def shape(p):
        m = mirror(p); x, y, z = xyz(p); ax = xyz(m)[0]
        if kind == 'hatch':
            hood = 1.42 - .10 * sat((z - 1.0) / 2.2); b = rbox(p, (0, .98, 0), (1.62, .56, L), .42); q = p.copy(); t = sat((y - 1.4) / 1.4); q[..., 0] = x / (1 - .20 * t); q[..., 2] = (z + .55) / (1 - .24 * t); cab = rbox(q, (0, 1.95, 0), (1.50, .92, 2.05), .5) * .85; b = smin(b, cab, .28)
        elif kind == 'pickup':
            b = rbox(p, (0, 1.25, 0), (1.80, .62, L), .30); q = p.copy(); t = sat((y - 1.7) / 1.4); q[..., 0] = x / (1 - .14 * t); q[..., 2] = (z - .35) / (1 - .16 * t); b = smin(b, rbox(q, (0, 2.3, 0), (1.66, .95, 1.55), .42) * .88, .18); b = smax(b, -rbox(p, (0, 2.0, -2.75), (1.48, .95, 1.42), .12), .08)
        elif kind == 'van':
            q = p.copy(); t = sat((z - 2.0) / 2.3); q[..., 1] = y + t * sat((y - 1.6) / 1.2) * 1.0; q[..., 0] = x / (1 - .10 * sat((y - 1.6) / 2.)); b = rbox(q, (0, 2.15, 0), (1.85, 1.75, L), .42) * .85
        else:
            q = p.copy(); q[..., 0] = x / (1 - .04 * sat((y - 1.6) / 4.)); b = rbox(q, (0, 3.75, 0), (2.25, 3.25, L), .55)
        return m, b, ax
    def fn(p):
        m, b, ax = shape(p); x, y, z = xyz(p); az = np.abs(z)
        wz = np.where(z > 0, z - WZ, z + WZ + (0 if kind != 'bus' else -.4)); well = np.maximum(np.sqrt((y - WR) ** 2 + wz ** 2) - WR * 1.20, .62 * (1.5 if kind != 'bus' else 2.2) - ax)
        o = F(.03).add(b, PAINT); o.cut(well, None, .06)
        hw = {'hatch': 1.60, 'pickup': 1.78, 'van': 1.80, 'bus': 2.2}[kind]
        side = cylx(p * v(1, 1, 1) * 1.0, (0, 0, 0), 1, 1) * 0 + 9
        w = np.maximum(np.sqrt((y - WR) ** 2 + wz ** 2) - WR, np.abs(ax - hw + .28) - .26); w = smax(np.sqrt((y - WR) ** 2 + wz ** 2) - WR, np.abs(ax - hw + .28) - .26, .12); hub = cmix(RUBBER, CHROME, sstep(WR * .60, WR * .54, np.sqrt((y - WR) ** 2 + wz ** 2)))
        o.add(w, PAINT, 0, .01)
        fl = L - .02; bump = rbox(m, (0, .62 if kind != 'bus' else .85, fl), (hw - .18, .17, .18), .15); bump = np.minimum(bump, rbox(m, (0, .62 if kind != 'bus' else .85, -fl), (hw - .18, .17, .18), .15)); o.add(bump, PAINT, .02, .01)
        mz, my = {'hatch': (1.05, 1.62), 'pickup': (1.75, 1.95), 'van': (2.75, 2.1), 'bus': (8.2, 2.9)}[kind]; o.add(ellipsoid(m, (hw + .16, my, mz), (.22, .16, .12)), PAINT, .04, .01)
        if kind == 'hatch': [o.add(rbox(m, (1.60, 1.42, z0), (.06, .045, .16), .04), CHROME, .01, .01) for z0 in (-.05, -1.2)]
        return o
    def marks(p):
        m = mirror(p); x, y, z = xyz(p); ax = np.abs(x)
        if kind == 'hatch':
            slope = z - .22 * (2.3 - y); s = np.minimum(rbox(np.stack([x * 0, y, slope], -1), (0, 2.13, .22), (1, .36, .66), .14), rbox(np.stack([x * 0, y, z - .12 * (y - 2.3)], -1), (0, 2.13, -1.28), (1, .36, .60), .14)); s = np.maximum(s, 1.0 - ax); f = np.maximum(rbox(np.stack([x, y, z * 0], -1), (0, 2.13, 0), (1.12, .40, 1), .16), .75 - np.abs(z + .55)); g = np.minimum(s, f)
            l = np.minimum(sphere(m, (1.12, 1.18, 3.30), .32), ellipsoid(m, (1.32, 1.28, -3.30), (.26, .20, .3))); t = np.maximum(rbox(p, (0, 1.10, 3.35), (.62, .13, .3), .08), -9 - x)
        elif kind == 'pickup':
            s = np.maximum(np.minimum(rbox(np.stack([x * 0, y, z - .22 * (2.6 - y)], -1), (0, 2.58, .85), (1, .36, .58), .1), rbox(np.stack([x * 0, y, z], -1), (0, 2.58, -.52), (1, .36, .52), .1)), 1.05 - ax); f = np.maximum(rbox(np.stack([x, y, z * 0], -1), (0, 2.58, 0), (1.25, .38, 1), .12), .9 - np.abs(z - .35)); g = np.minimum(s, f)
            l = np.minimum(rbox(m, (1.36, 1.42, 4.35), (.26, .2, .3), .08), rbox(m, (1.60, 1.38, -4.35), (.14, .28, .3), .05)); t = rbox(p, (0, 1.40, 4.35), (.92, .22, .3), .06)
        elif kind == 'van':
            s = np.maximum(rbox(np.stack([x * 0, y, z - .45 * (2.6 - y)], -1), (0, 2.72, 2.15), (1, .44, .72), .12), 1.2 - ax); f = np.maximum(rbox(np.stack([x, y, z * 0], -1), (0, 2.62, 0), (1.42, .56, 1), .14), 2.7 - z); bk = np.maximum(np.minimum(rbox(np.stack([ax, y, z * 0], -1), (.72, 2.75, 0), (.55, .42, 1), .1), 9), z + 3.8); g = np.minimum(np.minimum(s, f), bk)
            l = np.minimum(rbox(m, (1.36, 1.28, 4.3), (.28, .22, .35), .1), rbox(m, (1.68, 1.55, -4.3), (.12, .45, .3), .05)); t = np.minimum(rbox(p, (0, 1.22, 4.3), (.85, .15, .35), .06), np.maximum(y - .92, 9 * 0 + .2 - ax))
        else:
            zz = np.where(z > 4.2, 9., z); r = (z + 7.9) % 2.05 - 1.02; s = lambda yc: np.maximum(np.maximum(rbox(np.stack([x * 0, y, r], -1), (0, yc, 0), (1, .62, .86), .14), 1.6 - ax), np.abs(z + .3) - 8.1); f = np.minimum(rbox(np.stack([x, y, z * 0], -1), (0, 5.55, 0), (1.85, .62, 1), .2), rbox(np.stack([x, y, z * 0], -1), (0, 2.75, 0), (1.85, .85, 1), .2)); f = np.maximum(f, 7.9 - np.abs(z)); g = np.minimum(np.minimum(s(2.85), s(5.55)), f)
            l = np.minimum(sphere(m, (1.65, 1.35, 8.6), .34), rbox(m, (1.9, 1.5, -8.6), (.16, .4, .3), .06)); t = np.maximum(np.abs(y - 4.25) - .17, np.abs(z) - 99)
        hw = {'hatch': 1.60, 'pickup': 1.78, 'van': 1.80, 'bus': 2.2}[kind]; by = .62 if kind != 'bus' else .85; t = np.minimum(t, np.maximum(np.abs(y - by) - .20, L - .13 - np.abs(z))); return np.stack([g, t, l], -1)
    return fn, marks, L
def carjob(k):
    fn, marks, L = car(k); W, H = (2.1, 3.1) if k == 'hatch' else ((2.25, 3.5) if k == 'pickup' else ((2.3, 4.3) if k == 'van' else (2.8, 7.2))); return fn, (-W, -.1, -L - .4), (W, H, L + .4), {'bus': .10}.get(k, .06), {'hatch': 5200, 'pickup': 5600, 'van': 5000, 'bus': 6500}[k], marks

# ------------------------------------------------------------------------------------------------ street furniture (y=0 is the ground)
def tintable(c, a=.5): return np.append(C(c)[:3], a).astype(np.float32)
def bin_(p):
    x, y, z = xyz(p); t = .82 + .10 * y; q = np.stack([x / t, y, z / t], -1); o = F().add(rbox(q, (0, .98, 0), (.52, .86, .56), .08) * .82, tintable('ffffff', .45)); o.cut(np.maximum(rbox(np.stack([np.abs(q[..., 0]), y, z], -1), (.26, 1.0, .60), (.10, .5, .06), .03), -9), None, .03)
    o.add(rbox(p @ rotx(-.08), (0, 1.95, -.12), (.62, .07, .70), .06), tintable('dddddd', .5), .02); o.add(cylx(p, (0, 1.90, -.72), .07, .42, .02), BLACK, .02); o.add(smax(np.sqrt((y - .26) ** 2 + (z + .52) ** 2) - .26, np.abs(np.abs(x) - .50) - .09, .04), RUBBER, .0, .01); return o
def hydrant(p):
    x, y, z = xyz(p); R = C('d8261c', .7); th = np.arctan2(z, x); o = F(.05).add(cyl(p, (0, .12, 0), .42, .12, .04), R); o.add(cyl(p, (0, .72, 0), .29 + .012 * np.cos(th * 8), .62, .03), R); o.add(cyl(p, (0, 1.22, 0), .37, .07, .03), R); o.add(ellipsoid(p, (0, 1.28, 0), (.30, .34, .30)), R); o.add(cyl(p, (0, 1.66, 0), .09, .09, .02), C('f3c23c', .7))
    for q, c in [(cylx(p, (0, .88, 0), .15, .50, .03), 'f3c23c'), (cylz(p, (0, .82, .24), .20, .26, .03), 'f3c23c')]: o.add(q, C(c, .7), .03, .01)
    return o
def mailbox(p):
    x, y, z = xyz(p); o = F().add(rbox(p, (0, .8, 0), (.09, .85, .09), .02), C('8a5f3c', .1)); q = np.stack([x, np.maximum(y - 1.75, 0) + np.minimum(y - 1.55, 0), z], -1); b = smax(length(np.stack([x, np.maximum(y - 1.82, 0), z * 0], -1)) - .34, np.maximum(np.abs(z) - .56, 1.50 - y), .05); o.add(b, tintable('ffffff', .7), .02); o.add(rbox(p, (.38, 1.95, .12), (.03, .22, .05), .02), C('e23b2e', .6), .0, .01); o.add(rbox(p, (.38, 2.13, .22), (.03, .08, .16), .02), C('e23b2e', .6), .0, .01); return o
def lamp(p):
    x, y, z = xyz(p); g = C('2f3a3a', .5); o = F(.08).add(cyl(p, (0, .35, 0), .26 - .10 * sat(y / .8), .38, .05), g); o.add(capsule(p, (0, .3, 0), (0, 7.4, 0), .13, .10), g); o.add(capsule(p, (0, 7.4, 0), (0, 8.3, .5), .10, .09), g); o.add(capsule(p, (0, 8.3, .5), (0, 8.45, 1.6), .09, .09), g); o.add(ellipsoid(p, (0, 8.42, 2.05), (.34, .18, .68)), g); o.add(ellipsoid(p, (0, 8.30, 2.10), (.26, .14, .52)), C('fff3cc', .9), .0, .02); return o
def gnome(p):
    x, y, z = xyz(p); m = mirror(p); r = np.sqrt(x * x + z * z); o = F(.03).add(ellipsoid(p, (0, .30, 0), (.27, .30, .25)), C('2f6fb5', .5)); o.add(ellipsoid(m, (.13, .06, .08), (.12, .08, .19)), C('4a2f20', .5)); o.add(torus(p, (0, .28, 0), .255, .03), C('2b1c12', .5), .01, .01); o.add(sphere(p, (0, .62, .02), .19), C('f2b48f', .4)); o.add(ellipsoid(p, (0, .47, .15), (.17, .23, .10)), C('fbfaf5', .3), .03); o.add(sphere(p, (0, .63, .22), .055), C('ee8f7a', .5), .01, .01); o.add(sphere(m, (.075, .70, .18), .024), C('0b0808', .9), 0, .008)
    h = capsule(p, (0, .76, -.01), (.03, 1.12, -.06), .20, .03); o.add(h, C('d92a22', .5), .02); o.add(capsule(m, (.24, .46, .02), (.20, .30, .18), .07, .06), C('2f6fb5', .5)); return o
def flamingo(p):
    k = C('f56a9c', .7); o = F(.06).add(ellipsoid(p, (0, .98, -.05), (.24, .23, .40), rotx(.25)), k); o.add(ellipsoid(p, (0, 1.05, -.40), (.12, .10, .24), rotx(-.4)), C('ffa6c4', .6)); pt = [(0, 1.05, .25), (0, 1.32, .44), (0, 1.60, .34), (0, 1.74, .42)]; [o.add(capsule(p, pt[i], pt[i + 1], .075, .07), k) for i in range(3)]; o.add(sphere(p, (0, 1.76, .45), .11), k); o.add(capsule(p, (0, 1.76, .54), (0, 1.64, .68), .055, .025), C('1a1618', .6), .02, .01); o.add(sphere(mirror(p), (.095, 1.80, .48), .022), C('0a0707', .9), 0, .006); [o.add(capsule(p, (s * .07, .85, -.02), (s * .07, 0, .02), .028), C('3b3b3d', .6), .01, .01) for s in (-1, 1)]; return o
def cone(p):
    x, y, z = xyz(p); r = np.sqrt(x * x + z * z); d = smax((r - (.36 - .27 * y / 1.15)) * .95, np.abs(y - .6) - .56, .04); c = cmix(C('ff5a14', .4), C('f8f6f0', .6), sstep(.13, .11, np.abs(y - .62))); o = F().add(d, c); return o.add(rbox(p, (0, .05, 0), (.46, .05, .46), .03), C('ff5a14', .4))
def bbq(p):
    x, y, z = xyz(p); o = F().add(smax(ellipsoid(p, (0, 1.25, 0), (.66, .55, .66)), 0 * y - 9, .02), C('b3211c', .85)); o.add(torus(p, (0, 1.25, 0), .66, .035), CHROME, .01, .01); o.add(capsule(p, (-.12, 1.86, 0), (.12, 1.86, 0), .05), C('8a5a34', .3), .03)
    for i in range(3): a = i * 2.094 + .5; o.add(capsule(p, (.36 * np.cos(a), .95, .36 * np.sin(a)), (.62 * np.cos(a), .05, .62 * np.sin(a)), .045), BLACK, .02, .01)
    return o
def ball(p):
    x, y, z = xyz(p); a = (np.arctan2(z, x) / (2 * np.pi) * 6) % 6; i = np.floor(a).astype(int); pal = np.stack([C(h, .85) for h in ('f2463a', 'fdfbf4', '2d86d6', 'fdfbf4', 'ffc52e', 'fdfbf4')]); c = pal[np.clip(i, 0, 5)]; c = cmix(c, C('fdfbf4', .85), sstep(.40, .42, np.abs(y - .45))); return F().add(sphere(p, (0, .45, 0), .45), c)
def pool(p):
    x, y, z = xyz(p); r = np.sqrt(x * x + z * z); th = np.arctan2(z, x); o = F().add(torus(p, (0, .28, 0), 2.0, .28), cmix(C('29a3dd', .8), C('fef6e8', .8), sstep(-.1, .1, np.sin(th * 7)))); o.add(torus(p, (0, .72, 0), 2.0, .25), cmix(C('fef6e8', .8), C('ff7a45', .8), sstep(-.1, .1, np.sin(th * 7))), .02, .01); o.add(cyl(p, (0, .32, 0), 1.95, .30 + .02 * noise(p, 5), .02), C('4fc4ea', 1.), 0, .01); return o
def tramp(p):
    x, y, z = xyz(p); r = np.sqrt(x * x + z * z); th = np.arctan2(z, x); o = F().add(cyl(p, (0, 1.10, 0), 1.8, .03, .02), C('1d2025', .3)); o.add(torus(p * v(1, 1.6, 1), (0, 1.15 * 1.6, 0), 1.95, .20) * .7, C('2f7fd0', .6), .01, .01)
    for i in range(4): a = i * np.pi / 2 + .4; c, s = np.cos(a), np.sin(a); o.add(capsule(p, (1.95 * c, 1.1, 1.95 * s), (1.95 * c - .5 * s, .06, 1.95 * s + .5 * c), .05), CHROME, .01, .01); o.add(capsule(p, (1.95 * c, 1.1, 1.95 * s), (1.95 * c + .5 * s, .06, 1.95 * s - .5 * c), .05), CHROME, .01, .01)
    return o
def rubble(seed, brick):
    def f(p):
        rng = np.random.default_rng(seed); d = rbox(p, (0, 0, 0), (.78, .50, .70), .06)
        for i in range(7): n = rng.normal(size=3); n /= np.linalg.norm(n); d = smax(d, p @ n.astype(np.float32) - rng.uniform(.52, .74), .03)
        d = d + .05 * fbm(p, 3, seed) + .015 * noise(p, 17, seed); x, y, z = xyz(p); o = F()
        if brick: r = np.floor((y + 3) * 5.5); u = (x + z * .7 + (r % 2) * .22) / .44; j = np.minimum(np.abs((u % 1) - .5) * -.44 + .22, .09 - np.abs(((y + 3) * 5.5) % 1 - .5) / 5.5); k = np.sin(np.floor(u) * 12.9 + r * 78.2) * .5 + .5; c = cmix(cmix(C('a8452c', .1), C('cf6a48', .1), k), C('cbc0ae', .05), sstep(.022, .008, j)); d = d + .02 * sstep(.03, .0, j)
        else: c = cmix(C('b9b2a5', .1), C('8d877d', .1), sat(fbm(p, 4, seed) + .5)); c = cmix(c, C('d9d2c4', .1), sstep(.35, .5, noise(p, 11, seed)))
        o.add(d, c)
        if not brick: [o.add(capsule(p, (a, b, .3), (a * 1.2, b + .2, 1.05), .035), C('8a4a2c', .3), 0, .01) for a, b in [(-.35, .1), (.05, .15), (.4, -.02)]]
        return o
    return f
def shoe(p): o = F().add(smin(ellipsoid(p, (0, .15, .12), (.17, .15, .34)), capsule(p, (0, .18, -.10), (0, .32, -.12), .15, .14), .08), tintable('ffffff', .5)); o.add(rbox(p, (0, .03, .08), (.16, .04, .36), .04), C('f7f4ea', .3), .01, .01); o.cut(sphere(p, (0, .44, -.12), .11), C('2a1c18', .1), .02); return o
def cap(p): x, y, z = xyz(p); o = F().add(smax(ellipsoid(p, (0, .0, 0), (.50, .42, .52)), -y, .02), tintable('ffffff', .2)); o.add(smax(ellipsoid(p, (0, .03, .52), (.36, .05, .36)), -y - .05, .01), tintable('ffffff', .2), .02); o.add(sphere(p, (0, .42, 0), .05), tintable('ffffff', .2), .01); return o

# ------------------------------------------------------------------------------------------------ people: limb by limb
SKIN, SHIRT, LEGS, HAIR, SHOE, FIXED = 3, 1, 2, 4, 5, 0
def person(who):
    """list of (limb, sdf, garment or colour, bounds, verts). limbs: 0 trunk 1 head 2/3 arms 4/5 legs 6 mouth 7 eyes"""
    P = []; add = lambda limb, f, g, lo, hi, n, h=.045: P.append((limb, f, g, lo, hi, n, h)); W = C('ffffff', .35)
    belly = {'dad': .20, 'mum': 0, 'gran': .10, 'suit': .06}[who]
    def trunk(p):
        d = smin(ellipsoid(p, (0, 1.42, .02 + belly * .3), (.42 + belly * .5, .40, .32 + belly)), ellipsoid(p, (0, 1.92, 0), (.47, .36, .29)), .22); d = smin(d, capsule(p, (0, 2.1, 0), (0, 2.35, .02), .14), .08); return d
    x_ = lambda p: xyz(p)
    def tg(p):
        x, y, z = xyz(p); r = np.full(x.shape, SHIRT, np.float32); r[y > 2.24] = SKIN
        if who in ('dad', 'suit'): r[y < 1.32] = LEGS
        return r
    add(0, trunk, tg, (-.9, .85, -.7), (.9, 2.5, .85), 420)
    if who in ('mum', 'gran'):
        ln = {'mum': .72, 'gran': .52}[who]
        def skirt(p): x, y, z = xyz(p); r = np.sqrt(x * x + (z * 1.12) ** 2); th = np.arctan2(z, x); R = .36 + .36 * sat((1.55 - y) / (1.55 - ln)) + .03 * np.sin(th * 8) * sat((1.4 - y)); return np.maximum(np.maximum(np.abs(r - R + .03) - .035, r - R) * .8, np.maximum(y - 1.55, ln - y))
        add(0, skirt, SHIRT if who == 'mum' else LEGS, (-.9, .4, -.9), (.9, 1.65, .9), 420, .04)
    if who == 'suit': add(0, lambda p: np.minimum(ellipsoid(p, (0, 1.88, .30), (.075, .32, .04), rotx(-.12)), sphere(p, (0, 2.20, .24), .07)), C('d6322a', .5), (-.2, 1.4, .1), (.2, 2.4, .5), 60, .03)
    # head
    add(1, lambda p: smin(ellipsoid(p, (0, 2.78, .02), (.45, .48, .43)), smin(sphere(mirror(p), (.44, 2.74, 0), .10), ellipsoid(p, (0, 2.72, .46), (.075, .09, .12)), .03), .05), SKIN, (-.7, 2.1, -.6), (.7, 3.4, .75), 420)
    def hair(p):
        x, y, z = xyz(p); cap_ = ellipsoid(p, (0, 2.86, -.03), (.50, .50, .49)); m = mirror(p)
        if who == 'dad': d = smax(cap_, .55 * z - (y - 2.92), .05) + .015 * noise(p, 13)
        elif who == 'mum': d = smin(smax(ellipsoid(p, (0, 2.84, -.05), (.54, .54, .52)), .75 * z - (y - 2.80), .06), capsule(p, (0, 3.02, -.50), (0, 2.35, -.72), .20, .08), .10) + .015 * np.sin(x * 30)
        elif who == 'gran': d = smin(smax(cap_, .7 * z - (y - 2.88), .05), sphere(p, (0, 3.38, -.12), .23), .06) + .018 * noise(p, 15)
        else: d = smax(smax(cap_, y - 2.92, .04), z - .06, .04)
        return d
    add(1, hair, HAIR, (-.75, 1.9, -1.05), (.75, 3.7, .65), 420)
    if who == 'dad': add(1, lambda p: ellipsoid(mirror(p), (.10, 2.60, .44), (.13, .055, .07), rotz(-.3)), HAIR, (-.3, 2.4, .3), (.3, 2.75, .6), 80, .025)
    if who == 'gran': add(1, lambda p: np.minimum(torus((mirror(p) - v(.17, 2.84, .47))[..., [0, 2, 1]], (0, 0, 0), .135, .022), capsule(p, (-.04, 2.84, .49), (.04, 2.84, .49), .02)), C('5b3a8c', .8), (-.4, 2.6, .3), (.4, 3.05, .6), 160, .018)
    add(7, lambda p: ellipsoid(mirror(p), (.17, 2.86, .385), (.115, .135, .07)), 'eye', (-.4, 2.65, .25), (.4, 3.05, .55), 180, .022)
    add(6, lambda p: ellipsoid(p, (0, 2.54, .385), (.17, .16, .07)), C('5a1218', .6), (-.3, 2.3, .25), (.3, 2.8, .55), 90, .025)
    for s, li, lj in [(1, 2, 4), (-1, 3, 5)]:
        ag = (lambda p, s=s: np.where(xyz(p)[1] < (1.48 if who != 'mum' else 1.86), SKIN, SHIRT).astype(np.float32))
        add(li, lambda p, s=s: smin(capsule(p, (s * .46, 2.08, 0), (s * .60, 1.30, .04), .135, .10), ellipsoid(p, (s * .615, 1.14, .06), (.10, .15, .12)), .05), ag, (min(s * .2, s * .85), .9, -.3), (max(s * .2, s * .85), 2.35, .35), 170)
        lg = (lambda p: np.where(xyz(p)[1] < .30, SHOE, LEGS if who in ('dad', 'suit') else SKIN).astype(np.float32))
        add(lj, lambda p, s=s: smin(capsule(p, (s * .21, 1.28, 0), (s * .22, .24, 0), .20 if who in ('dad', 'suit') else .14, .13 if who in ('dad', 'suit') else .10), smax(ellipsoid(p, (s * .23, .10, .13), (.17, .16, .33)), -p[..., 1], .03), .05), lg, (min(-s * .02, s * .5), -.05, -.4), (max(-s * .02, s * .5), 1.55, .6), 190)
    return P
def make_person(who):
    V, N, K, U, T = [], [], [], [], []; n0 = 0
    for limb, f, g, lo, hi, n, h in person(who):
        vs, fs = march(f, lo, hi, h); p, t = remesh(vs, fs, n); p = project(f, p, 4); nr = norm(grad(f, p, .004)); t = fix_winding(p, t, nr); c = np.tile(C('ffffff', .3), (len(p), 1)); r = np.zeros(len(p), np.float32)
        if isinstance(g, str): d = length((mirror(p) - v(.155, 2.85, .45))[..., :2]); c = cmix(C('fffdf8', .9), C('0c0a0c', .95), sstep(.066, .046, d)); r[:] = 0
        elif callable(g): r = g(p)
        elif isinstance(g, np.ndarray): c = np.tile(g, (len(p), 1))
        else: r[:] = g
        ao = np.clip(.72 + .28 * nr[:, 1] + .12, .55, 1.) if limb in (0, 4, 5) else np.clip(.85 + .15 * nr[:, 1], .7, 1.); c = c.copy(); c[:, :3] *= ao[:, None]
        V.append(p); N.append(nr); K.append(c); U.append(np.stack([np.full(len(p), limb, np.float32), r], -1)); T.append(t + n0); n0 += len(p)
    return np.concatenate(V), np.concatenate(N), np.concatenate(K), np.concatenate(U), np.concatenate(T)

# ------------------------------------------------------------------------------------------------ joinery, from the same kit as the houses
def kit(name):
    M = bc.Mat; b = bc.Building(name, 1., 9.); wd = M('ffffff', bc.PLANK, 'wood', scale=.5); wh = M('ffffff', bc.SMOOTH, 'wood'); X, Y, Z = bc.X, bc.Y, bc.Z
    if name == 'picket':
        for i in range(6): x = -2 + i * .667 + .13; b.box((x, .12, -.05), (x + .40, 1.70, .05), wh); b.quad(np.array([x, 1.70, .05]), X * .40, Y * .26, wh, taper=(0, 1, .5, .5)); b.quad(np.array([x + .40, 1.70, -.05]), -X * .40, Y * .26, wh, taper=(0, 1, .5, .5))
        [b.box((-2, y, -.14), (2, y + .16, -.05), wh) for y in (.45, 1.25)]
    elif name == 'boards':
        for i in range(8): x = -2 + i * .5; b.box((x + .02, .06, -.05 + .05 * (i % 2)), (x + .48, 3.1 + .06 * ((i * 7) % 3), .02 + .05 * (i % 2)), wd)
        b.box((-2.1, 0, -.18), (-1.86, 3.4, .02), wd); [b.box((-2, y, -.16), (2, y + .2, -.05), wd) for y in (.6, 2.3)]
    elif name == 'shed':
        r = M('55606a', bc.SHINGLE, 'wood', scale=.6)
        b.box((-2.2, 0, -1.7), (2.2, 3.1, 1.7), wd); b.box((-.9, .05, 1.7), (.9, 2.8, 1.78), M('dddddd', bc.PLANK, 'wood', scale=.5)); b.box((.55, 1.3, 1.78), (.7, 1.6, 1.86), bc.DARK)
        for s in (1, -1): b.slab(np.array([-2.5, 2.92, 2.02 * s]), X * 5, np.array([0, 1.25, -2.02 * s]), np.array([0, .14, .08 * s]), wh, top=r, bottom=wd); b.quad(np.array([s * 2.2, 3.1, s * 1.7]), -Z * s * 3.4, Y * 1.0, wd, taper=(0, 1, .5, .5))
        b.quad(np.array([2.24, 1.4, .6]), -Z * 1.2, Y * 1.0, bc.GLS)
    elif name == 'bench': [b.box((-1.6, .78, z), (1.6, .90, z + .22), wd) for z in (-.35, -.08, .19)]; [b.box((-1.6, y, -.52), (1.6, y + .24, -.42), wd) for y in (1.1, 1.45)]; [b.box((x, 0, -.5), (x + .14, .78, .4), bc.DARK) for x in (-1.4, 1.26)]; [b.box((x, .78, -.6), (x + .14, 1.72, -.5), bc.DARK) for x in (-1.4, 1.26)]
    elif name == 'sign':
        b.box((-.07, 0, -.07), (.07, 4.2, .07), bc.STEEL); r, w = M('d8261c', bc.SMOOTH, 'concrete'), M('ffffff', bc.SMOOTH, 'concrete')
        for k, (R, m, z) in enumerate([(.78, w, .09), (.70, r, .11)]):
            pt = [np.array([R * np.cos(a), 3.6 + R * np.sin(a), z]) for a in np.arange(8) * np.pi / 4 + np.pi / 8]; c = np.array([0, 3.6, z])
            for i in range(8): p, q = pt[i], pt[(i + 1) % 8]; mid = (p + q) / 2; b.quad(q, p - q, (c - mid) , m, taper=(0, 1, .5, .5)) if False else b.quad(p, q - p, c - mid, m, taper=(0, 1, .499, .501))
            if k == 0: [b.quad(pt[(i + 1) % 8] - Z * .02, pt[i] - pt[(i + 1) % 8], c - (pt[i] + pt[(i + 1) % 8]) / 2, bc.STEEL, taper=(0, 1, .499, .501)) for i in range(8)]
        b.box((-.42, 3.53, .11), (.42, 3.67, .13), w)
    elif name == 'shelter':
        g = M('8fb5c4', bc.SMOOTH, 'plaster', True); [b.box((x, 0, z), (x + .14, 4.2, z + .14), bc.DARK) for x in (-3, 2.86) for z in (-1, .8)]; b.box((-3.2, 4.2, -1.2), (3.2, 4.42, 1.4), M('c8402f', bc.SMOOTH, 'concrete')); b.box((-2.86, .5, -.96), (2.86, 3.9, -.9), g); b.box((-2, .8, -.7), (2, .95, 0), wd)
    b.solids = b.solids or [(np.zeros(3), np.eye(3) * .1)]; return b
KITS = ['picket', 'boards', 'shed', 'bench', 'sign', 'shelter']
J = {'bin': (bin_, (-.85, -.1, -1.0), (.85, 2.3, .95), .05, 900, None), 'hydrant': (hydrant, (-.6, -.05, -.6), (.6, 1.85, .6), .04, 900, None), 'mailbox': (mailbox, (-.5, -.1, -.7), (.55, 2.3, .7), .04, 700, None), 'lamp': (lamp, (-.5, -.1, -.5), (.5, 8.8, 2.9), .07, 900, None),
     'gnome': (gnome, (-.4, -.05, -.4), (.4, 1.25, .45), .028, 900, None), 'flamingo': (flamingo, (-.35, -.05, -.75), (.35, 1.95, .8), .03, 900, None), 'cone': (cone, (-.55, -.05, -.55), (.55, 1.25, .55), .04, 700, None), 'bbq': (bbq, (-.85, -.05, -.85), (.85, 2.0, .85), .04, 900, None), 'ball': (ball, (-.55, -.1, -.55), (.55, 1.0, .55), .035, 900, None),
     'pool': (pool, (-2.4, -.1, -2.4), (2.4, 1.1, 2.4), .08, 1800, None), 'tramp': (tramp, (-2.6, -.1, -2.6), (2.6, 1.45, 2.6), .07, 1500, None), 'rubble_a': (rubble(3, False), (-1, -.75, -1), (1, .8, 1.2), .05, 700, None), 'rubble_b': (rubble(8, True), (-1, -.75, -1), (1, .75, 1), .05, 900, None), 'shoe': (shoe, (-.3, -.05, -.4), (.3, .55, .55), .03, 350, None), 'cap': (cap, (-.65, -.1, -.65), (.65, .6, 1.0), .035, 450, None),
     **{k: carjob(k) for k in ('hatch', 'pickup', 'van', 'bus')}}
for k_ in ('hatch', 'pickup', 'van', 'bus'): q_ = J[k_]; J[k_ + '_far'] = (*q_[:4], {'bus': 1500}.get(k_, 1100), q_[5])
def make(name):
    if name in ('dad', 'mum', 'gran', 'suit'): p, nr, c, uv, t = make_person(name); uv2 = np.zeros_like(uv); return name, p, nr, c, uv, uv2, t[:, ::-1]
    fn, a, b, h, n, marks = J[name]; f = lambda q: fn(q).d
    vs, fs = march(f, a, b, h); p, t = remesh(vs, fs, n); p = project(f, p, 5); nr = norm(grad(f, p, .004)); t = fix_winding(p, t, nr); c = fn(p).c.copy(); tint = np.ones(len(p), np.float32) if marks else (c[:, :3].min(1) > .70).astype(np.float32) if name in ('bin', 'mailbox', 'shoe', 'cap') else np.zeros(len(p), np.float32)
    ao = np.ones(len(p)); k = 1. if name in ('gnome', 'flamingo', 'cone', 'shoe', 'cap', 'ball') else 3.
    for s, w in [(.05 * k, .3), (.14 * k, .3), (.3 * k, .25)]: ao -= sat((s - f(p + nr * s)) / s) * w
    c[:, :3] *= (.35 + .65 * sat(ao))[:, None]; mk = marks(p) if marks else np.full((len(p), 3), 9., np.float32); return name, p, nr, c, np.stack([tint, mk[:, 0]], -1), mk[:, 1:], t[:, ::-1]
if __name__ == '__main__':
    names = ['bus', 'bus_far', 'dad', 'mum', 'gran', 'suit'] + [k for k in J if k not in ('bus', 'bus_far')]
    if len(sys.argv) > 2: names = sys.argv[2].split(',')
    with Pool(4) as pool_: R = pool_.map(make, names, chunksize=1)
    f4 = lambda a: np.asarray(a, np.float32).tobytes()
    with open(sys.argv[1], 'wb') as fh:
        fh.write(struct.pack('<i', len(R)))
        for n, p, nr, c, uv, uv2, t in R: fh.write(n.encode().ljust(16, b'\0') + struct.pack('<ii', len(p), len(t)) + f4(p) + f4(nr) + f4(c) + f4(uv) + f4(uv2) + np.asarray(t, np.int32).tobytes())
    if len(sys.argv) <= 2: open(sys.argv[1].replace('street', 'kit'), 'wb').write(struct.pack('<i', len(KITS)) + b''.join(kit(k).finish() for k in KITS))
    print('street', {r[0]: len(r[1]) for r in R})
