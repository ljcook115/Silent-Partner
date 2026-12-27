"""Drapes the clothes: gives every sleeve, body and trouser leg a little more cloth than it needs, lets Blender's
cloth simulation settle it on the body, and writes the folds back into the person.
blender -b --factory-startup -P cloth.py -- <folder> <person>   (reads .raw and .skin, writes .bin)"""
import sys, os, time
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

folder, who, only, budget = (sys.argv[sys.argv.index("--") + 1:] + ["", "45"])[:4] if len(sys.argv[sys.argv.index("--") + 1:]) > 2 else sys.argv[sys.argv.index("--") + 1:] + ["", "45"]
budget = float(budget)
QUALITY = int(os.environ.get("CLOTH_QUALITY", "5"))
JACKET, TROUSER, BUTTON = 4, 5, 15
LEATHER = who in ("player_red", "player_coat")
t0 = time.time()
to_b = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
to_g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
smooth = lambda a, b, x: (lambda q: q * q * (3 - 2 * q))(np.clip((x - a) / (b - a), 0, 1))

data = open(os.path.join(folder, who + ".raw"), "rb").read()
at = 0
def take(kind, n):
    global at
    a = np.frombuffer(data, kind, int(n), at).copy(); at += a.nbytes; return a
head = take("<u4", 3)
J = take("<f4", head[2] * 3).reshape(-1, 3)
parts = []
for _ in range(head[1]):
    p = {"slot": take("<u4", 1), "mean": take("<f4", 1)}
    v, i = take("<u4", 2)
    for k, w in (("P", 3), ("N", 3), ("T", 4), ("UV", 2), ("UV2", 2), ("C", 4)):
        p[k] = take("<f4", v * w).reshape(-1, w)
    p["B"] = take("<i4", v * 4).reshape(-1, 4); p["W"] = take("<f4", v * 4).reshape(-1, 4); p["I"] = take("<i4", i).reshape(-1, 3)
    parts.append(p)

raw = open(os.path.join(folder, who + ".skin"), "rb").read()
n = np.frombuffer(raw, "<i4", 1)[0]; SP = np.frombuffer(raw, "<f4", n * 3, 4).reshape(-1, 3).copy()
m = np.frombuffer(raw, "<i4", 1, 4 + n * 12)[0]; SI = np.frombuffer(raw, "<i4", m * 3, 8 + n * 12).reshape(-1, 3)

# The arm inside the sleeve is drawn in a little, so the cloth has room to fold instead of stretching over muscle.
for a, b in ((5, 7), (8, 10)):
    ax = J[b] - J[a]; L = np.linalg.norm(ax); ax = ax / L; t = ((SP - J[a]) * ax).sum(1); on = (np.sign(SP[:, 2]) == np.sign(J[a][2])) & (np.linalg.norm(SP - J[a] - ax * t[:, None], axis=1) < .085)
    k = .14 * smooth(.0, .09, t) * smooth(L + .02, L - .03, t) * on; c = J[a] + ax * t[:, None]; SP += (c - SP) * k[:, None]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
def add(name, P, F):
    me = bpy.data.meshes.new(name); me.from_pydata(P.tolist(), [], F.tolist()); me.update()
    ob = bpy.data.objects.new(name, me); scene.collection.objects.link(ob); return ob

# Only the part of the body this garment touches.
cy = SP[SI].mean(1)
near = (cy[:, 1] < J[0][1] + .16) if only == "5" else (cy[:, 1] > J[0][1] - .22) & (cy[:, 1] < J[4][1] - .02)
SI = SI[near] if only else SI
body = add("body", to_b(SP), SI)
bpy.context.view_layer.objects.active = body
c = body.modifiers.new("c", "COLLISION")
body.collision.thickness_outer = .004; body.collision.cloth_friction = 12

FRAMES = 34
def weld(P):
    key, first, inv = np.unique(np.round(P, 5), axis=0, return_index=True, return_inverse=True)
    return first, inv.reshape(-1)

