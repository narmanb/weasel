"""Sculpts the weasel as ONE continuous surface and bakes everything the body shader needs.

Rest pose: +Z forward (nose), +Y up, spine along x=y=0.
  tail tip z=-5.4 | rump z=0 | shoulders z~6 | head joint z=8.4 | nose z~10.95
One unit = the lean weasel's body radius.
"""
import sys, struct, numpy as np
from sdf import *

HEAD_Z = 8.4
TAIL_Z = -5.4
JAW_OPEN = np.radians(24.0)
HINGE = v(0, -0.26, 0.95)
EYE = v(0.50, 0.37, 1.60); EYE_R = 0.268
FRONT = dict(hip=(0.60, -0.30, 6.05), knee=(0.74, -0.98, 5.70), ank=(0.74, -1.62, 5.92), paw=(0.74, -1.95, 6.18))
BACK = dict(hip=(0.55, -0.10, 1.30), knee=(0.84, -0.86, 1.95), ank=(0.78, -1.52, 1.10), paw=(0.78, -1.95, 1.50))

ZR = np.array([-5.4, -5.2, -4.6, -3.0, -1.2, -0.3, 0.3, 1.3, 2.4, 3.6, 5.0, 6.0, 7.0, 7.9, 8.6, 9.2], np.float32)
RR = np.array([0.02, 0.15, 0.27, 0.27, 0.28, 0.40, 0.70, 1.00, 0.97, 0.92, 0.98, 0.99, 0.88, 0.80, 0.78, 0.60], np.float32)
from scipy.interpolate import PchipInterpolator
_prof = PchipInterpolator(ZR, RR)
_tz = np.linspace(-5.6, 9.4, 2000).astype(np.float32); _tr = _prof(np.clip(_tz, -5.4, 9.2)).astype(np.float32)
def rlean(z): return np.interp(z, _tz, _tr).astype(np.float32)

def d_trunk(p):
    z = p[..., 2]
    q = p.copy(); q[..., 0] = q[..., 0] / 0.97
    rad = np.sqrt(q[..., 0] ** 2 + q[..., 1] ** 2)
    d = (rad - rlean(z)) * 0.85
    d = np.maximum(d, z - 9.0)
    return np.maximum(d, -5.38 - z)

def d_leg(p, L, front):
    if front:
        d = capsule(p, L['hip'], L['knee'], 0.46, 0.31)
        d = smin(d, capsule(p, L['knee'], L['ank'], 0.30, 0.215), 0.15)
    else:
        d = ellipsoid(p, (0.58, -0.32, 1.45), (0.50, 0.78, 0.74), rotx(0.25))
        d = smin(d, capsule(p, (0.62, -0.3, 1.45), L['knee'], 0.50, 0.33), 0.25)
        d = smin(d, capsule(p, L['knee'], L['ank'], 0.31, 0.20), 0.15)
    a = v(*L['ank']); w = v(*L['paw'])
    d = smin(d, capsule(p, a, w + v(0, 0.02, -0.12), 0.21, 0.22), 0.12)
    d = smin(d, ellipsoid(p, w + v(0, -0.02, 0.02), (0.29, 0.19, 0.36)), 0.12)
    toes = None
    for i, (tx, tz) in enumerate([(-0.205, 0.27), (-0.07, 0.36), (0.075, 0.36), (0.205, 0.26)]):
        t = ellipsoid(p, w + v(tx, -0.055, tz), (0.092, 0.115, 0.165))
        toes = t if toes is None else np.minimum(toes, t)
    d = smin(d, toes, 0.05)
    return smax(d, -(p[..., 1] + 2.12), 0.06)   # flat soles

def ear_local(q):
    c = v(0.78, 0.74, 0.42); R = frame((0.42, 0.10, 0.90), (0.30, 1, -0.12))
    return (q - c) @ R

def d_ear(q):
    e = ear_local(q)
    r = np.sqrt(e[..., 0] ** 2 + (e[..., 1] * 0.92) ** 2)
    bow = e[..., 2] + 0.05 - 0.95 * r * r          # cupped, opening forward
    shell = np.sqrt(np.maximum(r - 0.285, 0) ** 2 + (bow) ** 2) - 0.062
    return shell * 0.8

