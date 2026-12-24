"""Builds the edible architecture: houses with rooms and furniture inside, a corner shop, an office tower.
Every solid lump is also poured into a coarse grid, which is what the weasel actually eats."""
import sys, struct, numpy as np
from multiprocessing import Pool
PLASTER, BRICK, SIDING, SHINGLE, PLANK, CONCRETE, TILE, PAPER, SMOOTH, ASPHALT = range(10)
SCALE = [6, 3.0, 4.0, 4.6, 4.0, 7, 3.2, 4.4, 5, 10]
CUT = {'brick': 0, 'concrete': 1, 'wood': 2, 'plaster': 3}; GLASS = 8; THIN = 16
def C(h):
    c = np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
X, Y, Z = np.eye(3)
class Mat:
    def __init__(s, col, layer, cut='plaster', glass=False, scale=1.0, thin=False): s.c = C(col) if isinstance(col, str) else np.asarray(col, float); s.l = layer; s.k = CUT[cut] + (GLASS if glass else 0) + (THIN if thin or glass else 0); s.s = SCALE[layer] * scale
WHITE = Mat('f4efe4', SMOOTH, 'wood'); GLS = Mat('5d7f93', SMOOTH, 'plaster', True); DARK = Mat('3a3632', SMOOTH, 'wood'); STEEL = Mat('9aa0a4', SMOOTH, 'concrete')
class Building:
    def __init__(s, name, cell, sub): s.name = name; s.cell = cell; s.sub = sub; s.P, s.N, s.T, s.K, s.U, s.M, s.I = [], [], [], [], [], [], []; s.n = 0; s.solids = []; s.walls = []; s.spots = []; s.inner = []
    def quad(s, p, u, v, m, a=(0, 0), taper=None):
        """grid of quads spanning vectors u, v from corner p, facing u x v. taper=(l0,r0,l1,r1): the edges' u-fractions at bottom and top"""
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        if lu < 1e-4 or lv < 1e-4: return
        nu, nv = max(1, round(lu / s.sub)), max(1, round(lv / s.sub)); f, g = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
        if taper: l0, r0, l1, r1 = taper; L = l0 + (l1 - l0) * g; R = r0 + (r1 - r0) * g; f = L + (R - L) * f
        P = p + f[..., None] * u + g[..., None] * v; n = np.cross(u, v); n = n / np.linalg.norm(n); t = u / lu; w = np.sign(np.dot(np.cross(n, t), v)) or 1.
        c = (nu + 1) * (nv + 1); s.P.append(P.reshape(-1, 3)); s.N.append(np.tile(n, (c, 1))); s.T.append(np.tile([*t, w], (c, 1))); s.K.append(np.tile(m.c, (c, 1))); s.M.append(np.tile([m.l, m.k], (c, 1)))
        s.U.append(np.stack([(f * lu + a[0]) / m.s, -(g * lv + a[1]) / m.s], -1).reshape(-1, 2))
        i = (np.arange(nv)[:, None] * (nu + 1) + np.arange(nu)[None]).ravel() + s.n; q = nu + 1
        s.I.append(np.concatenate([np.stack([i, i + 1, i + q + 1], -1), np.stack([i, i + q + 1, i + q], -1)])); s.n += c
    def solid(s, p, u, v, w): s.solids.append((np.array(p, float), np.array([u, v, w], float)))
    def slab(s, p, u, v, w, m, top=None, bottom=None, skip='', solid=True):
        """parallelepiped; w is its thickness. m may differ on the +w (top) and -w (bottom) faces"""
        p, u, v, w = [np.asarray(q, float) for q in (p, u, v, w)]
        if np.dot(np.cross(u, v), w) < 0: p = p + u; u = -u
        if '+w' not in skip: s.quad(p + w, u, v, top or m, (p @ u / np.linalg.norm(u), p @ v / np.linalg.norm(v)))
        if '-w' not in skip: s.quad(p + v, u, -v, bottom or m, (p @ u / np.linalg.norm(u), 0))
        if '+u' not in skip: s.quad(p + u, v, w, m)
        if '-u' not in skip: s.quad(p + v, -v, w, m)
        if '+v' not in skip: s.quad(p + v + u, -u, w, m)
        if '-v' not in skip: s.quad(p, u, w, m)
        if solid: s.solid(p, u, v, w)
    def box(s, lo, hi, m, top=None, bottom=None, solid=True):
        lo, hi = np.array(lo, float), np.array(hi, float); d = hi - lo; e = min(.09, d.min() * .3)
        """upright box with its top edges softened, so light catches them"""
        for q, u, v in [((lo[0], lo[1], hi[2]), X * d[0], Y * d[1]), ((hi[0], lo[1], lo[2]), -X * d[0], Y * d[1]), ((hi[0], lo[1], hi[2]), -Z * d[2], Y * d[1]), ((lo[0], lo[1], lo[2]), Z * d[2], Y * d[1])]:
            L = np.linalg.norm(u); q = np.array(q, float); n = np.cross(u, v); n /= np.linalg.norm(n); s.quad(q, u, v - Y * e, m, (q @ np.abs(u) / L, lo[1]))
            s.quad(q + v - Y * e, u, Y * e - n * e, m, taper=(0, 1, e / L, 1 - e / L))
        t = top or m; s.quad(np.array([lo[0] + e, hi[1], hi[2] - e]), X * (d[0] - 2 * e), -Z * (d[2] - 2 * e), t, (lo[0], lo[2]))
        if lo[1] > .02: s.quad(np.array([lo[0], lo[1], lo[2]]), X * d[0], Z * d[2], bottom or m, (lo[0], lo[2]))
        if solid: s.solid(lo, X * d[0], Y * d[1], Z * d[2])
    def wall(s, a, b, y0, y1, out, inn, t=.4, holes=(), ends=True, track=False):
        """upright wall from a to b (x,z), outside on the left-hand side looking from a to b. holes = (u0,u1,v0,v1)"""
        a, b = np.array([a[0], 0, a[1]], float), np.array([b[0], 0, b[1]], float); L = np.linalg.norm(b - a); u = (b - a) / L; n = np.cross(u, Y); o = a + Y * y0; H = y1 - y0
        us = sorted({0, L, *[q for h in holes for q in h[:2]]}); vs = sorted({0, H, *[q for h in holes for q in h[2:]]})
        ab = (o @ np.abs(u), y0)
        for i in range(len(us) - 1):
            for j in range(len(vs) - 1):
                u0, u1, v0, v1 = us[i], us[i + 1], vs[j], vs[j + 1]
                if any(h[0] <= u0 + 1e-6 and h[1] >= u1 - 1e-6 and h[2] <= v0 + 1e-6 and h[3] >= v1 - 1e-6 for h in holes): continue
                p = o + u * u0 + Y * v0; s.quad(p, u * (u1 - u0), Y * (v1 - v0), out, (ab[0] + u0, ab[1] + v0)); q = o + u * u1 + Y * v0 - n * t; s.quad(q, -u * (u1 - u0), Y * (v1 - v0), inn, (-u1, v0)); s.solid(p - n * t, u * (u1 - u0), Y * (v1 - v0), n * t)
        for h in holes:
            p = o + u * h[0] + Y * h[2]; w, k = u * (h[1] - h[0]), Y * (h[3] - h[2])
            s.quad(p - n * t, n * t, k, WHITE); s.quad(p + w, -n * t, k, WHITE); s.quad(p + k + 0 * w, w, -n * t, WHITE); s.quad(p - n * t, w, n * t, WHITE)
        if ends: s.quad(o - n * t, n * t, Y * H, out); s.quad(o + u * L, -n * t, Y * H, out)
        s.quad(o + Y * H, u * L, -n * t, out)
        if track:       # what stops a weasel who is still too small to eat it: the parts at ground level
            cur = 0.
            for h in sorted([h for h in holes if h[2] < .3]) + [(L, L, 0, 0)]:
                if h[0] - cur > .05: p, q = a + u * cur - n * t / 2, a + u * h[0] - n * t / 2; s.walls.append((p[0], p[2], q[0], q[2], t / 2))
                cur = h[1]
    def window(s, p, u, n, w, h, frame=WHITE, bars=(1, 1), shutters=None, sill=True, t=.4, curtain='e9d9c0'):
        """p = lower left corner on the outer face, u along the wall, n outwards"""
        p, u, n = [np.asarray(q, float) for q in (p, u, n)]; f = .13; back = p - n * .16
        s.quad(back, u * w, Y * h, GLS); s.quad(back - n * .02 + u * w, -u * w, Y * h, GLS)
        cm = Mat(curtain, PAPER, 'plaster', thin=True); k = back - n * .10
        for a, b in [(0, .30), (.70, 1)]: s.quad(k + u * w * a, u * w * (b - a), Y * h, cm); s.quad(k + u * w * b, -u * w * (b - a), Y * h, cm)
        fr = lambda q, du, dv: s.slab(q - n * .20, u * du, Y * dv, n * .30, frame, skip='-w', solid=False)
        fr(p, w, f); fr(p + Y * (h - f), w, f); fr(p, f, h); fr(p + u * (w - f), f, h)
        for i in range(bars[0]): fr(p + u * (w * (i + 1) / (bars[0] + 1) - f * .35), f * .7, h)
        for i in range(bars[1]): fr(p + Y * (h * (i + 1) / (bars[1] + 1) - f * .35), w, f * .7)
        if sill: s.slab(p - u * .15 - Y * .16, u * (w + .3), Y * .16, n * .26, frame, solid=False); s.slab(p - u * .1 + Y * h, u * (w + .2), Y * .2, n * .14, frame, solid=False)
        if shutters:
            for a in (-.78, w + .10): s.slab(p + u * a, u * .68, Y * h, n * .09, shutters, solid=False); [s.slab(p + u * (a + .1) + Y * q, u * .48, Y * (h * .5 - .32), n * .13, shutters, solid=False) for q in (.2, h * .5 + .1)]
    def gable(s, a, b, y0, rise, out, inn, t=.4):
        """triangular end wall between a and b"""
        a, b = np.array([a[0], y0, a[1]], float), np.array([b[0], y0, b[1]], float); L = np.linalg.norm(b - a); u = (b - a) / L; n = np.cross(u, Y); k = max(3, round(rise / s.sub))
        for i in range(k):
            f0, f1 = i / k * .5, (i + 1) / k * .5; p = a + Y * rise * i / k; v = Y * rise / k; uu = u * L
            s.quad(p, uu, v, out, (a @ np.abs(u), p[1]), (f0, 1 - f0, f1, 1 - f1)); s.quad(p - n * t + uu, -uu, v, inn, taper=(f0, 1 - f0, f1, 1 - f1)); s.solid(p - n * t + uu * f1, uu * (1 - 2 * f1) if f1 < .5 else uu * .05, v, n * t)
    def finish(s):
        P, N, T, K, U, M, I = [np.concatenate(q) for q in (s.P, s.N, s.T, s.K, s.U, s.M, s.I)]
        r = s.cell / 5; lo = P.min(0) - r; lo[1] = 0; dims = np.ceil((P.max(0) - lo + r) / s.cell).astype(int); hi = lo + dims * s.cell; lo[[0, 2]] -= 0
        n = dims * 5; vox = np.zeros(n, bool); ax = [lo[i] + (np.arange(n[i]) + .5) * r for i in range(3)]
        for p, m in s.solids:
            c = np.array([p + a * m[0] + b * m[1] + g * m[2] for a in (0, 1) for b in (0, 1) for g in (0, 1)]); i0 = np.clip(((c.min(0) - lo) / r).astype(int) - 1, 0, n - 1); i1 = np.clip(((c.max(0) - lo) / r).astype(int) + 2, 1, n)
            G = np.stack(np.meshgrid(*[ax[i][i0[i]:i1[i]] for i in range(3)], indexing='ij'), -1); ln = np.linalg.norm(m, axis=1); q = (G - p) @ np.linalg.inv(m); pad = .5 * r / ln
            vox[i0[0]:i1[0], i0[1]:i1[1], i0[2]:i1[2]] |= ((q > -pad) & (q < 1 + pad)).all(-1)
        true = sum(abs(np.linalg.det(m)) for _, m in s.solids); k = true / max(vox.sum() * r ** 3, 1e-6)
        mass = vox.reshape(dims[0], 5, dims[1], 5, dims[2], 5).sum((1, 3, 5)) * r ** 3 * k
        # soft shade: how boxed-in is each spot?
        rng = np.random.default_rng(1); D = rng.normal(size=(40, 3)); D /= np.linalg.norm(D, axis=1)[:, None]; ao = np.zeros(len(P)); wt = np.zeros(len(P)); big = np.pad(vox, 1)
        for d in D:
            d = np.where((N @ d < 0)[:, None], -d, d); c = np.abs((N * d).sum(1)); hit = np.zeros(len(P))
            for a, w in [(.45, 1.), (.9, .85), (1.8, .65), (3.4, .45)]:
                q = P + N * r * .9 + d * a * (s.cell / 1.25) ** .5; i = np.clip(((q - lo) / r).astype(int) + 1, 0, np.array(big.shape) - 1); h = big[i[:, 0], i[:, 1], i[:, 2]] | (q[:, 1] < 0); hit = np.maximum(hit, h * w)
            ao += c * hit; wt += c
        A = np.clip(1.08 - ao / wt * 1.05, .22, 1); A = A * np.clip(.80 + P[:, 1] * .16, 0, 1)
        print(f'{s.name}: {len(P)} verts {len(I)} tris, grid {tuple(dims)} of {s.cell}, solid {true:.0f}, size {np.round(P.max(0) - P.min(0), 1)}, segs {len(s.walls)}')
        mid = P[I].mean(1); hid = np.zeros(len(I), bool)
        for a, c in s.inner: hid |= ((mid > np.array(a)) & (mid < np.array(c))).all(1)
        I = np.concatenate([I[~hid], I[hid]]); outer = int((~hid).sum())
        w = lambda a, t=np.float32: np.asarray(a, t).tobytes()
        return s.name.encode().ljust(16, b'\0') + struct.pack('<iiiii', len(P), len(I), outer, len(s.walls), len(s.spots)) + w(P) + w(N) + w(T) + w(np.c_[K, A]) + w(U) + w(M) + w(I[:, ::-1], np.int32) + struct.pack('<iii', *map(int, dims)) + struct.pack('<ffff', s.cell, *lo) + w(np.transpose(mass, (2, 1, 0))) + w(s.walls or np.zeros((0, 5))) + w(s.spots or np.zeros((0, 3)))

