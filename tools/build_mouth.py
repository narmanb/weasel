"""Teeth and tongue, sculpted with the same toolkit. Upper teeth in head space, the rest in jaw space."""
import sys, struct, numpy as np
from sdf import *
def cone(p, a, b, r): return capsule(p, a, b, r, 0.012)
def up(P):
    p = mirror(P)
    d = cone(p, (0.135, -0.20, 2.17), (0.142, -0.46, 2.20), 0.050)
    for i, x in enumerate([0.022, 0.062, 0.099]): d = np.minimum(d, capsule(p, (x, -0.20, 2.245 - .010 * i), (x, -0.315, 2.255 - .010 * i), 0.019, 0.014))
    for i in range(4): d = np.minimum(d, cone(p, (0.185 + .020 * i, -0.20, 2.02 - 0.12 * i), (0.180 + .020 * i, -0.335, 2.02 - 0.12 * i), 0.042))
    return d
def lo(P):       # origin = jaw hinge, jaw shut orientation
    p = mirror(P)
    d = cone(p, (0.105, -0.06, 1.06), (0.108, 0.13, 1.09), 0.042)
    for i in range(4): d = np.minimum(d, cone(p, (0.140 + .018 * i, -0.06, 0.93 - 0.12 * i), (0.138 + .018 * i, 0.05, 0.93 - 0.12 * i), 0.036))
    return d
def tongue(P):
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    y0 = -0.035 + 0.05 * np.sin(np.clip((z - 0.1) / 0.9, 0, 1) * 2.6)
    q = np.stack([x, y - y0, z], -1)
    d = ellipsoid(q, (0, 0, 0.55), (0.135, 0.042, 0.50))
    return smax(d, -(np.sqrt(x ** 2 + (q[..., 1] - 0.05) ** 2) - 0.016), 0.03)
with open(sys.argv[1], 'wb') as fh:
    for name, f, a, b, h, n in [('teeth_up', up, (-.32, -.5, 1.55), (.32, -.12, 2.32), .012, 1100), ('teeth_lo', lo, (-.28, -.12, .45), (.28, .18, 1.16), .012, 800), ('tongue', tongue, (-.2, -.12, 0), (.2, .1, 1.1), .02, 500)]:
        vs, fs = march(f, a, b, h); p, t = remesh(vs, fs, n); p = project(f, p); nr = norm(grad(f, p, .002)); t = fix_winding(p, t, nr)
        nm = name.encode().ljust(16, b'\0'); fh.write(nm + struct.pack('<ii', len(p), len(t))); fh.write(p.tobytes() + nr.astype(np.float32).tobytes() + t[:, ::-1].astype(np.int32).tobytes()); print(name, len(p))
