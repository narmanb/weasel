"""Tiling noise used by ground, grass, cloth and sky."""
import sys, numpy as np
from PIL import Image
from scipy.spatial import cKDTree
N = 512; rng = np.random.default_rng(3)
def spec(beta, lo=1, hi=999):
    f = np.fft.fftfreq(N) * N; r = np.hypot(*np.meshgrid(f, f)); r[0, 0] = 1; a = r ** -beta * (r >= lo) * (r <= hi)
    n = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * a).real; n = np.argsort(np.argsort(n.ravel())).reshape(N, N) / (N * N - 1); return n
pts = rng.uniform(0, 1, (260, 2)); g = np.stack(np.meshgrid(*[(np.arange(N) + .5) / N] * 2), -1).reshape(-1, 2); d, _ = cKDTree(pts, boxsize=1).query(g, k=2)
cell = np.clip((d[:, 1] - d[:, 0]) * 22, 0, 1).reshape(N, N)
im = np.stack([spec(1.7, 2, 40), spec(1.2, 10, 200), cell, spec(0.4, 40, 256)], -1)
Image.fromarray((im * 255).astype(np.uint8)).save(sys.argv[1])
