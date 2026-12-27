"""Puts simulated garments back into a person: python drape_join.py <folder> <person>"""
import sys, os
import numpy as np
folder, who = sys.argv[1:3]
data = open(os.path.join(folder, who + ".raw"), "rb").read(); at = 0
def take(kind, n):
    global at
    a = np.frombuffer(data, kind, int(n), at).copy(); at += a.nbytes; return a
out = []; head = take("<u4", 3); out += [head, take("<f4", head[2] * 3)]; jacket = None; parts = []
for _ in range(head[1]):
    slot, mean = take("<u4", 1), take("<f4", 1); n = take("<u4", 2); p = {k: take("<f4", n[0] * w).reshape(-1, w) for k, w in (("P", 3), ("N", 3), ("T", 4), ("UV", 2), ("UV2", 2), ("C", 4))}; rest = [take("<i4", n[0] * 4), take("<f4", n[0] * 4), take("<i4", n[1])]
    f = os.path.join(folder, "%s.%d.npz" % (who, slot[0]))
    if os.path.exists(f):
        z = np.load(f); old = p["P"].copy()
        for k in z.files: p[k] = z[k]
        if slot[0] == 4: jacket = (old, p["P"] - old)
        print(who, slot[0], "folds: mean %.1f mm, most %.1f mm" % (np.linalg.norm(p["P"] - old, axis=1).mean() * 1000, np.linalg.norm(p["P"] - old, axis=1).max() * 1000))
    parts.append((slot, mean, n, p, rest))
J = out[1].reshape(-1, 3)
for slot, mean, n, p, rest in parts:
    if slot[0] == 6:                                  # the shaft of the shoe stays inside the trouser leg
        for a in (13, 16):
            on = np.sign(p["P"][:, 2]) == np.sign(J[a][2]); k = np.clip((p["P"][:, 1] - .085) / .05, 0, 1) * .34 * on
            for q in (0, 2): p["P"][:, q] += (J[a][q] - p["P"][:, q]) * k
    if slot[0] == 15 and jacket:                      # buttons follow the cloth they are sewn to
        for i in range(len(p["P"])): p["P"][i] += jacket[1][np.argmin(((jacket[0] - p["P"][i]) ** 2).sum(1))]
    out += [slot, mean, n] + [p[k] for k in ("P", "N", "T", "UV", "UV2", "C")] + rest
open(os.path.join(folder, who + ".bin"), "wb").write(b"".join(np.ascontiguousarray(a).tobytes() for a in out))