def drape(p):
    slot = int(p["slot"][0]); P0 = p["P"]; first, inv = weld(P0); P = P0[first].astype(np.float64); F = inv[p["I"]]
    F = F[(F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])]
    # Separate pieces such as pocket flaps ride along with the main one.
    root = np.arange(len(P))
    e = np.concatenate([F[:, :2], F[:, 1:]])
    while True:
        lo = np.minimum(root[e[:, 0]], root[e[:, 1]]); new = root.copy(); np.minimum.at(new, e[:, 0], lo); np.minimum.at(new, e[:, 1], lo); new = new[new]
        if (new == root).all(): break
        root = new
    ids, cnt = np.unique(root, return_counts=True); main = root == ids[cnt.argmax()]
    idx = np.full(len(P), -1); idx[main] = np.arange(main.sum()); Fm = idx[F[main[F].all(1)]]; Pm = P[main]
    x, y, z = Pm.T; side = np.where(z >= 0, 1, -1)
    rest = Pm.copy(); pin = np.zeros(len(Pm))
    if slot == JACKET:
        sh = np.where(z[:, None] >= 0, J[5], J[8]); wr = np.where(z[:, None] >= 0, J[7], J[10]); ax = wr - sh; L = np.linalg.norm(ax, axis=1); ax /= L[:, None]
        t = ((Pm - sh) * ax).sum(1); arm = smooth(.02, .10, t) * (np.abs(z) > J[5][2] - .02)
        extra = .135 if not LEATHER else .125
        rest += ax * (np.clip(t, 0, None) * extra * arm)[:, None]                      # sleeves cut long, so they stack
        q = Pm - (sh + ax * t[:, None]); rest += q * (.05 * arm)[:, None]
        drop = np.clip(J[3][1] - .10 - y, 0, None) * (1 - arm); rest[:, 1] -= drop * .035
        rest[:, 0] += (x - J[1][0]) * .035 * (1 - arm); rest[:, 2] += z * .035 * (1 - arm)
        neck = np.hypot(x - J[3][0], z)
        front = (x > J[2][0] + .02) & (np.abs(z) < .085) & (y > J[0][1] + .02)
        pin = np.maximum.reduce([smooth(.155, .115, neck) * (y > J[2][1]), front * .85, smooth(.99, 1.0, t / L) * arm * .9, (1 - arm) * smooth(J[5][1] + .015, J[5][1] + .035, y) * .8])
    else:
        hip, foot = J[11][1], y.min()
        drop = np.clip(hip - .05 - y, 0, None); rest[:, 1] -= drop * .055                 # and trousers break over the shoe
        cx = np.where(z >= 0, J[11][2], J[14][2]); leg = smooth(hip - .08, hip - .20, y); rest[:, 0] += (x - 0) * .05 * leg; rest[:, 2] += (z - cx) * .05 * leg
        pin = np.maximum(smooth(hip - .02, hip + .03, y), smooth(foot + .012, foot + .004, y) * .9)
    ob = add("cloth%d" % slot, to_b(Pm), Fm); ob.shape_key_add(name="Basis"); k = ob.shape_key_add(name="rest"); k.data.foreach_set("co", to_b(rest).astype(np.float32).ravel()); k.value = 0
    g = ob.vertex_groups.new(name="pin")
    lv = np.round(np.clip(pin, 0, 1), 2)
    for v in np.unique(lv[lv > 0]): g.add(np.nonzero(lv == v)[0].tolist(), float(v), "REPLACE")
    mod = ob.modifiers.new("cloth", "CLOTH"); s = mod.settings
    s.quality = QUALITY; s.mass = .35 if not LEATHER else .6; s.air_damping = 2
    s.tension_stiffness = s.compression_stiffness = 22; s.shear_stiffness = 9; s.bending_stiffness = .35 if not LEATHER else 1.1
    if slot == TROUSER: s.bending_stiffness = .5
    s.tension_damping = s.compression_damping = 12; s.shear_damping = 8; s.bending_damping = 1.5
    s.vertex_group_mass = "pin"; s.pin_stiffness = 2.0; s.rest_shape_key = k
    s.effector_weights.gravity = .45
    mod.collision_settings.collision_quality = 3; mod.collision_settings.distance_min = .003; mod.collision_settings.use_self_collision = False
    mod.point_cache.frame_start = 1; mod.point_cache.frame_end = FRAMES
    return dict(ob=ob, first=first, inv=inv, P=P, main=main, F=F)

jobs = [(p, drape(p)) for p in parts if int(p["slot"][0]) in (JACKET, TROUSER) and only in ("", str(int(p["slot"][0])))]
print(who, only, "set up %.1f s" % (time.time() - t0), [len(j["P"]) for _, j in jobs], flush=True)
scene.frame_end = FRAMES
for f in range(1, FRAMES + 1):
    scene.frame_set(f)
    if f in (2, 5, 10, 20): print(who, only, "frame", f, "%.1f s" % (time.time() - t0), flush=True)
    if time.time() - t0 > budget: print(who, only, "stopped at frame", f, flush=True); break