def head_parts(p, fat=0.0):
    """p in head space (joint at origin), x already mirrored. Returns upper, lower, ear."""
    up = ellipsoid(p, (0, 0.20, 0.72), (0.98 + 0.10 * fat, 0.86, 1.16))
    up = smin(up, sphere(p, (0.50 + 0.30 * fat, -0.10 - 0.14 * fat, 0.98), 0.56 + 0.22 * fat), 0.35)
    up = smin(up, capsule(p, (0, 0.10, 1.40), (0, 0.00, 2.12), 0.60, 0.335), 0.35)
    up = smin(up, sphere(p, (0.155, -0.12, 2.12), 0.245 + 0.03 * fat), 0.20)
    up = smin(up, ellipsoid(p, (0.40, 0.64, 1.42), (0.26, 0.16, 0.34)), 0.28)
    # neck plug so the head always overlaps the body tube
    up = smin(up, ellipsoid(p, (0, 0.0, 0.05), (0.84 + .25 * fat, 0.84 + .1 * fat, 0.9)), 0.35)
    # sockets
    e = EYE + v(0.13, 0.03, 0.10)
    up = smax(up, -(length(p - e) - 0.275), 0.15)
    nose = ellipsoid(p, (0, 0.135, 2.375), (0.185, 0.130, 0.135))
    nose = smin(nose, ellipsoid(p, (0.088, 0.11, 2.385), (0.092, 0.088, 0.105)), 0.06)
    nose = smax(nose, -ellipsoid(p, (0.085, 0.10, 2.49), (0.040, 0.032, 0.06)), 0.03)
    up = smin(up, nose, 0.07)
    # philtrum
    ph = np.sqrt(p[..., 0] ** 2 + np.maximum(np.abs(p[..., 1] + 0.10) - 0.1, 0) ** 2 + (p[..., 2] - 2.40) ** 2) - 0.03
    up = smax(up, -ph, 0.05)
    # lower jaw, swung open
    R = rotx(JAW_OPEN)
    q = (p - HINGE) @ R + HINGE
    lo = capsule(q, (0, -0.40, 1.00), (0, -0.385, 2.02), 0.47 + 0.05 * fat, 0.215)
    lo = smin(lo, sphere(q, (0, -0.43 - 0.04 * fat, 1.98), 0.20 + 0.03 * fat), 0.1)
    if fat > 0:  # double chin
        lo = smin(lo, ellipsoid(p, (0, -0.86, 0.92), (0.80 * fat + 0.1, 0.44 * fat + 0.05, 0.80 * fat + 0.1)), 0.18)
    lip = q[..., 1] + 0.285 + 0.05 * sstep(1.4, 2.2, q[..., 2])
    lo = smax(lo, lip, 0.08)
    return up, lo, d_ear(p)

def d_cavity(p):
    R = rotx(JAW_OPEN * 0.5)
    q = (p - HINGE) @ R + HINGE
    return ellipsoid(q, (0, -0.33, 1.62), (0.30, 0.17, 0.66))

def d_head(p, fat=0.0):
    up, lo, ear = head_parts(p, fat)
    d = smin(up, lo, 0.10)
    d = smax(d, -d_cavity(p), 0.06)
    return smin(d, ear, 0.12)

def full(P, fat=0.0):
    p = mirror(P)
    d = d_trunk(p)
    d = smin(d, d_leg(p, FRONT, True), 0.40)
    d = smin(d, d_leg(p, BACK, False), 0.40)
    hp = p - v(0, 0, HEAD_Z)
    return smin(d, d_head(hp, fat), 0.35)

# ---- density warp: more triangles where the detail is ---------------------------------------
_wz = np.linspace(-5.8, 11.6, 1200)
_k = 0.95 + 0.42 * sstep(-0.8, 0.3, _wz) + 0.68 * sstep(8.2, 9.1, _wz)
_W = np.concatenate([[0], np.cumsum((_k[1:] + _k[:-1]) * 0.5 * np.diff(_wz))])
def unwarp(q):
    z = np.interp(q[..., 2], _W, _wz); k = np.interp(z, _wz, _k)
    x = q[..., 0] / k; y = q[..., 1] / k
    y = np.where(y < -1.25, -1.25 + (y + 1.25) / 1.6, y)
    return np.stack([x, y, z], -1).astype(np.float32)

