"""Grows the bull's coat on his mask: short and flat on the face, thicker down the neck, a shaggy tuft between the
horns, nothing on the muzzle or round the eyes. Run with Blender's Python: python fur.py <mask.bin> <out.strips>"""
import sys
import numpy as np
rng = np.random.default_rng(4)
d = open(sys.argv[1], "rb").read(); at = 0
def take(t, n):
    global at
    a = np.frombuffer(d, t, int(n), at); at += a.nbytes; return a
s, j = take("<u4", 2); take("<f4", j * 3); part = {}
for _ in range(s):
    slot, v, i = take("<u4", 3); P = take("<f4", v * 3).reshape(-1, 3).astype(float); N = take("<f4", v * 3).reshape(-1, 3).astype(float); take("<f4", v * 4); part[int(slot)] = (P, N, take("<i4", i).reshape(-1, 3))
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)
step = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))
def closest(p, q):                                                   # index of the nearest q, without building every difference
    p, q = p.astype(np.float32), q.astype(np.float32); qq = (q ** 2).sum(1)
    return np.concatenate([(qq - 2 * p[i:i + 8000] @ q.T).argmin(1) for i in range(0, len(p), 8000)])
def nearest(p, q): return np.linalg.norm(p - q[closest(p, q)], axis=1)
def scatter(slot, n):
    P, N, I = part[slot]; a = np.linalg.norm(np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]]), axis=1); t = rng.choice(len(I), n, p=a / a.sum())
    u, v = np.sqrt(rng.random(n)), rng.random(n); w = np.stack([1 - u, u * (1 - v), u * v], 1)[..., None]
    return (P[I[t]] * w).sum(1), unit((N[I[t]] * w).sum(1))
COUNT, NODES = 60000, 6
p1, n1 = scatter(1, int(COUNT * .9)); p2, n2 = scatter(4, COUNT - len(p1)); p, n = np.concatenate([p1, p2]), np.concatenate([n1, n2]); ear = np.arange(len(p)) >= len(p1)
centre = np.array([.03, .08, 0]); n = np.where(((p - centre) * n).sum(1, keepdims=True) < 0, np.where(ear[:, None], n, -n), n)
muzzle = nearest(p, part[2][0][::6]); eyes = nearest(p, part[0][0][::4]); horns = nearest(p, part[3][0][::4])
x, y, z = p.T
wob = lambda f, k: np.sin(x * f + k) * np.sin(y * f * 1.2 + k * 2.3) + np.sin(z * f * 1.1 + k * 1.7)
tuft = step(.185, .225, y) * step(.075, .045, np.abs(z)) * ~ear
length = .0075 + .0045 * step(.10, .0, x) + .007 * step(-.02, -.10, y) + .003 * step(.05, -.08, x)
length *= .30 + .70 * step(.002, .030, muzzle); length *= .25 + .75 * step(.004, .022, eyes); length *= .5 + .5 * step(.002, .014, horns)
length = np.where(ear, .010, length); length = length * (1 - tuft) + .046 * tuft; length *= rng.uniform(.70, 1.12, len(p)) * (1 + .14 * wob(90, 1))
# The coat lies away from a whorl between the eyes, then back along the cheeks and down the neck.
whorl = np.array([.125, .160, 0]); flow = unit(p - whorl) * np.array([.9, 1.1, 1.1]) + np.array([-.55, -.25, 0]) * step(.12, .02, x)[:, None]
flow = np.where(tuft[:, None] > .3, np.stack([np.full_like(x, .85), np.full_like(x, -.45), np.sign(z) * .25 + wob(70, 4) * .30], 1), flow); flow = np.where(ear[:, None], np.stack([np.full_like(x, .1), np.full_like(x, .1), np.sign(z)], 1), flow)
flow += np.stack([wob(120, 2), wob(130, 5), wob(125, 8)], 1) * .16 + rng.normal(size=p.shape) * .10
flow = unit(flow - n * (flow * n).sum(1, keepdims=True))
out = np.zeros((len(p), NODES, 4), np.float32); q = p - n * .0006; dirn = unit(flow + n * (.55 + .5 * tuft[:, None])); out[:, 0, :3] = q
for k in range(1, NODES):
    t = k / (NODES - 1); q = q + dirn * (length / (NODES - 1))[:, None]; out[:, k, :3] = q; dirn = unit(dirn + flow * .35 - n * (.10 + .02 * tuft[:, None]) + np.array([0, -1, 0]) * (.30 * tuft)[:, None]); out[:, k, 3] = .16 + .84 * t ** .8
# Tufts: draw each hair toward a neighbour, more in the long hair on top.
lead = rng.choice(len(p), 4200, replace=False); near = closest(p, p[lead]); k = (.28 + .42 * tuft)[:, None]
for i in range(1, NODES): out[:, i, :3] += (out[lead[near], i, :3] - out[:, i, :3]) * k * (i / (NODES - 1)) ** .9 * (np.linalg.norm(p - p[lead[near]], axis=1) < .02)[:, None]
out[:, 0, 3] = np.clip(.5 + .22 * wob(40, 3) + rng.normal(size=len(p)) * .16, 0, 1)
keep = (length > .0017) & (eyes > .003); out = out[keep][rng.permutation(keep.sum())].astype("<f4")
out = out[:15000]                                                     # as many as the game draws (scripts/strip_hair.gd reads this)
with open(sys.argv[2], "wb") as f:
    f.write(np.array([*centre, .12, .15, .1, *[0] * 10], "<f4").tobytes()); f.write(np.array([NODES, len(out)], "<u4").tobytes()); f.write(out.tobytes()); f.write(np.array([0, 0], "<u4").tobytes())
print("coat:", len(out), "hairs")
