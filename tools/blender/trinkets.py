"""What people wear on top of their clothes. Run through tools/make_props.ps1.

Each person's model is loaded from models/, and every piece is laid onto its surface, then moves with the
clothing beneath it. Run this again after tools/make_models.ps1 changes somebody's shape.
Blender's -Y is the wearer's right. Names match models/<name>.bin.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from mathutils.kdtree import KDTree

HIPS, SPINE, CHEST, NECK, HEAD, R_ARM, R_FORE, R_HAND, L_ARM, L_FORE, L_HAND = range(11)
SKIN, HAIR, SHIRT, TIE, JACKET, TROUSER, SHOE = range(7)


class Body:
    """A person as exported by tools/Human.cs, standing at rest with arms held out at 45 degrees."""

    def __init__(self, name):
        d = open(os.path.join(ROOT, "models", name + ".bin"), "rb").read()
        at = 0

        def take(kind, n):
            nonlocal at
            a = np.frombuffer(d, kind, n, at)
            at += a.nbytes
            return a
        _, surfaces, joints = take("<u4", 3)
        g = lambda a: np.stack([a[:, 0], -a[:, 2], a[:, 1]], 1)
        self.J = [Vector(v) for v in g(take("<f4", joints * 3).reshape(-1, 3)).tolist()]
        V, F, B, W = [], [], [], []
        for _ in range(surfaces):
            slot = int(take("<u4", 1)[0])
            take("<f4", 1)
            vc, ic = (int(q) for q in take("<u4", 2))
            p = g(take("<f4", vc * 3).reshape(-1, 3))
            take("<f4", vc * 3 + vc * 4 + vc * 2 + vc * 2 + vc * 4)
            b, w = take("<i4", vc * 4).reshape(-1, 4), take("<f4", vc * 4).reshape(-1, 4)
            t = take("<i4", ic).reshape(-1, 3)
            if slot in (1, 9, 10, 11, 12, 14):         # hair, eyes, brows, glasses and lashes
                continue
            base = sum(len(q) for q in V)
            V.append(p); B.append(b); W.append(w); F.append(t + base)
        self.V, self.B, self.W = np.concatenate(V), np.concatenate(B), np.concatenate(W)
        self.tree = BVHTree.FromPolygons(self.V.tolist(), np.concatenate(F).tolist())
        arm = np.where(np.isin(self.B, [5, 6, 7, 8, 9, 10, 17, 18, 41, 42, 43, 44, 47, 48, *range(51, 81)]), self.W, 0).sum(1)
        tri = np.concatenate(F)
        self.trunk = BVHTree.FromPolygons(self.V.tolist(), tri[(arm[tri] < 0.3).all(1)].tolist())
        self.kd = KDTree(len(self.V))
        for i, v in enumerate(self.V):
            self.kd.insert(v, i)
        self.kd.balance()

    def weights(self, p):
        """Bones and weights at a point on the clothing, blended from the vertices round it. A dict of them is used as it is."""
        sum_ = dict(p) if isinstance(p, dict) else {}
        for _, i, d in () if sum_ else self.kd.find_n(p, 5):
            k = 1 / (d + 0.004)
            for b, w in zip(self.B[i], self.W[i]):
                sum_[int(b)] = sum_.get(int(b), 0) + float(w) * k
        top = sorted(sum_.items(), key=lambda q: -q[1])[:4]
        all_ = sum(w for _, w in top)
        top += [(0, 0.0)] * (4 - len(top))
        return [b for b, _ in top], [w / all_ for _, w in top]

    def hit(self, o, d, tree=None):
        q = (tree or self.tree).ray_cast(Vector(o), Vector(d).normalized())
        if q[0] is None:
            raise SystemExit("Nothing there: %s toward %s" % (tuple(o), tuple(d)))
        n = q[1]
        return q[0], n if n.dot(Vector(d)) < 0 else -n

    def front(self, y, z): return self.hit((1, y, z), (-1, 0, 0))
    def back(self, y, z): return self.hit((-1, y, z), (1, 0, 0))
    def over(self, x, y): return self.hit((x, y, 1.62), (0, 0, -1))
    def flank(self, x, z, s): return self.hit((x, s, z), (0, -s, 0), self.trunk)
    def side(self, ang, z): return self.hit((math.cos(ang), math.sin(ang), z), (-math.cos(ang), -math.sin(ang), 0), self.trunk)

    def round(self, a, b, t, ang, off=0.0):
        """A point on the sleeve between two joints, `ang` round from the front."""
        c = self.J[a].lerp(self.J[b], t)
        ax = (self.J[b] - self.J[a]).normalized()
        u = (Vector((1, 0, 0)) - ax * ax.x).normalized()
        d = u * math.cos(ang) + ax.cross(u) * math.sin(ang)
        q, n = self.hit(c + d * 0.16, -d)
        return q + d * off, d


def seat(p, spot, spin=0, lift=0.0):
    """Work on a small rigid piece at a spot on the clothes: Z out of the cloth, Y up the body."""
    q, n = spot
    up = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    x = up.cross(n).normalized()
    m = Matrix((x, n.cross(x), n)).transposed().to_4x4()
    m.translation = q + n * lift

    @contextmanager
    def go():
        p.anchor = q.copy()
        p.stack.append(m @ Matrix.Rotation(math.radians(spin), 4, "Z"))
        yield p
        p.stack.pop()
        p.anchor = None
    return go()


def taut(b, run, half, off):
    """A strap pulled tight along a run of spots: three lines of points, `half` either side of the middle one, that bridge
    the folds under them instead of dipping in."""
    n_ = len(run)
    near = lambda i, k: range(max(0, i - k), min(n_, i + k + 1))
    norm = [sum((run[j][1] for j in near(i, 3)), Vector()).normalized() for i in range(n_)]
    lanes = []
    for k in (-1, 0, 1):
        lane = []
        for i, (q, _) in enumerate(run):
            d = (run[min(n_ - 1, i + 1)][0] - run[max(0, i - 1)][0]).normalized()
            at = q + d.cross(norm[i]).normalized() * half * k
            on = b.tree.ray_cast(at + norm[i] * 0.05, -norm[i], 0.09)[0]
            lane.append(on if on is not None else at)
        lanes.append(lane)
    # How far each spot has to come out to clear the cloth beside it and along from it.
    rise = [max((lanes[k][j] - lanes[k][i]).dot(norm[i]) for k in range(3) for j in near(i, 3)) for i in range(n_)]
    rise = [max(rise[i], sum(rise[j] for j in near(i, 2)) / len(near(i, 2))) for i in range(n_)]
    flat = [max((lanes[k][i] - lanes[1][i]).dot(norm[i]) for k in range(3)) for i in range(n_)]
    out = []
    for k in range(3):
        for i in range(n_):
            q = lanes[k][i]
            out.append(q + norm[i] * (off + rise[i] + max(0.0, flat[i] - (q - lanes[1][i]).dot(norm[i])) * 0.5))
    return out, [[k * n_ + i, k * n_ + i + 1, (k + 1) * n_ + i + 1, (k + 1) * n_ + i] for k in range(2) for i in range(n_ - 1)], norm


def rest(b, spot, lo, hi):
    """Turns a spot so that something stiff, reaching from corner `lo` to `hi` round it, lies flat against the cloth there
    without cutting into it."""
    q, n = spot
    n = Vector((n.x, n.y, 0)).normalized()
    x = Vector((0, 0, 1)).cross(n)
    a, c = [], []
    for i in range(7):
        for j in range(9):
            u, v = mix(lo[0], hi[0], i / 6), mix(lo[1], hi[1], j / 8)
            on = b.trunk.ray_cast(q + x * u + Vector((0, 0, v)) + n * 0.15, -n, 0.3)[0]
            if on is not None:
                a.append((u, v, 1.0)); c.append((on - q).dot(n))
    a, c = np.array(a), np.array(c)
    s, t, _ = np.linalg.lstsq(a, c, rcond=None)[0]
    up = float((c - a[:, 0] * s - a[:, 1] * t).max())       # the highest fold decides how far off it sits
    return q + n * up, (n - x * float(s) - Vector((0, 0, 1)) * float(t)).normalized()


def refine(pts, faces, most=0.012):
    """Splits a flat shape finely enough to follow the folds it is laid on."""
    bm = bmesh.new()
    v = [bm.verts.new((*q, 0)) for q in pts]
    for f in faces:
        bm.faces.new([v[i] for i in f])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    for _ in range(5):
        long_ = [e for e in bm.edges if e.calc_length() > most]
        if not long_:
            break
        bmesh.ops.subdivide_edges(bm, edges=long_, cuts=1)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.verts.index_update()
    out = [(q.co.x, q.co.y) for q in bm.verts], [[q.index for q in f.verts] for f in bm.faces]
    bm.free()
    return out


def decal(p, mat, pts, faces, place, off=0.003):
    """Flat shape laid over the cloth. `place(a, b)` finds the spot for each of its points."""
    pts, faces = refine(pts, faces)
    hits = [place(a, b) for a, b in pts]
    v = [q + n * off for q, n in hits]
    out = []
    for f in faces:
        n = (v[f[1]] - v[f[0]]).cross(v[f[2]] - v[f[0]])
        out.append(list(f) if n.dot(hits[f[0]][1]) > 0 else list(f)[::-1])
    p.emit(v, out, mat)


def grid(w, h, nx, ny, warp=lambda a, b: (a, b)):
    pts = [warp((i / nx - 0.5) * w, (j / ny - 0.5) * h) for j in range(ny + 1) for i in range(nx + 1)]
    return pts, [[j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i] for j in range(ny) for i in range(nx)]


def cuff(p, body, mat, a, b, t0, t1, off=0.004, seg=22):
    """Band round a sleeve."""
    ring = [[body.round(a, b, t, TAU * i / seg, off)[0] for i in range(seg)] for t in (t0, t0 + 0.006, t1 - 0.006, t1)]
    ax = (body.J[b] - body.J[a]).normalized()
    for r in (0, 3):                                   # turn the edges in
        c = body.J[a].lerp(body.J[b], t0 if r == 0 else t1)
        ring[r] = [q - ((q - c) - ax * (q - c).dot(ax)).normalized() * off * 1.4 for q in ring[r]]
    v = [q for r in ring for q in r]
    f = [[r * seg + i, r * seg + (i + 1) % seg, (r + 1) * seg + (i + 1) % seg, (r + 1) * seg + i] for r in range(3) for i in range(seg)]
    n = (v[f[seg][1]] - v[f[seg][0]]).cross(v[f[seg][2]] - v[f[seg][0]])
    if n.dot(v[f[seg][0]] - body.J[a].lerp(body.J[b], (t0 + t1) / 2)) < 0:
        f = [q[::-1] for q in f]
    p.emit(v, f, mat)


def necklace(p, body, mat, z0, drop, half, r, n=26):
    """Chain hanging over the chest. Returns its lowest spot."""
    pts = []
    for i in range(n + 1):
        t = 2 * i / n - 1
        q, nn = body.front(t * half, z0 - drop * (1 - abs(t) ** 2.4))
        pts.append(q + nn * (r + 0.0015))
    for i in range(n):                                 # links, turned a quarter each time
        a, b = pts[i], pts[i + 1]
        d = (b - a).normalized()
        s = d.cross(Vector((1, 0, 0) if i % 2 else (0.2, 0.7, 0.7))).normalized() * r
        p.tube(mat, [a - d * r * 0.5 + s, b + d * r * 0.5 + s, b + d * r * 0.5 - s, a - d * r * 0.5 - s], r * 0.42, 5, True)
    return body.front(0, z0 - drop)


def badge(p, spot, spin=0, stripe="red"):
    with seat(p, spot, spin, 0.004):
        p.box("white", (0, 0, 0), (0.052, 0.080, 0.003), 0.0008, 1)
        p.box(stripe, (0, 0.030, 0.0016), (0.052, 0.018, 0.0008), 0)
        p.box("navy", (-0.010, 0.002, 0.0016), (0.022, 0.028, 0.0008), 0)
        p.ball("skin", (-0.010, 0.004, 0.0014), 0.0065, 7, 4, 0.3)
        for i in range(3):
            p.box("dark", (0.0, -0.020 - 0.006 * i, 0.0016), (0.036 - 0.008 * i, 0.0022, 0.0006), 0)
        p.box("chrome", (0, 0.045, 0), (0.012, 0.014, 0.004), 0.001, 1)


def lanyard(p, body, zn, y, drop, mat):
    """Ribbon from both sides of the neck to a badge."""
    end = body.front(y, zn - drop)
    for s in (-1, 1):
        a = Vector((0.0, s * 0.075, zn - 0.055))
        line = []
        for i in range(12):
            t = i / 11
            q, n = body.front(mix(s * 0.074, y, t), mix(zn - 0.045, zn - drop + 0.045, t))
            line.append(q + n * 0.007)
        v = []
        for i, q in enumerate(line):
            d = (line[min(11, i + 1)] - line[max(0, i - 1)]).normalized()
            w = d.cross(Vector((1, 0, 0))).normalized() * 0.0055
            v += [q - w, q + w]
        f = [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(11)]
        if (v[1] - v[0]).cross(v[3] - v[0]).x < 0:
            f = [q[::-1] for q in f]
        p.emit(v, f, mat)
    return end


# -------------------------------------------------------------- earpieces
# How the partners hear their handler. Each is on the right ear, the one the camera sees during the call in the lift.

def ear(b):
    """The bowl of the right ear, level with its rim and facing the way the ear does. For seat: X forward, Y up, Z out."""
    x, z = b.J[HEAD].x + 0.0025, b.J[HEAD].z + 0.0195
    rear, front = (b.hit((x + d, -1, z), (0, 1, 0))[0] for d in (-0.012, 0.0115))
    d = front - rear
    return rear.lerp(front, 0.012 / 0.0235), Vector((d.y, -d.x, 0)).normalized()


def beside(b, x, z, off):
    """A point that far off whatever is outermost on their right. Below nought is underneath it."""
    q, n = b.hit((x, -1, z), (0, 1, 0))
    return q + n * off


def cord(p, mat, path, r, sides=5, hang=None, curl=0.0, turns=0, span=(0, 1), per=8):
    """Lead along a path, curly for the `span` of it given. Each ring of it moves as one, with what it lies on, or with
    what hang(how far along) says."""
    c = spline(path, 12)
    far = [0.0]
    for a, q in zip(c, c[1:]):
        far.append(far[-1] + (q - a).length)
    n = max(4, round(far[-1] / 0.004))
    ts = [i / n for i in range(n + 1)]
    if turns:
        ts = sorted([t for t in ts if not span[0] <= t <= span[1]] + [mix(*span, i / (turns * per)) for i in range(turns * per + 1)])
    mid, pts, up = [], [], None
    for t in ts:
        i = min(len(c) - 2, max(0, sum(f < t * far[-1] for f in far) - 1))
        d = (c[i + 1] - c[i]).normalized()
        q = c[i] + d * (t * far[-1] - far[i])
        up = up or d.orthogonal()
        up = (up - d * up.dot(d)).normalized()
        mid.append(q)
        u = (t - span[0]) / (span[1] - span[0])
        if turns and 0 <= u <= 1:
            a = TAU * turns * u
            q = q + (up * math.cos(a) + d.cross(up) * math.sin(a)) * curl * smooth(0, 0.08, u) * smooth(0, 0.08, 1 - u)
        pts.append(q)
    first = len(p.A)
    p.tube(mat, pts, r, sides)
    for i, q in enumerate(mid):
        p.A[first + i * sides:first + (i + 1) * sides] = [hang(ts[i]) if hang else q] * sides


# ---------------------------------------------------------------- players

def player_suit(p, b):
    """The Widower. Everything he wears is for her."""
    zn = b.J[NECK].z
    with seat(p, b.front(0.098, zn - 0.150), 20, 0.004):         # a rose, long dried
        for ring, (n, r, h, tilt) in enumerate(((5, 0.0175, 0.010, 52), (4, 0.0115, 0.014, 30), (3, 0.0065, 0.016, 14))):
            for i in range(n):
                with p.at((0, 0, 0.004), (0, 0, 360 * i / n + 40 * ring)):
                    p.sheet("velvet", lambda u, v: ((r * (0.35 + 0.65 * v) + 0.002 * math.sin(PI * u)), (u - 0.5) * 0.024 * (0.4 + math.sin(PI * min(1, v * 0.8 + 0.1))) * (r / 0.0175 * 0.6 + 0.4), h * v * math.cos(math.radians(tilt)) * 1.5 + 0.003 * math.cos((u - 0.5) * PI)), 4, 4, 0.0012)
        p.ball("velvet", (0, 0, 0.012), 0.0055, 7, 5)
        for a in (150, 215):
            with p.at((0, 0, 0.001), (0, 0, a)):
                p.sheet("green", lambda u, v: (0.030 * v + 0.004, (u - 0.5) * 0.016 * math.sin(PI * min(1, v * 0.9 + 0.08)), 0.003 * math.sin(PI * v)), 2, 4, 0.001)
        p.tube("green", [(0, -0.008, 0.002), (0.004, -0.030, 0.001), (0.002, -0.050, 0.001)], 0.0016, 5)
        p.tube("chrome", [(-0.012, -0.026, 0.005), (0.016, -0.034, 0.005)], 0.0008, 4)
        p.ball("stone", (-0.013, -0.026, 0.005), 0.0026, 7, 5)
    # Pocket square, white, with one corner that never washed out
    y0, z0 = 0.118, zn - 0.232
    for i, (dy, h, a) in enumerate(((-0.018, 0.034, -14), (0.004, 0.044, 2), (0.022, 0.032, 18))):
        with seat(p, b.front(y0 + dy, z0), a, 0.003 + 0.002 * i):
            p.sheet("white", lambda u, v: ((u - 0.5) * 0.030 * (1 - v), h * v, 0.0012 + 0.003 * math.sin(PI * v)), 3, 3, 0.0012)
            if i == 1:
                p.sheet("red", lambda u, v: ((u - 0.5) * 0.030 * 0.46 * (1 - v), h * (0.55 + 0.47 * v), 0.0022 + 0.003 * math.sin(PI * (0.55 + 0.45 * v))), 3, 3, 0.0008)
    # A plain grey ribbon, tied off
    cuff(p, b, "grey", L_ARM, L_FORE, 0.47, 0.545, 0.005)
    q, d = b.round(L_ARM, L_FORE, 0.508, -0.9, 0.004)
    with seat(p, (q, d), 0, 0.002):
        p.ball("grey", (0, 0, 0.002), 0.0085, 8, 5, 0.7)
        for a in (-22, 16):
            with p.at((0, 0, 0.002), (0, 0, a)):
                p.sheet("grey", lambda u, v: ((u - 0.5) * 0.014 + 0.003 * math.sin(v * 5), -0.050 * v, 0.003 * math.sin(v * 6)), 2, 6, 0.001)
    # Her watch, stopped at ten past four
    q, d = b.round(L_FORE, L_HAND, 0.95, -1.2, 0.002)
    cuff(p, b, "hide", L_FORE, L_HAND, 0.925, 0.985, 0.0035, 16)
    with seat(p, (q, d), 0, 0.002):
        p.lathe("gold", [(0, 0), (0.0165, 0), (0.0175, 0.003), (0.0160, 0.007), (0.0145, 0.007)], seg=18)
        p.lathe("white", [(0.0148, 0.0055), (0, 0.0058)], seg=18)
        for a, l in ((30, 0.011), (215, 0.0075)):
            with p.at((0, 0, 0.0065), (0, 0, a)):
                p.box("dark", (0, l / 2, 0), (0.0012, l, 0.0005), 0)
    # The kind of earpiece bodyguards wear: a black bud, and a pale curly tube down into his collar
    e, n = ear(b)
    with seat(p, (e, n)):
        p.lathe("rubber", [(0, -0.0085), (0.0040, -0.0080), (0.0066, -0.0030), (0.0074, 0.0005), (0.0074, 0.0030), (0.0066, 0.0042), (0, 0.0046)], seg=16)
        p.lathe("graphite", [(0.0054, 0.0040), (0.0054, 0.0052), (0.0046, 0.0056), (0.0030, 0.0056)], seg=16)
        p.ball("ledc", (0, 0, 0.0050), 0.0030, 10, 6, 0.6)
        p.cyl("rubber", (0.0042, 0.0062, 0.0020), 0.0024, 0.0070, 8, 0.0006, (-62, 0, -24))
    at = lambda x, y, z: e + Vector((x, y, z))
    path = [at(0.0050, -0.0042, 0.0085), at(0.0062, -0.0050, 0.0175), at(0.0035, -0.0068, 0.0265), at(-0.0030, -0.0050, 0.0315), at(-0.0100, -0.0020, 0.0290), at(-0.0160, 0.0008, 0.0195), at(-0.0182, 0.0022, 0.0070), at(-0.0176, 0.0050, -0.0060)]
    path += [beside(b, e.x + x, e.z + z, off) for x, z, off in ((-0.0170, -0.018, 0.0062), (-0.0180, -0.030, 0.0056), (-0.0195, -0.045, 0.0054), (-0.0215, -0.060, 0.0052), (-0.0225, -0.074, 0.0044), (-0.0235, -0.092, -0.0034), (-0.0240, -0.104, -0.0040))]
    cord(p, "white", path, 0.00125, 5, None, 0.0034, 13, (0.47, 0.86))


def player_red(p, b):
    """The Salesman. The jacket closes deals."""
    zn = b.J[NECK].z
    for s in (-1, 1):                                  # gold studs marching along the shoulders
        for i in range(6):
            for j in range(3):
                q = b.over(-0.030 + 0.028 * j - 0.004 * i, s * (0.100 + 0.019 * i))
                with seat(p, q, 0, 0.0005):
                    p.lathe("gold", [(0.0056, 0), (0.0030, 0.0045), (0, 0.0060)], seg=5)
    zc = zn - 0.200                                    # back patch
    place = lambda a, c: b.back(-a, zc + c)
    pts, faces = [], []
    for i in range(22):                                # sunburst
        a0, a1 = TAU * i / 22, TAU * (i + 0.5) / 22
        k = len(pts)
        for a, r in ((a0, 0.052), (a1, 0.052), (a1, 0.082), (a0, 0.082), (a1, 0.112), (a0, 0.112)):
            pts.append((r * math.cos(a), r * math.sin(a)))
        faces += [[k, k + 1, k + 2, k + 3], [k + 3, k + 2, k + 4, k + 5]]
    decal(p, "gold", pts, faces, place, 0.0030)
    pts, faces = grid(0.236, 0.068, 12, 3, lambda x, y: (x, y + 0.012 - 0.9 * x * x))
    decal(p, "dark", pts, faces, place, 0.0050)
    v, f = flat_text("SOLD", 0.078)
    decal(p, "white", [(x * 1.08, y + 0.012 - 0.9 * (x * 1.08) ** 2) for x, y in v], f, place, 0.0068)
    with seat(p, b.front(-0.112, zn - 0.185), 9, 0.003):          # HELLO, my name is
        p.slab("red", (0, 0, 0), (0.078, 0.052, 0.0012), 0.006, 0, 1, 2)
        p.slab("white", (0, -0.006, 0.0008), (0.070, 0.028, 0.0010), 0.002, 0, 1, 1)
        p.tube("dark", [(-0.024 + 0.006 * i, -0.006 + 0.007 * math.sin(i * 2.2) * (1 - i / 14), 0.0016) for i in range(9)], 0.0010, 4, smooth_n=2)
        for i in range(5):
            p.box("white", (-0.018 + 0.009 * i, 0.017, 0.0008), (0.005, 0.009, 0.0008), 0)
    low = necklace(p, b, "gold", zn - 0.055, 0.135, 0.062, 0.0036)
    with seat(p, low, 0, 0.004):
        p.lathe("gold", [(0, 0), (0.019, 0), (0.020, 0.0015), (0.019, 0.0035), (0.0165, 0.0030), (0, 0.0030)], (0, -0.018, 0), 20)
        v, f = flat_text("$", 0.032)
        p.emit([(x, y - 0.018, 0.0042) for x, y in v], f, "dark")
    for i, m in enumerate(("navy", "red", "chrome")):  # pens
        with seat(p, b.front(0.098 + 0.013 * i, zn - 0.262), 0, 0.004):
            p.tube(m, [(0, -0.010, 0.001), (0, 0.030, 0.001)], 0.0036, 6)
            p.box("chrome", (0, 0.016, 0.0050), (0.0022, 0.024, 0.0012), 0)
    with seat(p, b.flank(0.02, b.J[HIPS].z + 0.075, -1), 0, 0.004):  # pager, buzzing
        p.box("dark", (0, 0, 0.008), (0.062, 0.042, 0.018), 0.004, 2)
        p.box("ledg", (0, 0.010, 0.0175), (0.044, 0.012, 0.001), 0)
    # Gold in his ear too, hooked over the arm of his glasses, with a bar to talk into
    e, n = ear(b)
    with seat(p, (e, n)):
        p.lathe("dark", [(0, -0.0080), (0.0045, -0.0075), (0.0062, -0.0020), (0.0062, 0.0020)], seg=12)
        p.lathe("gold", [(0.0060, 0.0012), (0.0098, 0.0012), (0.0108, 0.0024), (0.0108, 0.0046), (0.0098, 0.0058), (0.0082, 0.0058), (0.0078, 0.0048)], seg=24)
        p.lathe("ledp", [(0.0079, 0.0049), (0.0070, 0.0056), (0.0058, 0.0056), (0.0052, 0.0049)], seg=24)
        p.lathe("gold", [(0.0053, 0.0048), (0.0040, 0.0066), (0, 0.0074)], seg=8)
        with p.at((0, 0, 0.0026), (0, -13, -33)):
            p.prism("gold", [(0.0095, -0.0036), (0.0430, -0.0024), (0.0445, 0), (0.0430, 0.0024), (0.0095, 0.0036)], -0.0014, 0.0016, 0.0009, 1)
            for i in range(3):
                p.box("dark", (0.0405 - 0.0026 * i, 0, 0.0017), (0.0012, 0.0030, 0.0004), 0)
        at = lambda x, y, z: p.stack[-1].inverted() @ (e + Vector((x, y, z)))
        path = [at(0.0062, -0.0018, 0.0080), at(0.0112, -0.0024, 0.0200), at(0.0105, -0.0034, 0.0310), at(0.0040, -0.0055, 0.0375), at(-0.0060, -0.0068, 0.0378), at(-0.0155, -0.0052, 0.0310), at(-0.0205, -0.0025, 0.0180), at(-0.0212, 0.0005, 0.0040), at(-0.0185, 0.0045, -0.0090), at(-0.0125, 0.0095, -0.0195)]
        p.tube("gold", path, lambda t: 0.0021 - 0.0008 * t, 8, smooth_n=3)


def player_coat(p, b):
    """The Collector. Keeps count."""
    zn = b.J[NECK].z
    # Tally marks down the right shoulder: three full gates and three more
    for g in range(4):
        n = 5 if g < 3 else 3
        c = -0.170 - 0.029 * g
        for i in range(n):
            slash = i == 4
            x = 0.0 if slash else 0.021 - 0.014 * i
            pts, faces = grid(0.0046, 0.026 if not slash else 0.030, 1, 3)
            turn_ = (lambda a, e: (a, e)) if not slash else (lambda a, e: (a * 0.4 + e * 1.9, a + e * 0.45))

            def place(a, e, x=x, c=c, turn_=turn_):
                dx, dy = turn_(a, e)
                return b.over(x + dx - 0.006, c + dy)
            decal(p, "white", [(a, e) for a, e in pts], faces, place, 0.0030)
    # Strap from the right shoulder to the left hip, front and back, strung with tokens
    ys = -0.140                                        # where it crosses the shoulder, clear of the tall collar
    top = b.over(-0.01, ys)[0]
    zh = b.J[HIPS].z + 0.075
    line = []
    for i in range(23):
        t = i / 22
        line.append(b.front(mix(ys, 0.135, t), mix(top.z - 0.035, zh, t)))
    rear = []
    for i in range(23):
        t = i / 22
        rear.append(b.back(mix(ys, 0.135, t), mix(top.z - 0.035, zh, t)))
    over = [b.over(x, ys) for x in (-0.045, -0.022, 0.0, 0.022, 0.045)]
    a0, a1 = (math.atan2(e[0].y, e[0].x) for e in (line[-1], rear[-1]))
    around = [b.side(mix(a0, a1, i / 9), zh) for i in range(10)]
    whole = rear[::-1] + over + line                   # one piece, up the back, over and down the front
    for run in (whole, around):
        v, f, norm = taut(b, run, 0.019, 0.006)
        if (v[f[0][1]] - v[f[0][0]]).cross(v[f[0][2]] - v[f[0][0]]).dot(norm[0]) < 0:
            f = [q[::-1] for q in f]
        p.emit(v, f, "leather")
        if run is whole:                               # what is strung on it sits on the strap, not on the coat
            line = [(v[len(run) + i] - norm[i] * 0.006, norm[i]) for i in range(len(run) - len(line), len(run))]
    for i in range(3, 20, 3):                          # one token for each debtor
        with seat(p, line[i], 0, 0.0105):
            m = ("brass", "chrome", "gold")[i % 3]
            p.lathe(m, [(0, 0), (0.0145, 0), (0.0150, 0.0014), (0.0140, 0.0030), (0.0125, 0.0024), (0, 0.0024)], seg=16)
            p.lathe("dark", [(0.0042, 0.0026), (0, 0.0026)], seg=8)
    with seat(p, line[1], 0, 0.0095):
        p.box("brass", (0, 0, 0.001), (0.050, 0.030, 0.003), 0.001, 1)
        p.box("dark", (0, 0, 0.0022), (0.036, 0.018, 0.002), 0)
    # The ledger, on his left hip, brass corners and a clasp
    with seat(p, rest(b, b.flank(0.030, b.J[HIPS].z + 0.02, 1), (-0.055, -0.105), (0.055, 0.045)), -8, 0.002):
        p.box("leather", (0, -0.030, 0.018), (0.110, 0.150, 0.036), 0.004, 2)
        p.box("paper", (0.006, -0.030, 0.018), (0.104, 0.144, 0.026), 0)
        for x in (-1, 1):
            for y in (-1, 1):
                p.box("brass", (x * 0.047, -0.030 + y * 0.067, 0.018), (0.020, 0.020, 0.0385), 0.002, 1)
        p.box("brass", (0.052, -0.030, 0.018), (0.012, 0.022, 0.041), 0.002, 1)
        p.tube("chrome", [(0.0, 0.048, 0.016), (0.012, 0.075, 0.010), (0.004, 0.100, 0.004)], 0.0024, 5, smooth_n=3)
    # Keys to other people's houses
    with seat(p, b.flank(0.045, b.J[HIPS].z + 0.050, -1), 0, 0.010):
        p.tube("chrome", [(0.020 * math.cos(a), 0.020 * math.sin(a), 0) for a in [TAU * i / 14 for i in range(14)]], 0.0018, 5, True)
        for i, m in enumerate(("brass", "chrome", "brass", "gold", "chrome")):
            with p.at((0, 0, 0.002 + 0.0022 * i), (0, 0, -34 + 17 * i)):
                p.lathe(m, [(0.0095, 0), (0.0095, 0.002), (0.0045, 0.002)], (0, -0.028, 0), 10)
                p.box(m, (0, -0.054, 0.001), (0.0040, 0.036, 0.002), 0)
                p.box(m, (0.004, -0.066, 0.001), (0.006, 0.010, 0.002), 0)
    # Army surplus on his ear, wired into his throat
    e, n = ear(b)
    plate = lambda w, h, c: [(w - c, -h), (w, -h + c), (w, h - c * 1.6), (w - c * 1.6, h), (-w + c, h), (-w, h - c), (-w, -h + c * 1.6), (-w + c * 1.6, -h)]
    with seat(p, (e, n)):
        with p.at((-0.0010, 0.0030, 0)):
            p.prism("rubber", plate(0.0150, 0.0195, 0.005), -0.0030, 0.0040, 0.0015, 1)
            p.prism("graphite", plate(0.0165, 0.0210, 0.006), 0.0035, 0.0100, 0.0014, 1)
            p.prism("steel", plate(0.0118, 0.0160, 0.005), 0.0098, 0.0122, 0.0008, 1)
            p.box("dark", (0, 0.0060, 0.0122), (0.0170, 0.0062, 0.0008), 0)
            p.box("ledp", (0, 0.0060, 0.0126), (0.0145, 0.0036, 0.0012), 0)
            for i in range(3):
                p.box("dark", (0, -0.0030 - 0.0036 * i, 0.0122), (0.0130, 0.0016, 0.0008), 0)
            for x in (-1, 1):
                for y in (-1, 1):
                    p.lathe("chrome", [(0.0017, 0), (0.0013, 0.0011), (0, 0.0011)], (x * 0.0132, y * 0.0136, 0.0098), 6)
            p.cyl("graphite", (-0.0095, 0.0235, 0.0068), 0.0028, 0.0070, 8, 0.0006, (-90, 0, 0))
            p.tube("rubber", [(-0.0095, 0.0260, 0.0068), (-0.0110, 0.0460, 0.0068)], 0.0015, 6)
        p.cyl("chrome", (0.0135, -0.0105, 0.0085), 0.0050, 0.0080, 12, 0.0010)
        p.cyl("rubber", (-0.0010, -0.0190, 0.0066), 0.0030, 0.0060, 8, 0.0008, (90, 0, 0))
        boom = [e + n * 0.0110 + Vector((0.0120, 0.0054, -0.0105))] + [beside(b, e.x + x, e.z + z, off) for x, z, off in ((0.026, -0.018, 0.0100), (0.040, -0.026, 0.0085), (0.054, -0.031, 0.0085))]
        boom = [p.stack[-1].inverted() @ q for q in boom]
        p.tube("steel", boom, 0.0019, 6, smooth_n=3)
        d = (boom[-1] - boom[-2]).normalized()
        p.tube("rubber", [boom[-1] + d * k for k in (-0.004, -0.002, 0.006, 0.008)], lambda t: 0.0028 if t in (0, 1) else 0.0044, 8)
    at = lambda x, y, z: e + Vector((x, y, z))
    path = [e + n * 0.0066 + Vector((-0.0008, 0, -0.0200)), at(0.0030, -0.0050, -0.0300), at(0.0085, 0.0020, -0.0440), at(0.0140, 0.0110, -0.0590), at(0.0185, 0.0205, -0.0760), at(0.0205, 0.0265, -0.0900)]
    cord(p, "rubber", path, 0.0017, 6)


def player_bull(p, b):
    """The Broker. Bought at the top, still says it's going up."""
    zn = b.J[NECK].z
    zc = zn - 0.180
    place = lambda a, c: b.back(-a, zc + c)
    bars = [(-0.095, -0.062, -0.030, 1), (-0.068, -0.040, -0.052, 0), (-0.041, -0.050, -0.006, 1), (-0.014, -0.010, 0.014, 1), (0.013, 0.010, -0.014, 0), (0.040, -0.012, 0.046, 1)]
    for x, a, c, up in bars:
        lo, hi = min(a, c), max(a, c)
        m = "white" if up else "dark"
        for w, z0, z1 in ((0.018, lo, hi), (0.004, lo - 0.014, hi + 0.014)):
            pts, faces = grid(w, z1 - z0, 2, 4)
            decal(p, m, [(x + u, (z0 + z1) / 2 + v) for u, v in pts], faces, place, 0.0034)
    zig = [(-0.112, -0.074), (-0.060, -0.020), (-0.030, -0.040), (0.022, 0.036), (0.040, 0.018), (0.088, 0.078)]
    for (x0, z0), (x1, z1) in zip(zig, zig[1:]):
        d = Vector((x1 - x0, z1 - z0)).normalized()
        w = Vector((-d.y, d.x)) * 0.0065
        pts = []
        for i in range(5):
            q = Vector((mix(x0, x1, i / 4), mix(z0, z1, i / 4)))
            if i in (0, 4):
                q += d * (0.003 if i else -0.003)
            pts += [tuple(q - w), tuple(q + w)]
        decal(p, "gold", pts, [[2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(4)], place, 0.0058)
    decal(p, "gold", [(0.118, 0.112), (0.070, 0.090), (0.104, 0.058), (0.094, 0.084)], [[0, 1, 3], [0, 3, 2]], place, 0.0062)
    low = necklace(p, b, "gold", zn - 0.060, 0.150, 0.066, 0.0050, 24)
    with seat(p, low, 0, 0.006):                       # a gold bar on a chain
        p.box("gold", (0, -0.028, 0.004), (0.024, 0.050, 0.010), 0.002, 1, top=(0.84, 0.92))
        p.box("dark", (0, -0.028, 0.0092), (0.012, 0.030, 0.0006), 0)
    for i in range(3):                                 # ticker tape out of the pocket
        q = b.front(0.120 + 0.014 * i, zn - 0.265)
        with seat(p, q, 10 - 12 * i, 0.004 + 0.002 * i):
            L = 0.17 + 0.05 * i
            p.sheet("paper", lambda u, v: ((u - 0.5) * 0.012 + 0.010 * math.sin(v * 7 + i), 0.020 - L * v, 0.004 + 0.012 * abs(math.sin(v * 8 + i))), 1, 18, 0.0008)
    # His own ears are under the mask, so he is tagged like the rest of the herd: line 5, on a curly phone cord.
    # The mask hangs from the head joint alone (_push in scripts/figure.gd), so this does too.
    at = lambda x, y, z: b.J[HEAD] + Vector((x, y, z))
    first = len(p.A)
    with seat(p, (at(0.0040, -0.1500, 0.0720), Vector((0.95, -0.31, 0)))):
        p.prism("mustard", [(-0.0145, -0.0440), (0.0145, -0.0440), (0.0160, -0.0425), (0.0160, -0.0185), (0.0062, -0.0110), (0.0062, 0.0060), (-0.0062, 0.0060), (-0.0062, -0.0110), (-0.0160, -0.0185), (-0.0160, -0.0425)], 0, 0.0020, 0.0006, 1)
        v, f = flat_text("5", 0.034)
        p.emit([(x, y - 0.0305, 0.0023) for x, y in v], f, "dark")
        p.lathe("rubber", [(0, -0.0040), (0.0100, -0.0040), (0.0108, 0.0010), (0.0100, 0.0050), (0.0078, 0.0062)], seg=18)
        p.lathe("ledc", [(0.0079, 0.0061), (0.0072, 0.0070), (0.0058, 0.0070), (0.0052, 0.0061)], seg=20)
        p.lathe("chrome", [(0.0053, 0.0060), (0.0040, 0.0078), (0, 0.0084)], seg=12)
    p.cyl("rubber", at(-0.0230, -0.1460, 0.0705), 0.0055, 0.0100, 10, 0.0012, (0, 90, 0))
    p.A[first:] = [{HEAD: 1.0}] * (len(p.A) - first)

    def hang(t):                                       # the neck turns half as far as the head, so the cord swings round the mask
        k = smooth(0.2, 1.0, t)
        return {HEAD: 1 - k, NECK: k}
    path = [at(*q) for q in ((-0.0260, -0.1460, 0.0690), (-0.0300, -0.1450, 0.0560), (-0.0290, -0.1370, 0.0350), (-0.0220, -0.1230, 0.0), (-0.0130, -0.1130, -0.0350), (-0.0080, -0.1060, -0.0650), (-0.0065, -0.1010, -0.0850), (-0.0070, -0.0985, -0.1010))]
    cord(p, "pink", path, 0.0014, 5, hang, 0.0044, 17, (0.12, 0.90))


# --------------------------------------------------------- everybody else

def guard_a(p, b):
    zn = b.J[NECK].z
    badge(p, b.front(-0.105, zn - 0.205), 4)
    with seat(p, b.front(0.115, zn - 0.085), -12, 0.006):         # shoulder radio
        p.box("dark", (0, 0, 0.012), (0.044, 0.066, 0.022), 0.005, 2)
        for i in range(4):
            p.box("graphite", (0, 0.016 - 0.007 * i, 0.0235), (0.030, 0.003, 0.0015), 0)
        p.box("ledr", (0.014, 0.027, 0.0235), (0.005, 0.004, 0.001), 0)
        p.tube("dark", [(0.007 * math.cos(i * 1.7) + 0.0005 * i, -0.035 - 0.0050 * i, 0.010 + 0.007 * math.sin(i * 1.7)) for i in range(26)], 0.0018, 4)


def guard_b(p, b):
    zn = b.J[NECK].z
    badge(p, b.front(-0.110, zn - 0.215), -5, "navy")
    for i, a in enumerate((-16, 4, 20)):
        with seat(p, b.front(0.108 + 0.016 * i, zn - 0.225), a, 0.003 + 0.002 * i):
            p.sheet("mustard", lambda u, v: ((u - 0.5) * 0.030 * (1 - v), 0.038 * v, 0.001 + 0.003 * math.sin(PI * v)), 3, 3, 0.0012)
    cuff(p, b, "gold", L_FORE, L_HAND, 0.93, 0.985, 0.004, 18)
    q, d = b.round(L_FORE, L_HAND, 0.955, -1.2, 0.002)
    with seat(p, (q, d), 0, 0.002):
        p.lathe("gold", [(0, 0), (0.0195, 0), (0.0200, 0.005), (0.0165, 0.009), (0.0155, 0.008)], seg=16)
        p.lathe("navy", [(0.0158, 0.0070), (0, 0.0072)], seg=16)


def guard_c(p, b):
    """Headphones round his neck. The rounds are long."""
    n = b.J[NECK]
    c = Vector((n.x - 0.012, 0, n.z - 0.030))
    p.anchor = b.back(0, n.z - 0.03)[0]
    ring = []
    for i in range(15):
        a = math.radians(mix(52, 308, i / 14))
        ring.append(c + Vector((0.098 * math.cos(a), 0.100 * math.sin(a), 0.012 + 0.022 * math.cos(a) * -1)))
    p.tube("dark", ring, 0.0065, 7)
    for s in (1, -1):
        q = ring[0] if s > 0 else ring[-1]
        with p.at(q, (0, 62, s * 40)):
            p.cyl("red", (0, 0, 0.006), 0.033, 0.018, 18, 0.004)
            p.cyl("dark", (0, 0, -0.010), 0.034, 0.018, 18, 0.007)
            p.cyl("chrome", (0, 0, 0.0155), 0.016, 0.002, 14, 0.0005)
    p.anchor = None
    badge(p, b.front(-0.100, n.z - 0.215), 6, "green")


def guard_d(p, b):
    zn = b.J[NECK].z
    end = lanyard(p, b, zn, 0.0, 0.265, "red")
    badge(p, end, -4)
    with seat(p, b.flank(0.02, b.J[HIPS].z + 0.085, 1), 0, 0.004):
        p.box("dark", (0, 0, 0.012), (0.050, 0.100, 0.026), 0.006, 2)
        p.tube("dark", [(0.014, 0.048, 0.012), (0.014, 0.105, 0.012)], 0.004, 6)
        p.box("ledg", (-0.010, 0.036, 0.0255), (0.012, 0.004, 0.001), 0)


def guard_e(p, b):
    """Two years to his pension, with a flask."""
    zn = b.J[NECK].z
    badge(p, b.front(-0.110, zn - 0.215), 3, "mustard")
    with seat(p, b.flank(0.0, b.J[HIPS].z + 0.05, 1), 0, 0.004):
        with p.at((0, -0.02, 0.038), (-90, 0, 0)):
            p.lathe("green", [(0, -0.075), (0.034, -0.075), (0.036, -0.070), (0.036, 0.055), (0.026, 0.070)], seg=14)
            p.lathe("chrome", [(0.028, 0.066), (0.030, 0.070), (0.029, 0.105), (0, 0.108)], seg=14)
        p.tube("hide", [(-0.037, -0.02, 0.038), (-0.026, -0.02, 0.066), (0, -0.02, 0.076), (0.026, -0.02, 0.066), (0.037, -0.02, 0.038), (0.024, -0.02, 0.004), (-0.024, -0.02, 0.004)], 0.004, 5, True)


def heavy(p, b):
    """Stencilled, taped, and loaded for something much bigger than you."""
    zn = b.J[NECK].z
    zc = zn - 0.262
    v, f = flat_text("SECURITY", 0.050)
    decal(p, "white", v, f, lambda a, c: b.back(-a, zc + c), 0.0045)
    pts, faces = grid(0.215, 0.007, 12, 1)
    for dz in (0.034, -0.034):
        decal(p, "white", [(x, y + dz) for x, y in pts], faces, lambda a, c: b.back(-a, zc + c), 0.0045)
    for i in range(9):                                 # shells across the chest
        t = i / 8
        with seat(p, b.front(mix(-0.125, 0.115, t), mix(zn - 0.140, zn - 0.265, t)), -28, 0.004):
            p.cyl("red", (0, 0.010, 0.010), 0.0098, 0.044, 10, 0.001, (90, 0, 0))
            p.cyl("brass", (0, -0.018, 0.010), 0.0104, 0.014, 10, 0.001, (90, 0, 0))
            p.box("dark", (0, 0.004, 0.011), (0.026, 0.016, 0.022), 0.005, 1)


def cords(p, b, mat, s=-1):
    """Dress cords looped from the shoulder to the chest."""
    zn = b.J[NECK].z
    for k, sag in enumerate((0.030, 0.058, 0.086)):
        pts = []
        for i in range(15):
            t = i / 14
            y = mix(s * 0.150, s * 0.052, t)
            z = mix(zn - 0.105, zn - 0.170, t) - sag * math.sin(PI * t)
            q, n = b.front(y, z)
            pts.append(q + n * (0.006 + 0.002 * k))
        p.tube(mat, pts, 0.0036, 6)
    with seat(p, b.over(0.0, s * 0.155), 0, 0.004):
        p.slab(mat, (0, 0, 0.002), (0.085, 0.052, 0.004), 0.012, 0.001, 1, 3)
        p.ball("dark", (0, 0, 0.005), 0.007, 8, 5)


def elite_a(p, b):
    """Private guard to the board: gold cords and a very old medal."""
    cords(p, b, "gold")
    zn = b.J[NECK].z
    with seat(p, b.front(0.110, zn - 0.185), 0, 0.004):
        p.box("navy", (0, 0.016, 0.001), (0.024, 0.026, 0.002), 0)
        p.box("white", (0, 0.016, 0.0022), (0.006, 0.026, 0.001), 0)
        for a in range(5):
            with p.at((0, -0.012, 0.002), (0, 0, 72 * a)):
                p.box("gold", (0, 0.0075, 0), (0.0085, 0.015, 0.003), 0.001, 1, top=(1, 1))
        p.ball("red", (0, -0.012, 0.004), 0.0045, 8, 5)


def elite_b(p, b):
    cords(p, b, "gold", 1)
    zn = b.J[NECK].z
    with seat(p, b.front(-0.085, zn - 0.150), 0, 0.004):          # orchid
        for a in range(5):
            with p.at((0, 0, 0.003), (0, 0, 72 * a)):
                p.sheet("white", lambda u, v: (0.024 * v + 0.002, (u - 0.5) * 0.020 * math.sin(PI * min(1, v * 0.86 + 0.12)), 0.005 * math.sin(PI * v)), 3, 4, 0.001)
        p.ball("pink", (0, 0, 0.007), 0.006, 8, 5)


def scarf(p, b, mat, hem):
    """Silk evening scarf, loose round the neck with both ends down the chest."""
    zn = b.J[NECK].z
    for s in (-1, 1):
        run = [[b.back(s * y, zn - 0.045 + 0.030 * u) for u in (-1, -0.5, 0, 0.5, 1)] for y in (0.0, 0.03, 0.055)]
        run += [[b.over(x, s * (0.096 - 0.030 * u)) for u in (-1, -0.5, 0, 0.5, 1)] for x in (-0.035, -0.012, 0.012, 0.035)]
        run += [[b.front(s * (mix(0.096, 0.080, t) - 0.032 * u), mix(zn - 0.085, zn - 0.385, t)) for u in (-1, -0.5, 0, 0.5, 1)] for t in [i / 13 for i in range(14)]]
        g = [[q + n * 0.011 for q, n in r] for r in run]
        for _ in range(3):                             # ease it over the creases, never into them
            h = [[q.copy() for q in r] for r in g]
            for i in range(1, len(g) - 1):
                for k in range(5):
                    m = (h[i - 1][k] + h[i + 1][k]) / 2
                    n = run[i][k][1]
                    g[i][k] = h[i][k] + (m - h[i][k]) * 0.5 + n * max(0.0, (h[i][k] - m).dot(n)) * 0.5
        v = [q for r in g for q in r]
        f = [[5 * i + k, 5 * i + k + 1, 5 * i + k + 6, 5 * i + k + 5] for i in range(len(run) - 1) for k in range(4)]
        if (v[1] - v[0]).cross(v[6] - v[0]).dot(run[0][0][1]) < 0:
            f = [q[::-1] for q in f]
        p.emit(v, f, mat)
        end = len(run) - 1
        for k in range(9):                             # fringe
            q = v[5 * end].lerp(v[5 * end + 4], k / 8)
            p.tube(hem, [q, q + Vector((0.002, 0, -0.024))], 0.0016, 4)


def target_a(p, b):
    """Dressed for the opera he was going to miss anyway."""
    scarf(p, b, "navy", "gold")


def target_b(p, b):
    scarf(p, b, "velvet", "gold")
    zn = b.J[NECK].z
    pts = []
    for i in range(17):                                # watch chain across the stomach
        t = i / 16
        q, n = b.front(mix(-0.085, 0.085, t), b.J[SPINE].z + 0.035 - 0.035 * math.sin(PI * t))
        pts.append(q + n * 0.004)
    p.tube("gold", pts, 0.0026, 5)


PEOPLE = [player_suit, player_red, player_coat, player_bull, guard_a, guard_b, guard_c, guard_d, guard_e, heavy, elite_a, elite_b, target_a, target_b]


def main():
    clear()
    items = []
    for make in PEOPLE:
        p, b = Prop(make.__name__, False), Body(make.__name__)
        make(p, b)
        items.append((p.finish(45), b, p.A))
    write_worn(os.path.join(ROOT, "models", "worn.bin"), items)
    if "-blend" in sys.argv:
        for i, (ob, b, _) in enumerate(items):       
            ob.location = (0, i * -1.2, 0)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "tools", "blender", "trinkets.blend"), compress=True)


main()