# ------------------------------------------------------------------------------------------------ furniture
def sofa(b, x, z, w, col, f=1):
    m = Mat(col, PLASTER, 'plaster'); b.box((x, .1, z), (x + w, .95, z + 1.9), m); b.box((x, .9, z if f > 0 else z + 1.4), (x + w, 1.9, z + .5 if f > 0 else z + 1.9), m)
    for q in (x - .35, x + w): b.box((q, .1, z), (q + .4, 1.35, z + 1.9), m)
    for i in range(2): b.box((x + .06 + i * w / 2, .9, z + (.5 if f > 0 else .05)), (x - .06 + (i + 1) * w / 2, 1.18, z + (1.85 if f > 0 else 1.4)), m, solid=False)
def table(b, x, y, z, w, d, h=1.5, col='9b6b3f'):
    m = Mat(col, PLANK, 'wood'); b.box((x, y + h - .16, z), (x + w, y + h, z + d), m)
    for a in (x + .1, x + w - .3):
        for c in (z + .1, z + d - .3): b.box((a, y, c), (a + .2, y + h - .16, c + .2), m, solid=False)
def bed(b, x, y, z, col): b.box((x, y, z), (x + 3.2, y + .7, z + 4.2), Mat('8a5a34', PLANK, 'wood')); b.box((x + .1, y + .7, z + .1), (x + 3.1, y + 1.2, z + 4.1), Mat('f7f2e8', SMOOTH)); b.box((x + .05, y + .8, z + 1.3), (x + 3.15, y + 1.3, z + 4.15), Mat(col, PAPER)); b.box((x, y, z - .2), (x + 3.2, y + 2.2, z + .05), Mat('8a5a34', PLANK, 'wood')); [b.box((x + a, y + 1.2, z + .2), (x + a + 1.2, y + 1.5, z + 1.), Mat('ffffff', SMOOTH), solid=False) for a in (.25, 1.75)]
def shelf(b, x, y, z, w, rng):
    b.box((x, y, z), (x + w, y + 3.4, z + .7), Mat('7c5433', PLANK, 'wood'))
    for r in range(3):
        a = x + .15
        while a < x + w - .3: q = rng.uniform(.10, .22); b.box((a, y + .3 + r * 1.05, z + .5), (a + q, y + .3 + r * 1.05 + rng.uniform(.6, .85), z + .82), Mat(rng.choice(['b5443a', '3f6f8f', 'd9a441', '5f8f4f', 'e8dcc0', '6d4a7c']), SMOOTH, 'plaster'), solid=False); a += q + .02
