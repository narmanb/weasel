"""Tiling 3D strand field for the shell fur. R = strand cross-section, G = per-strand random."""
import sys, numpy as np
from scipy.spatial import cKDTree
N, C = 96, 24
rng = np.random.default_rng(7)
g = np.stack(np.meshgrid(*[np.arange(C)] * 3, indexing='ij'), -1).reshape(-1, 3)
pts = (g + 0.5 + rng.uniform(-0.42, 0.42, g.shape)) / C
rnd = rng.uniform(0, 1, len(pts))
t = cKDTree(np.mod(pts, 1.0), boxsize=1.0)
ax = (np.arange(N) + 0.5) / N
P = np.stack(np.meshgrid(ax, ax, ax, indexing='ij'), -1).reshape(-1, 3)
d, i = t.query(P)
r = np.clip(1.0 - d * C / 0.78, 0, 1)
o = np.stack([r, rnd[i]], -1).reshape(N, N, N, 2)
with open(sys.argv[1], 'wb') as fh:      # every mip level, back to back
    while True:
        (o * 255 + 0.5).astype(np.uint8).tofile(fh)
        if o.shape[0] == 1: break
        n = max(o.shape[0] // 2, 1); m = np.minimum(np.arange(n) * 2, o.shape[0] - 1); k = np.minimum(m + 1, o.shape[0] - 1)
        o = sum(o[np.ix_(a, b, c)] for a in (m, k) for b in (m, k) for c in (m, k)) / 8