def build(nverts, out, h=0.05):
    f = lambda q: full(unwarp(q))
    # sample one half, mirror it: the sculpt is perfectly symmetric
    half = int(np.ceil(2.45 / h))
    ax = h * np.arange(0, half + 1, dtype=np.float32)
    ay = np.arange(-3.65, 3.1, h, dtype=np.float32)
    az = np.arange(0.2, _W[-1] - 0.2, h, dtype=np.float32)
    P = np.stack(np.meshgrid(ax, ay, az, indexing='ij'), -1)
    vol = np.stack([f(s) for s in P])
    vol = np.concatenate([vol[:0:-1], vol], 0)
    from skimage.measure import marching_cubes, label
    vs, fs, _, _ = marching_cubes(vol, 0.0)
    vs = vs.astype(np.float32) * h + v(-half * h, ay[0], az[0])
    # largest shell only
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    n = len(vs); e = np.concatenate([fs[:, :2], fs[:, 1:]]); _, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)
    big = np.bincount(lab).argmax(); keep = lab == big; idx = np.cumsum(keep) - 1
    vs = vs[keep]; fs = idx[fs[keep[fs[:, 0]]]]
    vs, fs = remesh(vs, fs, nverts)
    p = project(full, unwarp(vs))
    # relax + reproject for even triangles
    n = norm(grad(full, p)); fs = fix_winding(p, fs, n)
    bake(p, fs, n, out)

