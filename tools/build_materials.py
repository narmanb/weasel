"""Tiling building materials, 512px tiles stacked in one tall sheet (imported as a texture array): R = brightness (0.5 = as painted), G,B = surface slope, A = second colour (mortar, grout, moss)."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt as edt
from scipy.spatial import cKDTree
N = 512; rng = np.random.default_rng(8)
Y, X = np.mgrid[0:N, 0:N] / N
def spec(beta, lo=1, hi=999):
    f = np.fft.fftfreq(N) * N; r = np.hypot(*np.meshgrid(f, f)); r[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * r ** -beta * (r >= lo) * (r <= hi)).real; return np.argsort(np.argsort(n.ravel())).reshape(N, N) / (N * N - 1)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blur(a, s): return gaussian_filter(a, s, mode='wrap')
soft, mid, fine, grit = spec(1.8, 2, 30), spec(1.3, 8, 120), spec(.7, 30, 256), spec(.2, 90, 256)
SHEET = []
def out(name, lum, h, mask, depth):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth
    im = np.stack([lum, .5 - gx, .5 + gy, mask], -1); SHEET.append((np.clip(im, 0, 1) * 255).astype(np.uint8))
def bricks(cols, rows, gap, shift=.5, jag=.004):
    """distance to the joint, and a random number per block"""
    x = X + (spec(1.5, 4, 40) - .5) * jag; y = Y + (spec(1.5, 4, 40) - .5) * jag
    r = np.floor(y * rows); u = x * cols + (r % 2) * shift; c = np.floor(u) % cols; fu, fv = u % 1, (y * rows) % 1
    d = np.minimum(np.minimum(fu, 1 - fu) / cols, np.minimum(fv, 1 - fv) / rows); R = rng.random((rows + 1, cols + 1)); return d, R[(r % rows).astype(int), c.astype(int)], fu, fv, ss(gap * .6, gap * 1.5, d)
# plaster
out('0_plaster', .47 + .06 * soft + .04 * fine, blur(fine, 1.5) * .5 + soft * .3, ss(.75, .95, soft) * .25, 1.5)
# brick: 8 across, 24 courses to 2 tiles
d, k, fu, fv, m = bricks(6, 16, .0045); h = m * (.75 + .2 * k + .12 * fine) + .08 * mid
out('1_brick', .30 + .26 * k + .10 * mid + .06 * grit, blur(h, 1), 1 - m, 2.6)
# clapboard siding: 8 boards
v = (Y * 8) % 1; r = np.floor(Y * 8); h = v * .9; lum = .50 + .05 * (blur(rng.random((N, N)), (0, 60)) - .5) * 20 * .3 + .04 * fine - .22 * ss(.10, .0, v)
out('2_siding', lum, blur(h, .8), ss(.03, .0, v) * .6, 1.3)
# shingles: scalloped tiles
d, k, fu, fv, m = bricks(8, 8, .003); edge = np.minimum(fu, 1 - fu); lip = fv - .10 * (1 - np.sin(np.pi * fu) ** .5); h = lip * .8 + ss(0, .05, edge) * .25 + .05 * mid
out('3_shingle', .33 + .24 * k + .08 * mid + .10 * fine - .28 * ss(.12, .0, lip) - .10 * ss(.05, 0, edge), blur(h, .9), ss(.72, .92, soft) * .7, 1.8)
# planks
r = np.floor(X * 8); k = rng.random(8)[r.astype(int)]; fu = (X * 8) % 1; Yo = (Y + k * 3.3) % 1; g = np.sin((fu * 5 + 1.5 * np.sin(Yo * 6.28 + k * 9) + blur(rng.random((N, N)), (26, 1)) * 30) * 3.1); e = np.minimum(fu, 1 - fu); butt = np.abs(((Yo * 2) % 1) - .5); m = ss(.0, .05, e) * ss(.0, .006, butt)
out('4_planks', .36 + .22 * k + .05 * g + .04 * fine, blur(m * .8 + .06 * g, .8), 1 - m, 1.4)
# concrete
pt = rng.uniform(0, 1, (240, 2)); q, _ = cKDTree(pt, boxsize=1).query(np.stack([X, Y], -1).reshape(-1, 2)); q = q.reshape(N, N); pit = ss(.0, .009, q)
out('5_concrete', .40 + .14 * soft + .07 * mid + .05 * grit - .10 * (1 - pit), blur(pit * .7 + .25 * fine, .9), ss(.7, .95, mid) * .5, 1.5)
# tiles
d, k, fu, fv, m = bricks(8, 8, .003, 0, 0); out('6_tile', .47 + .07 * k + .02 * fine, blur(m, 1.2), 1 - m, 1.6)
# patterned wallpaper
a = np.cos(X * 6.283 * 8) * np.cos(Y * 6.283 * 8); out('7_paper', .46 + .08 * ss(.35, .5, a) - .05 * ss(-.35, -.5, a) + .03 * fine, blur(fine, 2) * .2, ss(.62, .7, a) * .5, 1.)
# smooth painted / metal / glass
out('8_smooth', .50 + .03 * (soft - .5) + .015 * (fine - .5), blur(soft, 3) * .4, ss(.8, 1, soft) * .15, .5)
# asphalt
q2, _ = cKDTree(rng.uniform(0, 1, (5200, 2)), boxsize=1).query(np.stack([X, Y], -1).reshape(-1, 2), k=2); st = np.clip((q2[:, 1] - q2[:, 0]) * 130, 0, 1).reshape(N, N); q3, _ = cKDTree(rng.uniform(0, 1, (9, 2)), boxsize=1).query(np.stack([(X + (mid - .5) * .10) % 1, (Y + (soft - .5) * .10) % 1], -1).reshape(-1, 2), k=2); cr = ss(.006, .0, (q3[:, 1] - q3[:, 0]).reshape(N, N) + .004 * fine - .002)
out('9_asphalt', .38 + .16 * (st - .5) + .14 * soft + .05 * grit, blur(st * .5 - cr, .8), cr * .9, 1.6)
Image.fromarray(np.concatenate(SHEET, 0)).save(sys.argv[1]); print('materials', len(SHEET))