dg = bpy.context.evaluated_depsgraph_get()

def normals(P, F):
    n = np.zeros_like(P)
    for a, b, c in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        u, v = P[F[:, b]] - P[F[:, a]], P[F[:, c]] - P[F[:, a]]; x = np.cross(u, v); l = np.linalg.norm(x, axis=1); an = np.arctan2(l, (u * v).sum(1)); np.add.at(n, F[:, a], x * (an / np.maximum(l, 1e-12))[:, None])
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]

moved = {}
for p, j in jobs:
    me = j["ob"].evaluated_get(dg).to_mesh(); Q = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get("co", Q); Q = to_g(Q.reshape(-1, 3).astype(np.float64))
    P, main = j["P"], j["main"]; D = np.zeros_like(P); D[main] = Q - P[main]
    big = np.linalg.norm(D, axis=1); print(who, "slot", int(p["slot"][0]), "moved mean %.4f max %.4f" % (big.mean(), big.max()))
    D *= np.minimum(1, .045 / np.maximum(big, 1e-6))[:, None]
    # Relax once along the surface: keeps the folds, loses the facets.
    e = np.concatenate([j["F"][:, [0, 1]], j["F"][:, [1, 2]], j["F"][:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); s = np.zeros_like(D); c = np.zeros(len(D)); np.add.at(s, e[:, 0], D[e[:, 1]]); np.add.at(c, e[:, 0], 1); D = np.where(main[:, None], D * .6 + s / np.maximum(c, 1)[:, None] * .4, D)
    kd = KDTree(int(main.sum())); mi = np.nonzero(main)[0]
    for i in mi: kd.insert(P[i], int(i))
    kd.balance()
    for i in np.nonzero(~main)[0]:
        near = kd.find_n(P[i], 6); w = np.array([1 / (d + .003) for _, _, d in near]); D[i] = (D[[q for _, q, _ in near]] * w[:, None]).sum(0) / w.sum()
    R = P + D; Fg = j["F"]; nn = normals(R, Fg); old = normals(P, Fg); flip = np.sign((old[j["inv"]] * p["N"]).sum(1).mean()) or 1
    p["P"] = R[j["inv"]].astype(np.float32); N = (nn * flip)[j["inv"]]; p["N"] = N.astype(np.float32)
    T = p["T"][:, :3] - N * (p["T"][:, :3] * N).sum(1)[:, None]; p["T"][:, :3] = T / np.maximum(np.linalg.norm(T, axis=1), 1e-6)[:, None]
    # How deep in a fold each point lies, kept in the colour's green channel for the cloth shader.
    s = np.zeros_like(R); c = np.zeros(len(R)); a = np.concatenate([Fg[:, [0, 1]], Fg[:, [1, 2]], Fg[:, [2, 0]]]); a = np.concatenate([a, a[:, ::-1]]); L = R.copy()
    for _ in range(5): s[:] = 0; c[:] = 0; np.add.at(s, a[:, 0], L[a[:, 1]]); np.add.at(c, a[:, 0], 1); L = s / np.maximum(c, 1)[:, None]
    deep = ((L - R) * nn * flip).sum(1); p["C"][:, 1] = np.clip(.5 + deep[j["inv"]] / .016, 0, 1)
    moved[int(p["slot"][0])] = (kd, D)
if only:                                                              # one garment: leave it for the join step
    p, _ = jobs[0]; np.savez(os.path.join(folder, "%s.%s.npz" % (who, only)), **{k: p[k] for k in ("P", "N", "T", "C")})
    print(who, only, "%.1f s" % (time.time() - t0)); sys.exit(0)
for p in parts:                                                       # buttons follow the jacket
    if int(p["slot"][0]) == BUTTON and JACKET in moved:
        kd, D = moved[JACKET]
        for i in range(len(p["P"])):
            near = kd.find_n(p["P"][i], 4); p["P"][i] += np.mean([D[q] for _, q, _ in near], 0).astype(np.float32)
with open(os.path.join(folder, who + ".bin"), "wb") as f:
    f.write(head.tobytes()); f.write(J.tobytes())
    for p in parts:
        f.write(p["slot"].tobytes()); f.write(p["mean"].tobytes()); f.write(np.array([len(p["P"]), p["I"].size], "<u4").tobytes())
        for k in ("P", "N", "T", "UV", "UV2", "C", "B", "W", "I"): f.write(np.ascontiguousarray(p[k]).tobytes())
print(who, "%.1f s" % (time.time() - t0))