def bake(p, f, n, out):
    m = mirror(p); hp = m - v(0, 0, HEAD_Z)
    z = p[:, 2]; N = len(p)
    dt = d_trunk(m); lf = d_leg(m, FRONT, True); lb = d_leg(m, BACK, False); dh = d_head(hp)
    up, lo, ear = head_parts(hp)
    # --- skin weights straight from the sculpt's own blends
    w_head = sstep(0.30, -0.30, dh - dt) * sstep(-0.55, 0.75, z - HEAD_Z)
    w_head = np.maximum(w_head, sstep(0.35, 0.95, z - HEAD_Z))
    dl = np.minimum(lf, lb); w_leg = sstep(-0.30, 0.42, dt - dl) * (z < 7.6)
    is_front = lf < lb
    def seg(L):
        ds = [seg_t(m, L['hip'], L['knee'])[1], seg_t(m, L['knee'], L['ank'])[1], seg_t(m, L['ank'], v(*L['paw']) + v(0, 0, 0.3))[1]]
        w = np.stack([1 / (d + 0.02) ** 5 for d in ds], -1); return w / w.sum(-1, keepdims=True)
    ws = np.where(is_front[:, None], seg(FRONT), seg(BACK))
    q = (hp - HINGE) @ rotx(JAW_OPEN * 0.5) + HINGE
    w_jaw = sstep(0.16, -0.16, (lo - up)) * sstep(0.62, 1.15, hp[:, 2]) * w_head
    incav = sstep(0.07, 0.02, np.abs(d_cavity(hp))) * (z > HEAD_Z + 1.05)
    w_jaw = np.where(incav > 0.5, sstep(0.05, -0.05, q[:, 1] + 0.33), w_jaw)
    w_ear = sstep(0.10, -0.02, ear - np.minimum(up, 9)) * sstep(-0.25, 0.05, ear_local(hp)[:, 1])
    # --- fat face: march each vertex outwards to the chubby sculpt
    fatf = lambda P: full(P, 1.0)
    pf = p.copy()
    for _ in range(14):
        d = fatf(pf); pf = pf - n * np.clip(d, -0.12, 0.12)[:, None] * 0.8
    dl2 = (pf - p); nf = norm(grad(fatf, pf))
    k = w_head * (1 - incav) * (1 - w_ear)
    k = k * sstep(0.30, 0.55, length(hp - EYE))           # keep the eyes put
    dl2 = dl2 * k[:, None]; nf = norm(lerp(n, nf, k[:, None]))
    # smooth the morph over the mesh
    A = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); A = np.concatenate([A, A[:, ::-1]])
    def smooth(a, it):
        for _ in range(it):
            s = np.zeros_like(a); c = np.zeros(N); np.add.at(s, A[:, 0], a[A[:, 1]]); np.add.at(c, A[:, 0], 1)
            a = 0.5 * a + 0.5 * s / (c[:, None] if a.ndim > 1 else c)
        return a
    dl2 = smooth(dl2, 4)
    # --- fur
    nose_d = ellipsoid(hp, (0, 0.13, 2.385), (0.195, 0.145, 0.15)); nose = sstep(0.035, 0.0, nose_d)
    mouth = incav
    eye_d = length(hp - EYE)
    ln = np.ones(N, np.float32)
    ln = lerp(ln, 1.75, sstep(0.0, -1.4, z) )                                   # bushy tail
    ln = lerp(ln, 0.60, sstep(0.75, 1.5, hp[:, 2]) * w_head)                    # face
    ln = lerp(ln, 0.20, sstep(1.45, 2.15, hp[:, 2]) * w_head)                   # muzzle
    ln = lerp(ln, 0.12, sstep(0.44, 0.27, eye_d))
    ln = lerp(ln, 0.42, w_ear)
    ln = lerp(ln, 0.55, w_leg * (ws[:, 1])); ln = lerp(ln, 0.26, w_leg * ws[:, 2])
    ruff = np.exp(-((hp[:, 2] - 0.85) / 0.4) ** 2) * sstep(0.35, -0.5, hp[:, 1]) * w_head
    ln = ln + 0.45 * ruff
    ln = ln * (1 - nose) * (1 - mouth)
    # comb direction: away from the nose, down the body, down the legs
    fl = np.zeros((N, 3), np.float32); fl[:, 2] = -1
    away = norm(p - v(0, 0.12, HEAD_Z + 2.55)); fl = lerp(fl, away, w_head[:, None])
    dn = np.zeros((N, 3), np.float32); dn[:, 1] = -1; dn[:, 2] = -0.35
    pawf = np.zeros((N, 3), np.float32); pawf[:, 2] = 1; pawf[:, 1] = -0.2
    fl = lerp(fl, dn, w_leg[:, None]); fl = lerp(fl, pawf, (w_leg * ws[:, 2])[:, None])
    ec = v(0.72, 0.52, 0.42); eo = norm(hp - ec); eo[:, 0] *= np.sign(p[:, 0]); fl = lerp(fl, eo, w_ear[:, None])
    fl = fl - n * (fl * n).sum(-1, keepdims=True); fl = norm(smooth(norm(fl), 3)); fl = norm(fl - n * (fl * n).sum(-1, keepdims=True))
    # --- colour masks
    wob = 0.10 * np.sin(z * 1.9 + 0.6) + 0.06 * np.sin(z * 4.3 + 1.3)
    belly = sstep(-0.30, -0.52, m[:, 1] + wob) * sstep(-0.9, 0.3, z)
    hb = sstep(0.02, -0.14, hp[:, 1] + 0.10 - 0.10 * hp[:, 2] * sstep(1.2, 2.2, hp[:, 2]) + 0.30 * sstep(1.0, 0.0, hp[:, 2]) + 0.04 * np.sin(hp[:, 2] * 6))
    belly = lerp(belly, hb, w_head)
    inner = sstep(0.1, -0.45, n[:, 0] * np.sign(p[:, 0])) * sstep(-0.4, -0.8, m[:, 1])
    belly = lerp(belly, np.maximum(inner * 0.9, 0.85 * ws[:, 2] * sstep(-1.72, -1.85, m[:, 1])), w_leg)
    dark = sstep(-3.35, -3.95, z)
    dark = np.maximum(dark, 0.35 * sstep(0.36, 0.29, eye_d))
    dark = np.maximum(dark, 0.30 * sstep(1.35, 2.2, hp[:, 2]) * sstep(0.10, 0.30, hp[:, 1]) * w_head)
    dark = dark * (1 - belly * 0.8)
    el = ear_local(hp); inear = w_ear * sstep(0.31, 0.20, np.sqrt(el[:, 0] ** 2 + el[:, 1] ** 2)) * sstep(-0.1, 0.4, (n * np.stack([np.sign(p[:, 0]) * 0.42, np.full(N, .1), np.full(N, .9)], -1)).sum(-1))
    belly = np.maximum(belly, 0.9 * inear); ln = lerp(ln, 0.30, inear)
    skin = np.maximum(nose, mouth)
    pink = mouth
    # --- ambient occlusion from the distance field
    ao = np.ones(N, np.float32)
    for i, s in enumerate([0.06, 0.14, 0.28, 0.5]):
        ao -= sat((s - full(p + n * s)) / s) * [0.22, 0.24, 0.24, 0.2][i]
    ao = smooth(sat(ao), 1)
    leg_id = np.where(is_front, 0, 2) + (p[:, 0] < 0)
    tan = fl
    with open(out, 'wb') as fh:
        fh.write(struct.pack('<ii', N, len(f)))
        for a in [p, n, tan, np.column_stack([dl2, ln]), np.column_stack([nf, w_jaw]),
                  np.column_stack([w_head, w_leg, ws[:, 1], ws[:, 2]]),
                  np.column_stack([w_ear, leg_id / 3.0, ao, sstep(0.9, 0.35, eye_d) * w_head * (hp[:, 1] > EYE[1] - 0.05)]),
                  np.column_stack([belly, dark, skin, pink])]:
            fh.write(np.ascontiguousarray(a, np.float32).tobytes())
        fh.write(np.ascontiguousarray(f[:, ::-1], np.int32).tobytes())   # Godot: clockwise front faces
    print(out, 'verts', N, 'tris', len(f), 'bounds', p.min(0), p.max(0))

if __name__ == '__main__':
    build(int(sys.argv[1]), sys.argv[2])
