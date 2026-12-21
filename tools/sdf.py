"""Small signed-distance toolkit used to sculpt every model in the game."""
import numpy as np

def v(*a): return np.array(a, dtype=np.float32)
def length(p): return np.sqrt((p * p).sum(-1))
def norm(p): return p / np.maximum(length(p)[..., None], 1e-9)
def sat(x): return np.clip(x, 0.0, 1.0)
def sstep(a, b, x):
    t = sat((x - a) / (b - a)); return t * t * (3 - 2 * t)
def lerp(a, b, t): return a + (b - a) * t

def sphere(p, c, r): return length(p - v(*c)) - r

def ellipsoid(p, c, r, rot=None):
    q = p - v(*c)
    if rot is not None: q = q @ rot
    r = v(*r)
    k0 = length(q / r); k1 = length(q / (r * r))
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

def capsule(p, a, b, ra, rb=None):
    """Round cone (approximate) from a to b."""
    rb = ra if rb is None else rb
    a, b = v(*a), v(*b); ab = b - a
    t = sat(((p - a) @ ab) / (ab @ ab))
    return length(p - a - t[..., None] * ab) - lerp(ra, rb, t)

def seg_t(p, a, b):
    a, b = v(*a), v(*b); ab = b - a
    t = sat(((p - a) @ ab) / (ab @ ab))
    return t, length(p - a - t[..., None] * ab)

def box(p, c, h, r=0.0, rot=None):
    q = p - v(*c)
    if rot is not None: q = q @ rot
    q = np.abs(q) - v(*h) + r
    return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r

def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25
def smax(a, b, k): return -smin(-a, -b, k)

def rotx(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], np.float32)
def roty(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], np.float32)
def rotz(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], np.float32)
def frame(z, up=(0, 1, 0)):
    """Matrix whose columns are x,y,z axes with z along the given direction."""
    z = norm(v(*z)); x = norm(np.cross(v(*up), z)); y = np.cross(z, x)
    return np.stack([x, y, z], 1).astype(np.float32)

def mirror(p):
    q = p.copy(); q[..., 0] = np.abs(q[..., 0]); return q

def grad(f, p, e=0.004):
    g = np.empty_like(p)
    for i in range(3):
        d = np.zeros(3, np.float32); d[i] = e
        g[..., i] = (f(p + d) - f(p - d)) / (2 * e)
    return g

def project(f, p, iters=6, step=0.9, maxd=0.05):
    """Newton-project points on to f=0."""
    for _ in range(iters):
        g = grad(f, p); d = f(p)
        s = d / np.maximum((g * g).sum(-1), 0.05)
        m = np.clip(-s[..., None] * g * step, -maxd, maxd)
        p = p + m
    return p

def remesh(verts, faces, n, subdiv=0):
    import pyvista as pv, pyacvd
    fc = np.hstack([np.full((len(faces), 1), 3), faces]).astype(np.int64)
    m = pv.PolyData(verts.astype(np.float64), fc.ravel())
    c = pyacvd.Clustering(m)
    if subdiv: c.subdivide(subdiv)
    c.cluster(n); o = c.create_mesh()
    return np.asarray(o.points, np.float32), np.asarray(o.faces).reshape(-1, 4)[:, 1:].astype(np.int32)

def march(f, lo, hi, h, sym=False):
    from skimage.measure import marching_cubes
    lo = np.array(lo, np.float32); hi = np.array(hi, np.float32)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[i] + h * np.arange(n[i], dtype=np.float32) for i in range(3)]
    P = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    vol = np.concatenate([f(s) for s in np.array_split(P, 8, axis=0)], 0)
    vs, fs, _, _ = marching_cubes(vol, 0.0)
    return vs.astype(np.float32) * h + lo, fs.astype(np.int32)

def fix_winding(p, f, n):
    """Make faces counter-clockwise seen from outside (n = outward normals)."""
    fn = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    flip = (fn * (n[f[:, 0]] + n[f[:, 1]] + n[f[:, 2]])).sum(-1) < 0
    f = f.copy(); f[flip] = f[flip][:, ::-1]; return f