def kitchen(b, x, z, w):
    b.box((x, 0, z), (x + w, 1.8, z + 1.3), Mat('dfe8e2', SMOOTH, 'wood'), top=Mat('5b5148', SMOOTH)); b.box((x, 3.0, z), (x + w - 2, 4.3, z + .8), Mat('dfe8e2', SMOOTH, 'wood')); b.box((x + w, 0, z), (x + w + 1.6, 3.8, z + 1.5), Mat('f3f5f6', SMOOTH, 'concrete'))
    b.box((x + w * .3, .2, z + 1.3), (x + w * .3 + 1.3, 1.5, z + 1.36), DARK, solid=False)

# ------------------------------------------------------------------------------------------------ houses
def house(name, W, D, floors, skin, skin2, roof, trim, door, shut, inner, seed, garage=None, porch=True, chimney='a8553a', roofpitch=.72):
    b = Building(name, 1.25, 1.7); b.inner.append(((-W / 2 + .2, -1, -D / 2 + .2), (W / 2 - .2, floors * 5., D / 2 - .2))); rng = np.random.default_rng(seed); H = 5.0; w2, d2 = W / 2, D / 2; tm = Mat(trim, SMOOTH, 'wood'); sh = Mat(shut, SMOOTH, 'wood') if shut else None; T = .4; ww, wh = 2.3, 2.6
    fl = Mat('b98552', PLANK, 'wood'); ceil = Mat('f1ebdf', PLASTER, 'plaster'); xs = np.linspace(-w2, w2, int(W // 4.6) + 2)[1:-1]; zs = np.linspace(-d2, d2, int(D // 5.5) + 2)[1:-1]
    b.box((-w2 + T, 0, -d2 + T), (w2 - T, .06, d2 - T), fl)
    for f in range(floors):
        y0 = f * H + (.0 if f == 0 else 0); m = skin if f == 0 or skin2 is None else skin2; ins = Mat(inner[f % len(inner)], PAPER if f else PLASTER, 'plaster')
        dx = xs[np.argmin(np.abs(xs))] if len(xs) % 2 else 0.
        fr = [(q + w2 - ww / 2, q + w2 + ww / 2, 1.5, 1.5 + wh) for q in xs if f or abs(q - dx) > 2.6]; hf = fr + ([(dx + w2 - 1.25, dx + w2 + 1.25, 0, 4.05)] if f == 0 else [])
        back = [(q + w2 - ww / 2, q + w2 + ww / 2, 1.5, 1.5 + wh) for q in xs]; bd = f == 0
        if bd: back = back[:-1] + [(w2 + xs[-1] - 1.25, w2 + xs[-1] + 1.25, 0, 4.05)]
        side = [(q + d2 - ww / 2, q + d2 + ww / 2, 1.5, 1.5 + wh) for q in zs]
        b.wall((-w2, d2), (w2, d2), y0, y0 + H, m, ins, T, hf, track=f == 0); b.wall((w2, -d2), (-w2, -d2), y0, y0 + H, m, ins, T, back, track=f == 0)
        gh = side if not garage else side[:0]; b.wall((w2, d2), (w2, -d2), y0, y0 + H, m, ins, T, gh if f == 0 else side, track=f == 0); b.wall((-w2, -d2), (-w2, d2), y0, y0 + H, m, ins, T, side, track=f == 0)
        for h in fr: b.window((-w2 + h[0], y0 + 1.5, d2), X, Z, ww, wh, shutters=sh)
        for h in back[:-1] if bd else back: b.window((w2 - h[0], y0 + 1.5, -d2), -X, -Z, ww, wh)
        for h in side:
            if not (garage and f == 0): b.window((w2, y0 + 1.5, d2 - h[0]), -Z, X, ww, wh)
            b.window((-w2, y0 + 1.5, -d2 + h[0]), Z, -X, ww, wh)
        if f: b.box((-w2 + T, y0 - .42, -d2 + T), (w2 - T, y0, d2 - T), fl, bottom=ceil); [b.slab(q, u, Y * .32, n * .10, tm, solid=False) for q, u, n in [((-w2, y0 - .3, d2), X * W, Z), ((w2, y0 - .3, -d2), -X * W, -Z), ((w2, y0 - .3, d2), -Z * D, X), ((-w2, y0 - .3, -d2), Z * D, -X)]]
        # rooms
        zc = -d2 + D * .46; pw = Mat(inner[(f + 1) % len(inner)], PLASTER, 'plaster'); b.wall((-w2 + T, zc), (w2 - T, zc), y0 + .06, y0 + H - .4, ins, pw, .25, [(W * .30, W * .30 + 2.6, 0, 4.0), (W * .72, W * .72 + 2.6, 0, 4.0)], track=f == 0)
        xc = W * .08; b.wall((xc, zc), (xc, d2 - T), y0 + .06, y0 + H - .4, pw, ins, .25, [(1.2, 3.8, 0, 4.0)], track=f == 0)
        if f == 0:
            sofa(b, -w2 + 1.4, zc + .5, 3.6, ['b0413e', '3f7f8c', '7d5ba6', 'c98a2b'][seed % 4]); table(b, -w2 + 2.2, 0, zc + 3.4, 2.2, 1.3, .9); b.box((-w2 + 1.4, .06, zc + .3), (-w2 + 5.6, .10, zc + 5.6), Mat(['7a3b4f', '35607a', 'b0793a', '5c7a48'][seed % 4], PAPER), solid=False)
            b.box((-w2 + 2, .0, d2 - 1.5), (-w2 + 5, .9, d2 - .7), DARK); b.box((-w2 + 2.1, .95, d2 - 1.2), (-w2 + 4.9, 2.7, d2 - 1.05), Mat('16181c', SMOOTH, 'plaster', True))
            kitchen(b, -w2 + 1, -d2 + T, W * .42); table(b, 1.5, 0, -d2 + 2.6, 3.2, 1.9); shelf(b, w2 - 4.6, .06, zc + .1, 3.2, rng); table(b, xc + 2.2, 0, zc + 3.0, 2.6, 2.0)
        else:
            y = y0; bed(b, -w2 + 1.4, y, zc + .4, ['d3625a', '5f9bb5', '9a7cc0', 'e0a83e'][(seed + f) % 4]); bed(b, xc + 2., y, zc + .4, ['6fa36b', 'e08a4f', '4f7fb0', 'c9607f'][(seed + f) % 4]); shelf(b, -w2 + 5.4, y, zc + .1, 2.6, rng)
            b.box((-w2 + 1, y, -d2 + 1), (-w2 + 4.2, y + 1.3, -d2 + 2.8), Mat('fbfbfb', SMOOTH, 'plaster')); b.box((2, y, -d2 + .8), (5, y + 3.6, -d2 + 2.2), Mat('8a5a34', PLANK, 'wood'))
    e = floors * H; b.box((-w2 + T, e - .35, -d2 + T), (w2 - T, e, d2 - T), Mat('a98a63', PLANK, 'wood'), bottom=ceil)
    # stairs
    if floors > 1:
        for i in range(12): b.box((w2 - T - 2.0, .06, -d2 + .7 + i * .52), (w2 - T, .06 + (i + 1) * .40, -d2 + 1.22 + i * .52), Mat('a06f42', PLANK, 'wood'), solid=i % 3 == 0)
    # gable roof, ridge along x
    ov, th = .95, .42; rise = d2 * roofpitch; sl = np.array([0, rise, -d2]); L = np.linalg.norm(sl); un = sl / L; rm = Mat(roof, SHINGLE, 'wood'); wood = Mat('b28c62', PLANK, 'wood'); up = np.array([0, d2, rise]) / L
    for s_ in (1, -1):
        f = np.array([1, 1, s_]); p = np.array([-w2 - ov, e, (d2) * s_]) - un * f * ov; b.slab(p, X * (W + 2 * ov), un * f * (L + ov + .12), up * f * th, tm, top=rm, bottom=wood)
        q = np.array([-w2 - ov, e, d2 * s_]) - un * f * ov; b.box((-w2 - ov, q[1] - .02, min(q[2], q[2] + s_ * .34)), (w2 + ov, q[1] + .3, max(q[2], q[2] + s_ * .34)), tm, solid=False)          # gutter
    b.box((-w2 - ov, e + rise + .22, -.25), (w2 + ov, e + rise + .55, .25), Mat(roof, SMOOTH, 'wood'), solid=False)
    gm = skin2 or skin; gi = Mat('b28c62', PLANK, 'wood'); b.gable((w2, d2), (w2, -d2), e, rise, gm, gi); b.gable((-w2, -d2), (-w2, d2), e, rise, gm, gi)
    for sx in (1, -1): b.window((sx * w2, e + rise * .28, sx * .8), -Z * sx, X * sx, 1.6, 1.6)
    if chimney:
        cx, cz = w2 * .55, -d2 * .35; cm = Mat(chimney, BRICK, 'brick'); b.box((cx - .8, e + rise * .3, cz - .8), (cx + .8, e + rise + 2.0, cz + .8), cm); b.box((cx - 1., e + rise + 2.0, cz - 1.), (cx + 1., e + rise + 2.35, cz + 1.), Mat('c9c0b0', CONCRETE, 'concrete')); [b.box((cx + q - .25, e + rise + 2.35, cz - .25), (cx + q + .25, e + rise + 3.0, cz + .25), Mat('b5613c', SMOOTH, 'brick')) for q in (-.42, .42)]
    # base course, corner boards
    st = Mat('a59c8e', CONCRETE, 'concrete')
    for q, u, n, ho in [((-w2 - .12, 0, d2), X * (W + .24), Z, (dx + w2 - 1.3 + .12, dx + w2 + 1.3 + .12)), ((w2 + .12, 0, -d2), -X * (W + .24), -Z, (w2 + xs[-1] - 1.3 + .12 if False else w2 + xs[-1] - 1.3, w2 + xs[-1] + 1.4)), ((w2, 0, d2), -Z * D, X, None), ((-w2, 0, -d2), Z * D, -X, None)]:
        L_ = np.linalg.norm(u); uu = u / L_
        for a, c in ([(0, ho[0]), (ho[1], L_)] if ho else [(0, L_)]): b.slab(np.array(q, float) + uu * a, uu * (c - a), Y * .55, n * .12, st, solid=False)
    for sx in (1, -1):
        for sz in (1, -1): b.box((sx * w2 - .22, .55, sz * d2 - .22), (sx * w2 + .22, e, sz * d2 + .22), tm, solid=False)
    # front door, left open
    dm = Mat(door, SMOOTH, 'wood'); b.slab((dx - 1.2, .08, d2 - .3), np.array([.35, 0, -2.3]), Y * 3.95, np.array([.14, 0, .02]), dm, solid=False); [b.slab(np.array([dx - 1.2, y, d2 - .3]) + np.array([.35, 0, -2.3]) * .15, np.array([.35, 0, -2.3]) * .7, Y * 1.4, np.array([.20, 0, .03]), dm, solid=False) for y in (.5, 2.2)]
    for q in (dx - 1.42, dx + 1.22): b.box((q, 0, d2 - .1), (q + .2, 4.2, d2 + .14), tm, solid=False)
    b.box((dx - 1.42, 4.05, d2 - .1), (dx + 1.42, 4.35, d2 + .14), tm, solid=False); b.box((dx - 1.6, 0, d2), (dx + 1.6, .05, d2 + 2.2), st, solid=False)
    if porch:
        for q in (-2.3, 2.3): b.box((dx + q - .2, 0, d2 + 2.3), (dx + q + .2, 4.4, d2 + 2.7), tm); b.box((dx + q - .32, 0, d2 + 2.18), (dx + q + .32, .5, d2 + 2.82), tm, solid=False)
        b.box((dx - 2.8, 4.4, d2), (dx + 2.8, 4.75, d2 + 3.0), tm)
        for s_ in (1, -1): b.slab((dx + s_ * 3.1, 4.7, d2), np.array([-s_ * 3.1, 1.5, 0]), Z * 3.3, np.array([s_ * .1, .22, 0]), tm, top=rm, bottom=wood)
        b.quad(np.array([dx - 2.8, 4.75, d2 + 3.0]), X * 5.6, Y * 1.35, gm, taper=(0, 1, .5, .5)); b.solid((dx - 1.4, 4.75, d2), X * 2.8, Y * .7, Z * 3)
    if garage:
        gw = 9.5; x0, x1 = w2, w2 + gw; gz0, gz1 = -d2 + 1, d2 - 1.2; gh = 5.0; gi = Mat('cfc6b6', PLASTER, 'plaster'); b.wall((x0, gz1), (x1, gz1), 0, gh, skin, gi, T, [(1.2, gw - 1.2, 0, 4.0)], track=True); b.wall((x1, gz1), (x1, gz0), 0, gh, skin, gi, T, track=True); b.wall((x1, gz0), (x0, gz0), 0, gh, skin, gi, T, track=True)
        for i in range(4): b.slab((x0 + 1.2, .05 + i * .98, gz1 - .3), X * (gw - 2.4), Y * .92, Z * .14, WHITE)
        b.walls.append((x0 + 1.2, gz1 - .2, x1 - 1.2, gz1 - .2, .15))
        gr = 2.6; gd = gz1 - gz0; gm2 = (gz0 + gz1) / 2
        for s_ in (1, -1): v = np.array([0, gr, -gd / 2 * s_]); l = np.linalg.norm(v); b.slab(np.array([x0, gh, gm2 + gd / 2 * s_]) - v / l * .8, X * (gw + .8), v / l * (l + .85), np.array([0, gd / 2, gr * s_]) / l * .36, tm, top=rm, bottom=wood)
        b.gable((x1, gz1), (x1, gz0), gh, gr, gm, gi); b.gable((x0, gz0), (x0, gz1), gh, .01, gm, gi) if False else None
        [b.box((x1 - 1.6, 0, gz0 + 1 + i * 1.7), (x1 - .6, 1.2, gz0 + 2.2 + i * 1.7), Mat('c79a5c', PLASTER, 'wood')) for i in range(3)]
    return b
def shop(name='shop'):
    b = Building(name, 1.4, 1.8); W, D, H = 19., 16., 5.6; b.inner.append(((-W / 2 + .5, -1, -D / 2 + .5), (W / 2 - .5, 3 * H, D / 2 - .5))); w2, d2 = W / 2, D / 2; br = Mat('b9654a', BRICK, 'brick'); st = Mat('d9cfbc', CONCRETE, 'concrete'); ins = Mat('f3e3c6', PLASTER); T = .45; fl = Mat('d8d2c4', TILE, 'concrete'); gr = Mat('2f6f63', SMOOTH, 'wood')
    b.box((-w2 + T, 0, -d2 + T), (w2 - T, .06, d2 - T), fl)
    for f in range(3):
        y0 = f * H; big = [(1., 7.6, .9, 4.2), (11.4, 18., .9, 4.2), (8.1, 10.9, 0, 4.3)]; up = [(q - 1.2, q + 1.2, 1.4, 4.4) for q in (3., 7.3, 11.7, 16.)]; sd = [(q - 1.2, q + 1.2, 1.4, 4.4) for q in (4., 8., 12.)]
        b.wall((-w2, d2), (w2, d2), y0, y0 + H, gr if f == 0 else br, ins, T, big if f == 0 else up, track=f == 0); b.wall((w2, -d2), (-w2, -d2), y0, y0 + H, br, ins, T, [(8., 10.6, 0, 4.2)] if f == 0 else up, track=f == 0)
        for s_ in (1, -1): b.wall((s_ * w2, s_ * d2), (s_ * w2, -s_ * d2), y0, y0 + H, br, ins, T, sd if f else [], track=f == 0)
        if f == 0: [b.window((-w2 + h[0], .9, d2), X, Z, h[1] - h[0], 3.3, frame=Mat('e9c46a', SMOOTH, 'wood'), bars=(2, 0), sill=False, curtain='f7d7dc') for h in big[:2]]
        else:
            for h in up: b.window((-w2 + h[0], y0 + 1.4, d2), X, Z, 2.4, 3.0); b.window((w2 - h[0], y0 + 1.4, -d2), -X, -Z, 2.4, 3.0)
            for h in sd: b.window((w2, y0 + 1.4, d2 - h[0]), -Z, X, 2.4, 3.0); b.window((-w2, y0 + 1.4, -d2 + h[0]), Z, -X, 2.4, 3.0)
            b.box((-w2 + T, y0 - .5, -d2 + T), (w2 - T, y0, d2 - T), Mat('a9774a', PLANK, 'wood'), bottom=ins); b.wall((0, -d2 + T), (0, d2 - T), y0, y0 + H - .5, ins, ins, .3, [(5, 7.6, 0, 4.2)]); bed(b, -w2 + 1.5, y0, -3, '5f9bb5'); sofa_y = y0; table(b, 3, y0, 1, 3, 2.2); table(b, 3, y0, -6, 3, 2); b.box((w2 - 2.2, y0, -4), (w2 - 1, y0 + 3.6, -1), Mat('8a5a34', PLANK, 'wood'))
            for q, u, n in [((-w2, y0 - .35, d2), X * W, Z), ((w2, y0 - .35, -d2), -X * W, -Z), ((w2, y0 - .35, d2), -Z * D, X), ((-w2, y0 - .35, -d2), Z * D, -X)]: b.slab(q, u, Y * .4, n * .18, st, solid=False)
    e = 3 * H
    for q, u, n in [((-w2 - .3, e - .1, d2), X * (W + .6), Z), ((w2 + .3, e - .1, -d2), -X * (W + .6), -Z), ((w2, e - .1, d2), -Z * D, X), ((-w2, e - .1, -d2), Z * D, -X)]: b.slab(q, u, Y * .5, n * .45, st); b.slab(np.array(q) + Y * .5, u, Y * .9, -n * .4, br)
    b.box((-w2 + .4, e - .4, -d2 + .4), (w2 - .4, e + .1, d2 - .4), Mat('77716a', CONCRETE, 'concrete'), bottom=ins)
    b.box((3.5, e + .1, -5), (6.5, e + 2., -2.5), STEEL); b.box((3.9, e + 2., -4.6), (6.1, e + 2.25, -2.9), DARK); b.box((-7.5, e + .1, -6), (-5, e + 1.6, -4), STEEL)
    sg = Mat('fff1d0', SMOOTH, 'wood'); b.box((-w2 + .3, 4.55, d2), (w2 - .3, 5.55, d2 + .35), sg)                                  # name board
    n = 12
    for i in range(n): c = Mat('e2574c' if i % 2 else 'fbf4e6', SMOOTH, 'plaster'); x = -w2 + .6 + i * (W - 1.2) / n; w = (W - 1.2) / n; b.slab((x, 4.45, d2 + .1), X * w, np.array([0, -1.05, 2.3]), np.array([0, .10, .05]), c, solid=False); b.slab((x, 3.0, d2 + 2.36), X * w, Y * .5, Z * .08, c, solid=False)
    b.solid((-w2 + .6, 3.4, d2 + .1), X * (W - 1.2), Y * .15, Z * 2.3)
    b.box((-7.5, 0, -1.5), (4.5, 1.9, .1), Mat('c08a55', PLANK, 'wood'), top=Mat('f4efe4', SMOOTH)); b.box((-7.3, 1.9, -1.3), (1, 3.0, -.2), Mat('a8c8d4', SMOOTH, 'plaster', True)); b.box((-8.6, 0, -7), (7, 4, -6), Mat('b98552', PLANK, 'wood'))
    [b.box((-8.2 + i * 1.5, 1. + r * 1.3, -6), (-7.2 + i * 1.5, 1.5 + r * 1.3, -5.6), Mat(['d99a4a', 'f0a7c0', 'c97b3a', 'f6e2a0'][(i + r) % 4], SMOOTH), solid=False) for i in range(10) for r in range(2)]
    [table(b, x, 0, 3.4, 1.8, 1.8) for x in (-7, -2.5, 5.5)]
    return b
def tower(name='tower', W=24., n=10, H=6.2, seed=1):
    b = Building(name, 2.4, 3.2); w2 = W / 2; b.inner.append(((-w2 + 1.2, -1, -w2 + 1.2), (w2 - 1.2, n * H - .1, w2 - 1.2))); co = Mat('cdbfa9', CONCRETE, 'concrete'); gl = Mat('4d7488', SMOOTH, 'plaster', True); sp = Mat('6b8f9c', SMOOTH, 'concrete'); ins = Mat('eae4d8', PLASTER, 'concrete'); rng = np.random.default_rng(seed); bay = 6; bw = W / bay; ac = Mat('c8603f', SMOOTH, 'concrete')
    sides = [(np.array([-w2, 0, w2]), X, Z), (np.array([w2, 0, w2]), -Z, X), (np.array([w2, 0, -w2]), -X, -Z), (np.array([-w2, 0, -w2]), Z, -X)]
    b.box((-w2, 0, -w2), (w2, .08, w2), Mat('b9b2a6', TILE, 'concrete'))
    for f in range(n):
        y = f * H; top = y + H
        b.box((-w2 + .1, top - .7, -w2 + .1), (w2 - .1, top, w2 - .1), Mat('8d8578' if f < n - 1 else '6f6a64', CONCRETE, 'concrete'), bottom=ins)
        for p, u, m in sides:
            if f == 0:
                for i in range(bay):
                    if i in (2, 3) and m[2] > .5: continue
                    b.slab(p + u * (i * bw) - m * .7, u * bw, Y * (H - .7), m * .14, gl)
            else:
                b.slab(p + Y * (y) - m * .45, u * W, Y * 1.7, m * .45, sp, bottom=ins); b.slab(p + Y * (y + 1.7) - m * .35, u * W, Y * (H - 2.4), m * .12, gl)
                for i in range(bay): b.slab(p + u * (i * bw + bw / 2 - .1) + Y * (y + 1.7) - m * .3, u * .2, Y * (H - 2.4), m * .25, DARK, skip='-w', solid=False)
            b.slab(p + Y * (top - .75) - u * .0, u * W, Y * .85, m * .35, co)
        if f: [table(b, x, y, z, 3.2, 1.7, 1.5, 'c9b79c') for x in (-9, -4.6, 5.5) for z in (-9.5, 6.5) if rng.random() > .25]; [b.box((x + 1, y + 1.5, z + .5), (x + 2.4, y + 2.6, z + .7), DARK, solid=False) for x in (-9, 5.5) for z in (-9.5, 6.5)]
        for a, c in [((-3.5, 3.5), (3.5, 3.5)), ((3.5, 3.5), (3.5, -3.5)), ((3.5, -3.5), (-3.5, -3.5)), ((-3.5, -3.5), (-3.5, 3.5))]: b.wall(a, c, y, top - .7, ins, ins, .5, [(2.2, 4.8, 0, 4.6)] if a[1] == c[1] else [], ends=False)
        for i in range(bay + 1):
            for p, u, m in sides: b.slab(p + u * (i * bw - .5 if 0 < i < bay else (0 if i == 0 else W - 1.)) + Y * y, u * 1., Y * H, m * .5, co, solid=False); b.solid(p + u * (i * bw - .5 if 0 < i < bay else (0 if i == 0 else W - 1.)) + Y * y - m * .6, u * 1., Y * H, m * 1.1)
    e = n * H
    for p, u, m in sides: b.slab(p + Y * e - m * .5, u * W, Y * 1.6, m * .5, co); b.walls.append((p[0], p[2], (p + u * (W if m[2] < .5 else 2 * bw))[0], (p + u * (W if m[2] < .5 else 2 * bw))[2], .5))
    b.walls.append((bw, w2, w2, w2, .5)); b.box((-3.2, 4.6, w2), (3.2, 5.1, w2 + 3.6), ac); [b.box((x - .2, 0, w2 + 3), (x + .2, 4.6, w2 + 3.4), STEEL) for x in (-2.8, 2.8)]
    b.box((-6, e, -6), (2, e + 4, 2), co, top=Mat('77716a', CONCRETE)); [b.box((4 + 0, e, -8 + i * 5), (9, e + 2.2, -4.6 + i * 5), STEEL) for i in range(3)]; b.box((-9, e, 4), (-4, e + .8, 9), STEEL)
    for q in [(-8.6, 4.4), (-4.8, 4.4), (-8.6, 8.2), (-4.8, 8.2)]: b.box((q[0], e + .8, q[1]), (q[0] + .4, e + 4, q[1] + .4), DARK, solid=False)
    k = 10; wd = Mat('96653c', PLANK, 'wood')                                     # rooftop water barrel
    for i in range(k):
        a, c = i / k * 2 * np.pi, (i + 1) / k * 2 * np.pi; P = lambda t, r, y: np.array([-6.5 + r * np.cos(t), y, 6.5 + r * np.sin(t)]); b.quad(P(c, 2.4, e + 3.6), P(a, 2.4, e + 3.6) - P(c, 2.4, e + 3.6), Y * 4, wd); m_ = P(c, 2.7, e + 7.6); b.quad(m_, P(a, 2.7, e + 7.6) - m_, np.array([-6.5, e + 9.6, 6.5]) - (m_ + P(a, 2.7, e + 7.6)) / 2, Mat('55606a', SMOOTH), taper=(0, 1, .49, .51))
    b.solid((-8.4, e + 3.6, 4.6), X * 3.8, Y * 4.6, Z * 3.8); b.box((-1.7, e + 4, -1.7), (-1.3, e + 13, -1.3), Mat('d9534a', SMOOTH, 'concrete')); b.box((-2.4, e + 9, -1.6), (-.6, e + 9.2, -1.4), STEEL, solid=False)
    return b
# ------------------------------------------------------------------------------------------------ the same houses from far away
def low(name, W, D, floors, skin, skin2, roof, trim, door, shut, inner=None, seed=0, garage=None, porch=True, chimney='a8553a', roofpitch=.72):
    b = Building(name, 2.5, 99.); w2, d2 = W / 2, D / 2; e = floors * 5.; tm = Mat(trim, SMOOTH, 'wood'); rm = Mat(roof, SHINGLE, 'wood'); sh = Mat(shut, SMOOTH, 'wood') if shut else None
    xs = np.linspace(-w2, w2, int(W // 4.6) + 2)[1:-1]; zs = np.linspace(-d2, d2, int(D // 5.5) + 2)[1:-1]; dx = xs[np.argmin(np.abs(xs))] if len(xs) % 2 else 0.
    b.solid((-w2, 0, -d2), X * W, Y * e, Z * D); sides = [(np.array([-w2, 0, d2]), X, Z, W, xs), (np.array([w2, 0, -d2]), -X, -Z, W, xs), (np.array([w2, 0, d2]), -Z, X, D, zs), (np.array([-w2, 0, -d2]), Z, -X, D, zs)]
    for f in range(floors):
        m = skin if f == 0 or skin2 is None else skin2; y = f * 5.
        for k, (p, u, n, L, qs) in enumerate(sides):
            b.quad(p + Y * y, u * L, Y * 5., m, (p @ np.abs(u), y))
            for q in qs:
                if f == 0 and k == 0 and abs(q - dx) < 2.6: continue
                c = np.array([0, y + 1.5, 0]) + n * (abs(p @ n) + .06) + np.abs(u) * q; b.quad(c - u * 1.35 - Y * .16, u * 2.7, Y * 2.95, tm); b.quad(c - u * 1.02 + n * .03 + Y * .13, u * 2.04, Y * 2.34, GLS); b.quad(c - u * .06 + n * .05, u * .12, Y * 2.6, tm)
                if sh is not None and k == 0: [b.quad(c + u * a + n * .06, u * .68, Y * 2.6, sh) for a in (-1.95, 1.3)]
    for q, u, n in [((-w2, 4.7, d2), X * W, Z), ((w2, 4.7, -d2), -X * W, -Z)]:
        if floors > 1: b.quad(np.array(q) + n * .08, u, Y * .32, tm)
    b.quad(np.array([dx - 1.42, 0, d2 + .08]), X * 2.84, Y * 4.35, tm); b.quad(np.array([dx - 1.2, 0, d2 + .12]), X * 2.4, Y * 4., Mat(door, SMOOTH, 'wood'))
    rise = d2 * roofpitch; ov = .95; gm = skin2 or skin
    for s_ in (1, -1):
        o = np.array([0, e + rise + .4, 0]); v = np.array([0, -rise, d2 * s_]); v = v * (1 + ov / np.linalg.norm(v)); b.slab(o + v - X * (w2 + ov), X * (W + 2 * ov), -v, np.array([0, .34, .2 * s_]), tm, top=rm, bottom=tm)
        a = np.array([s_ * w2, e, s_ * d2]); b.quad(a, -Z * s_ * D, Y * rise, gm, (0, e), taper=(0, 1, .5, .5)); b.quad(np.array([s_ * (w2 + .06), e + rise * .28, s_ * .9]), -Z * s_ * 1.8, Y * 1.7, tm); b.quad(np.array([s_ * (w2 + .1), e + rise * .28 + .15, s_ * .7]), -Z * s_ * 1.4, Y * 1.4, GLS)
    if chimney: b.box((w2 * .55 - .8, e + rise * .3, -d2 * .35 - .8), (w2 * .55 + .8, e + rise + 2.3, -d2 * .35 + .8), Mat(chimney, BRICK, 'brick'))
    if porch:
        b.box((dx - 2.8, 4.4, d2), (dx + 2.8, 4.75, d2 + 3.), tm); [b.box((dx + q - .2, 0, d2 + 2.3), (dx + q + .2, 4.4, d2 + 2.7), tm, solid=False) for q in (-2.3, 2.3)]
        for s_ in (1, -1): b.slab((dx + s_ * 3.1, 4.7, d2), np.array([-s_ * 3.1, 1.5, 0]), Z * 3.3, np.array([s_ * .1, .22, 0]), tm, top=rm)
        b.quad(np.array([dx - 2.8, 4.75, d2 + 3.0]), X * 5.6, Y * 1.35, gm, taper=(0, 1, .5, .5))
    if garage:
        x1 = w2 + 9.5; g0, g1 = -d2 + 1, d2 - 1.2; gd = g1 - g0; gz = (g0 + g1) / 2; b.box((w2, 0, g0), (x1, 5, g1), skin); b.quad(np.array([w2 + 1.2, 0, g1 + .06]), X * 7.1, Y * 4, WHITE)
        for s_ in (1, -1): v = np.array([0, -2.6, gd / 2 * s_]) * 1.12; b.slab(np.array([w2, 8., gz]) + v, X * 10.3, -v, np.array([0, .3, .1 * s_]), tm, top=rm)
        b.quad(np.array([x1, 5, g1]), -Z * gd, Y * 2.6, gm, taper=(0, 1, .5, .5))
    return b
def lowshop(name):
    b = Building(name, 3., 99.); W, D, H = 19., 16., 5.6; w2, d2 = W / 2, D / 2; br = Mat('b9654a', BRICK, 'brick'); st = Mat('d9cfbc', CONCRETE, 'concrete'); gr = Mat('2f6f63', SMOOTH, 'wood')
    b.box((-w2, 0, -d2), (w2, 3 * H + 1.3, d2), br, top=Mat('77716a', CONCRETE, 'concrete')); b.quad(np.array([-w2, 0, d2 + .04]), X * W, Y * H, gr); [b.quad(np.array([x, .9, d2 + .09]), X * 6.6, Y * 3.3, GLS) for x in (-8.5, 1.9)]
    for f in (1, 2):
        for p, u, n, qs in [((-w2, 0, d2), X, Z, (3, 7.3, 11.7, 16)), ((w2, 0, -d2), -X, -Z, (3, 7.3, 11.7, 16)), ((w2, 0, d2), -Z, X, (4, 8, 12)), ((-w2, 0, -d2), Z, -X, (4, 8, 12))]:
            for q in qs: c = np.array(p, float) + u * q + Y * (f * H + 1.4) + n * .06; b.quad(c - u * 1.35 - Y * .15, u * 2.7, Y * 3.3, WHITE); b.quad(c - u * 1.05 + n * .04 + Y * .12, u * 2.1, Y * 2.76, GLS)
    b.box((-w2 - .3, 3 * H - .1, -d2 - .4), (w2 + .3, 3 * H + .4, d2 + .4), st, solid=False); b.box((-w2 + .3, 4.55, d2), (w2 - .3, 5.55, d2 + .35), Mat('fff1d0', SMOOTH, 'wood'))
    for i in range(12): c = Mat('e2574c' if i % 2 else 'fbf4e6', SMOOTH, 'plaster'); x = -w2 + .6 + i * 1.483; b.slab((x, 4.45, d2 + .1), X * 1.483, np.array([0, -1.05, 2.3]), np.array([0, .10, .05]), c, solid=False); b.slab((x, 3.0, d2 + 2.36), X * 1.483, Y * .5, Z * .08, c, solid=False)
    return b
def lowtower(name, W=24., n=10, H=6.2):
    b = Building(name, 4.8, 99.); w2 = W / 2; co = Mat('cdbfa9', CONCRETE, 'concrete'); gl = Mat('4d7488', SMOOTH, 'plaster', True); sp = Mat('6b8f9c', SMOOTH, 'concrete'); e = n * H; b.box((-w2 + .4, 0, -w2 + .4), (w2 - .4, e, w2 - .4), gl, top=Mat('6f6a64', CONCRETE, 'concrete'))
    for f in range(n): b.box((-w2, f * H - (.75 if f else 0), -w2), (w2, f * H + (1.7 if f else .3), w2), sp, solid=False); b.box((-w2 - .35, f * H + H - .75, -w2 - .35), (w2 + .35, f * H + H + .1, w2 + .35), co, solid=False)
    for i in range(7): [b.box((x - .5, 0, z - .5), (x + .5, e, z + .5), co, solid=False) for x, z in [(-w2 + i * 4, w2), (-w2 + i * 4, -w2), (w2, -w2 + i * 4), (-w2, -w2 + i * 4)]]
    b.box((-w2, e, -w2), (w2, e + 1.6, w2), co, top=Mat('6f6a64', CONCRETE, 'concrete')); b.box((-6, e, -6), (2, e + 4, 2), co); b.box((-8.7, e + 3.6, 4.3), (-4.3, e + 8.4, 8.7), Mat('96653c', PLANK, 'wood')); b.box((-1.7, e + 4, -1.7), (-1.3, e + 13, -1.3), Mat('d9534a', SMOOTH, 'concrete'))
    return b
R, S = lambda c: Mat(c, BRICK, 'brick'), lambda c: Mat(c, SIDING, 'wood'); PL = lambda c: Mat(c, PLASTER, 'plaster')
SPEC = {
 'brick': dict(W=18, D=14, floors=2, skin=R('b5583f'), skin2=S('e9dcc0'), roof='5a4a44', trim='f6f1e6', door='2f6b5c', shut='33594f', inner=['f0dcb8', 'c9dccf'], seed=1),
 'blue': dict(W=16, D=15, floors=2, skin=S('6f9fb8'), skin2=None, roof='48525e', trim='f8f5ee', door='d9903a', shut=None, inner=['e6e0f0', 'f3d9c4'], seed=2, chimney=None, roofpitch=.95),
 'cream': dict(W=20, D=14, floors=2, skin=PL('f0dfb6'), skin2=None, roof='a5492f', trim='fdf8ee', door='3f7f8c', shut='5b8c5a', inner=['f6e3da', 'd8e6ee'], seed=3, roofpitch=.6),
 'bungalow': dict(W=19, D=13, floors=1, skin=S('e8c26a'), skin2=None, roof='6b4f3f', trim='fbf6ec', door='b0413e', shut='7c4a35', inner=['dfe9d6', 'f0dcb8'], seed=4, garage=True, roofpitch=.62)}
JOBS = {'shop': shop, 'tower': tower, 'shop_low': lambda: lowshop('shop_low'), 'tower_low': lambda: lowtower('tower_low')}
for k_ in SPEC: JOBS[k_] = lambda k=k_: house(k, **SPEC[k]); JOBS[k_ + '_low'] = lambda k=k_: low(k + '_low', **SPEC[k])
def run(n): return JOBS[n]().finish()
if __name__ == '__main__':
    with Pool(4) as p: out = p.map(run, sorted(JOBS, key=lambda k: k != 'tower'), chunksize=1)
    open(sys.argv[1], 'wb').write(struct.pack('<i', len(out)) + b''.join(out))
