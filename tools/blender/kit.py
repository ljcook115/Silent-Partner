"""Modelling kit shared by furniture.py, guns.py and trinkets.py.

A Prop is built from parts (rounded boxes, turned shapes, tubes, cushions, sheets). Each part names a
finish. Finishes are listed once, in scripts/props.gd, and read from there.
Blender's X is forward, Y left, Z up. The game's X is forward, Y up, Z right, so export swaps them.
"""
import math
import os
import random
import re
import struct
import sys
import time
from contextlib import contextmanager

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PI = math.pi
TAU = math.tau


def finishes():
    """Finish names in order, with their colours, from scripts/props.gd."""
    text = open(os.path.join(ROOT, "scripts", "props.gd"), encoding="utf-8").read()
    block = text[text.index("const FINISH"):]
    block = block[:block.index("\n}")]
    return re.findall(r'"(\w+)":\s*\["([0-9a-fA-F]{6})",\s*([\d.]+),\s*([\d.]+)', block)


def mix(a, b, t):
    return a + (b - a) * t


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def rounded_rect(hx, hy, r, n=4):
    """Corner-rounded rectangle, anticlockwise."""
    r = min(r, hx - 1e-4, hy - 1e-4)
    out = []
    for cx, cy, a0 in ((hx - r, hy - r, 0), (-hx + r, hy - r, 90), (-hx + r, -hy + r, 180), (hx - r, -hy + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def soften(u, v, r):
    """Moves a point of the unit square so the square's corners are rounded by `r` (0..0.5)."""
    x, y = 2 * u - 1, 2 * v - 1
    r *= 2
    a, b = (abs(x) - 1 + r) / r, (abs(y) - 1 + r) / r
    if a > 0 and b > 0:
        a, b = a * math.sqrt(1 - b * b / 2), b * math.sqrt(1 - a * a / 2)
        x, y = math.copysign(1 - r + a * r, x), math.copysign(1 - r + b * r, y)
    return (x + 1) / 2, (y + 1) / 2


def spline(pts, n):
    """Points along a Catmull-Rom curve through `pts`."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    return out


class Prop:
    all = []

    def __init__(self, name, ground=True):
        self.name = name
        self.ground = ground
        self.V, self.F, self.M, self.U = [], [], [], []
        self.mats = []
        self.A = []                 # what each vertex hangs from, for things people wear
        self.anchor = None
        self.stack = [Matrix()]
        self.rng = random.Random(name)
        Prop.all.append(self)

    # ------------------------------------------------------------ placing

    @contextmanager
    def at(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        s = (scale,) * 3 if isinstance(scale, (int, float)) else scale
        m = Matrix.Translation(loc) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal((*s, 1))
        self.stack.append(self.stack[-1] @ m)
        yield self
        self.stack.pop()

    def emit(self, verts, faces, mat, uvs=None, grain="x", move=None):
        """Adds geometry. Without `uvs`, each face is mapped flat in metres with U along `grain`."""
        m = self.stack[-1] @ (move or Matrix())
        flip = m.determinant() < 0
        if mat not in self.mats:
            self.mats.append(mat)
        mi = self.mats.index(mat)
        base = len(self.V)
        g = "xyz".index(grain)
        ox, oy = self.rng.uniform(0, 6), self.rng.uniform(0, 6)
        verts = [Vector(v) for v in verts]
        self.V.extend(m @ v for v in verts)
        self.A.extend([self.anchor] * len(verts))
        for k, f in enumerate(faces):
            if uvs:
                uv = uvs[k]
            else:
                n = Vector((0, 0, 0))
                p = [verts[i] for i in f]
                for i in range(len(p)):
                    a, b = p[i], p[(i + 1) % len(p)]
                    n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
                ax = max(range(3), key=lambda i: abs(n[i]))
                rest = [i for i in range(3) if i != ax]
                if g in rest and rest[0] != g:
                    rest.reverse()
                uv = [(q[rest[0]] + ox, q[rest[1]] + oy) for q in p]
            idx = [base + i for i in f]
            if flip:
                idx.reverse()
                uv = uv[::-1]
            self.F.append(idx)
            self.M.append(mi)
            self.U.append(uv)

    def bm(self, bm, mat, grain="x", move=None):
        bm.verts.index_update()
        self.emit([v.co.copy() for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], mat, None, grain, move)
        bm.free()

    # ------------------------------------------------------------- shapes

    def box(self, mat, c, s, b=0.004, seg=2, rot=(0, 0, 0), grain="x", top=(1, 1), open_bottom=False):
        """Rounded box, centre `c`, size `s`. `top` narrows the upper end."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            k = top if v.co.z > 0 else (1, 1)
            v.co = Vector((v.co.x * s[0] * k[0], v.co.y * s[1] * k[1], v.co.z * s[2]))
        if open_bottom:
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9], context="FACES_ONLY")
        if b > 0:
            b = min(b, min(s) * 0.45)
            bmesh.ops.bevel(bm, geom=[e for e in bm.edges if len(e.link_faces) == 2], offset=b, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
        self.bm(bm, mat, grain, Matrix.Translation(c) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())

    def prism(self, mat, pts, z0, z1, b=0.004, seg=2, grain="x", move=None):
        """Upright extrusion of a flat outline."""
        n = len(pts)
        bm = bmesh.new()
        lo = [bm.verts.new((x, y, z0)) for x, y in pts]
        hi = [bm.verts.new((x, y, z1)) for x, y in pts]
        bm.faces.new(lo[::-1])
        bm.faces.new(hi)
        for i in range(n):
            bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
        bm.normal_update()
        if b > 0:
            rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
            bmesh.ops.bevel(bm, geom=rim, offset=min(b, abs(z1 - z0) * 0.45), segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
        self.bm(bm, mat, grain, move)

    def side(self, mat, pts, w, b=0.002, seg=2, y=0.0):
        """Outline drawn from the side as (x, z), `w` thick."""
        area = sum(a[0] * c[1] - c[0] * a[1] for a, c in zip(pts, pts[1:] + pts[:1]))
        self.prism(mat, pts if area > 0 else pts[::-1], -w / 2, w / 2, b, seg, "x", Matrix.Translation((0, y, 0)) @ Matrix.Rotation(PI / 2, 4, "X"))

    def slab(self, mat, c, s, r=0.05, b=0.005, seg=2, n=4, grain="x"):
        """Board with rounded corners in plan."""
        self.prism(mat, [(x + c[0], y + c[1]) for x, y in rounded_rect(s[0] / 2, s[1] / 2, r, n)], c[2] - s[2] / 2, c[2] + s[2] / 2, b, seg, grain)

    def lathe(self, mat, profile, c=(0, 0, 0), seg=20, rot=(0, 0, 0), wob=None, sweep=TAU):
        """Turned shape from (radius, height) pairs, bottom to top."""
        verts, faces, uvs = [], [], []
        full = abs(sweep - TAU) < 1e-6
        cols = seg if full else seg + 1
        big = max(r for r, _ in profile)
        rows = []
        length = [0.0]
        for i in range(1, len(profile)):
            length.append(length[-1] + math.dist(profile[i], profile[i - 1]))
        for r, z in profile:
            if r < 1e-6:
                rows.append([len(verts)] * (cols + 1))
                verts.append((0, 0, z))
                continue
            row = []
            for i in range(cols):
                a = sweep * i / seg
                k = r * (wob(a, z) if wob else 1)
                row.append(len(verts))
                verts.append((k * math.cos(a), k * math.sin(a), z))
            rows.append(row + [row[0]])
        for j in range(len(rows) - 1):
            for i in range(seg):
                f = [rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i]]
                u = [(sweep * q / seg * big, length[w]) for q, w in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                keep = [k for k in range(4) if f[k] not in f[:k]]
                if len(keep) > 2:
                    faces.append([f[k] for k in keep])
                    uvs.append([u[k] for k in keep])
        self.emit(verts, faces, mat, uvs, move=Matrix.Translation(c) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4())

    def cyl(self, mat, c, r, h, seg=16, b=0.003, rot=(0, 0, 0), r2=None):
        """Cylinder standing on z, centred on `c`, with softened rims."""
        r2 = r if r2 is None else r2
        b = min(b, h * 0.45, r * 0.6, r2 * 0.6)
        self.lathe(mat, [(0, -h / 2), (r - b, -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (r2 - b, h / 2), (0, h / 2)], c, seg, rot)

    def ball(self, mat, c, r, seg=12, rings=7, squash=1.0, rot=(0, 0, 0)):
        self.lathe(mat, [(r * math.sin(PI * i / rings), -r * squash * math.cos(PI * i / rings)) for i in range(rings + 1)], c, seg, rot)

    def tube(self, mat, pts, r, sides=8, closed=False, smooth_n=0, cap=True):
        """Pipe along a path. `r` is a radius, or a function of 0..1 along it."""
        p = spline(pts, smooth_n) if smooth_n else [Vector(q) for q in pts]
        n = len(p)
        rad = r if callable(r) else (lambda t: r)
        verts, faces, uvs = [], [], []
        up = None
        along = 0.0
        ls = []
        for i in range(n):
            a = p[i - 1] if i or closed else p[i]
            b = p[(i + 1) % n] if i < n - 1 or closed else p[i]
            d = (b - a).normalized()
            if up is None:
                up = d.cross(Vector((0.13, 0.31, 0.94)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
            up = (up - d * up.dot(d)).normalized()
            side = d.cross(up)
            if i:
                along += (p[i] - p[i - 1]).length
            ls.append(along)
            k = rad(i / (n - 1))
            for s in range(sides):
                an = TAU * s / sides
                verts.append(p[i] + (up * math.cos(an) + side * math.sin(an)) * k)
        big = rad(0.5) * TAU
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            turn = 0
            if closed and j == 0:       # line the ends up where the path closes
                turn = min(range(sides), key=lambda q: (verts[(n - 1) * sides] - verts[q]).length)
            for s in range(sides):
                t = (s + 1) % sides
                faces.append([i * sides + s, i * sides + t, j * sides + (t + turn) % sides, j * sides + (s + turn) % sides])
                l0, l1 = ls[i], ls[j] if j else along + 0.05
                uvs.append([(l0, big * s / sides), (l0, big * (s + 1) / sides), (l1, big * (s + 1) / sides), (l1, big * s / sides)])
        if cap and not closed:
            faces.append(list(range(sides))[::-1])
            uvs.append([(0, 0)] * sides)
            faces.append([(n - 1) * sides + s for s in range(sides)])
            uvs.append([(0, 0)] * sides)
        self.emit(verts, faces, mat, uvs)

    def sheet(self, mat, f, nu, nv, thick=0.0, uv=None):
        """Surface from f(u, v), both 0..1. With `thick` it gets a back and edges."""
        verts = [Vector(f(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]
        us, vs = [0.0], [0.0]
        mj, mi = nv // 2, nu // 2
        for i in range(nu):
            us.append(us[-1] + (verts[mj * (nu + 1) + i + 1] - verts[mj * (nu + 1) + i]).length)
        for j in range(nv):
            vs.append(vs[-1] + (verts[(j + 1) * (nu + 1) + mi] - verts[j * (nu + 1) + mi]).length)
        q = lambda i, j: (i / nu, j / nv) if uv == "unit" else (us[i], vs[j])
        faces, uvs = [], []
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i
                faces.append([a, a + 1, a + nu + 2, a + nu + 1])
                uvs.append([q(i, j), q(i + 1, j), q(i + 1, j + 1), q(i, j + 1)])
        if thick:
            bm = bmesh.new()
            vs2 = [bm.verts.new(v) for v in verts]
            for fc in faces:
                bm.faces.new([vs2[i] for i in fc])
            bm.normal_update()
            nrm = [v.normal.copy() for v in vs2]
            bm.free()
            o = len(verts)
            verts += [verts[i] - nrm[i] * thick for i in range(o)]
            for k in range(len(faces)):
                faces.append([i + o for i in faces[k][::-1]])
                uvs.append(uvs[k][::-1])
            rim = [i for i in range(nu + 1)] + [j * (nu + 1) + nu for j in range(1, nv + 1)] + [nv * (nu + 1) + i for i in range(nu - 1, -1, -1)] + [j * (nu + 1) for j in range(nv - 1, 0, -1)]
            for k in range(len(rim)):
                a, b = rim[k], rim[(k + 1) % len(rim)]
                faces.append([b, a, a + o, b + o])
                uvs.append([(0, 0), (0.02, 0), (0.02, 0.02), (0, 0.02)])
        self.emit(verts, faces, mat, uvs)

    def cushion(self, mat, c, s, r=0.05, puff=0.02, n=5, pipe=None, rot=(0, 0, 0), sag=0.0):
        """Stuffed cushion: rounded, fuller in the middle, with piping round both edges if `pipe` names a finish."""
        h = Vector(s) / 2
        r = min(r, min(h) * 0.98)
        verts, faces, seen = [], [], {}

        def put(p):
            q = Vector([max(-1.0, min(1.0, a)) for a in p])
            key = tuple(round(a, 4) for a in q)
            if key in seen:
                return seen[key]
            w = Vector([q[i] * h[i] for i in range(3)])
            core = Vector([max(-h[i] + r, min(h[i] - r, w[i])) for i in range(3)])
            d = w - core
            if d.length > 1e-9:
                w = core + d.normalized() * r
            k = (1 - q.x ** 2) * (1 - q.y ** 2)
            w.z += math.copysign(puff, q.z) * k * abs(q.z) - sag * k * max(0.0, q.z)
            w.x += math.copysign(puff * 0.6, q.x) * (1 - q.y ** 2) * (1 - q.z ** 2) * abs(q.x)
            w.y += math.copysign(puff * 0.6, q.y) * (1 - q.x ** 2) * (1 - q.z ** 2) * abs(q.y)
            seen[key] = len(verts)
            verts.append(w)
            return seen[key]
        # Rows bunch toward the edges, where the shape turns.
        line = [math.copysign(1 - (1 - abs(t)) ** 1.5, t) for t in [2 * i / n - 1 for i in range(n + 1)]]
        for ax in range(3):
            for sg in (-1, 1):
                u, v = (ax + 1) % 3, (ax + 2) % 3
                for i in range(n):
                    for j in range(n):
                        f = []
                        for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                            q = [0, 0, 0]
                            q[ax], q[u], q[v] = sg, line[a], line[b]
                            f.append(put(q))
                        if sg < 0:
                            f.reverse()
                        if len(set(f)) > 2:
                            faces.append(f)
        m = Matrix.Translation(c) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
        self.emit(verts, faces, mat, None, "x", m)
        if pipe:
            self.stack.append(self.stack[-1] @ m)
            k = r * 0.293
            for z in (h.z - k, -h.z + k):
                self.tube(pipe, [(x, y, z) for x, y in rounded_rect(h.x - k, h.y - k, r, 3)], 0.0055, 5, True)
            self.stack.pop()

    # ------------------------------------------------------------ finishing

    def finish(self, sharp=38):
        """Turns the parts into a Blender object with clean shading and baked occlusion."""
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([v[:] for v in self.V], [], self.F)
        for m in self.mats:
            me.materials.append(material(m))
        me.polygons.foreach_set("material_index", self.M)
        me.polygons.foreach_set("use_smooth", [True] * len(self.F))
        uv = me.uv_layers.new(name="UVMap")
        uv.data.foreach_set("uv", [c for f in self.U for p in f for c in p])
        me.validate()
        me.set_sharp_from_angle(angle=math.radians(sharp))
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        w = ob.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
        w.keep_sharp = True
        w.weight = 60
        ob["ground"] = self.ground
        return ob


_mats = {}


def material(name):
    if name not in _mats:
        if name in bpy.data.materials:
            _mats[name] = bpy.data.materials[name]
            return _mats[name]
        look = {f[0]: f for f in finishes()}
        if name not in look:
            raise SystemExit("No finish called '%s' in scripts/props.gd" % name)
        _, c, rough, metal = look[name]
        lin = [((int(c[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 for i in (0, 2, 4)]
        m = bpy.data.materials.new(name)
        m.diffuse_color = (*lin, 1)
        m.use_nodes = True
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        b.inputs["Base Color"].default_value = (*lin, 1)
        b.inputs["Roughness"].default_value = float(rough)
        b.inputs["Metallic"].default_value = float(metal)
        _mats[name] = m
    return _mats[name]


# ---------------------------------------------------------------- export

_dirs = None


def _rays(n=40):
    """Directions spread over a hemisphere, denser toward the pole."""
    global _dirs
    if _dirs is None:
        _dirs = []
        for i in range(n):
            u, a = (i + 0.5) / n, i * 2.399963
            _dirs.append((math.sqrt(u) * math.cos(a), math.sqrt(u) * math.sin(a), math.sqrt(1 - u)))
    return _dirs


def pack(ob, order, reach=0.35, narrow=0.012):
    """One object as arrays: position, normal, uv, (occlusion, edge), finish. Vertices are shared where all agree."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    me.calc_loop_triangles()
    nv, nl, nt = len(me.vertices), len(me.loops), len(me.loop_triangles)
    co = np.empty(nv * 3, np.float32); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    lv = np.empty(nl, np.int32); me.loops.foreach_get("vertex_index", lv)
    no = np.empty(nl * 3, np.float32); me.corner_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
    uv = np.empty(nl * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    tri = np.empty(nt * 3, np.int32); me.loop_triangles.foreach_get("loops", tri)
    tm = np.empty(nt, np.int32); me.loop_triangles.foreach_get("material_index", tm)
    slot = np.array([order[m.name] for m in me.materials], np.int32)
    lm = np.zeros(nl, np.int32)
    lm[tri] = np.repeat(slot[tm], 3)
    # How sharply the surface turns outward at each vertex, for worn edges.
    bm = bmesh.new()
    bm.from_mesh(me)
    edge = np.zeros(nv, np.float32)
    for v in bm.verts:
        # Only the middle of a bevel counts, or the wear would spread over the whole face beside it.
        if any(f.calc_area() / max(e.calc_length() for e in f.edges) > narrow for f in v.link_faces):
            continue
        s = [e.calc_face_angle_signed(0.0) for e in v.link_edges if len(e.link_faces) == 2]
        if s:
            edge[v.index] = min(1.0, max(0.0, max(s) / 0.7))
    # Occlusion: rays from just above the surface, against the prop itself and the floor it stands on.
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    key = np.concatenate([co[lv], np.round(no, 2), uv, lm[:, None].astype(np.float32)], axis=1)
    _, first, back = np.unique(np.round(key, 5), axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    P, N = co[lv[first]], no[first]
    ao = np.ones(len(first), np.float32)
    ground = ob.get("ground", True)
    memo = {}
    for i in range(len(first)):
        n = Vector(N[i]).normalized()
        k = (lv[first[i]], round(n.x, 1), round(n.y, 1), round(n.z, 1))
        if k in memo:
            ao[i] = memo[k]
            continue
        t = n.orthogonal().normalized()
        b = n.cross(t)
        o = Vector(P[i]) + n * 0.003
        hit = 0.0
        for x, y, z in _rays():
            d = t * x + b * y + n * z
            r = tree.ray_cast(o, d, reach)
            far = r[3] if r[0] is not None else 9.0
            if ground and d.z < -0.01:
                far = min(far, max(0.0, -o.z / d.z))
            if far < reach:
                hit += 1 - (far / reach) ** 1.5
        ao[i] = memo[k] = 1 - hit / len(_rays())
    ev.to_mesh_clear()
    g = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1).astype("<f4")
    ix = back[tri].reshape(-1, 3)[:, ::-1].reshape(-1)      # Godot winds the other way
    return g(P), g(N), uv[first].astype("<f4"), np.stack([ao, edge[lv[first]]], 1).astype("<f4"), lm[first].astype(np.uint8), ix.astype("<i4"), lv[first]


def write_props(path, objects):
    names = [f[0] for f in finishes()]
    order = {n: i for i, n in enumerate(names)}
    total = 0
    with open(path + ".new", "wb") as f:
        head = ",".join(names).encode()
        f.write(struct.pack("<II", len(head), len(objects)))
        f.write(head)
        for ob in objects:
            t0 = time.time()
            P, N, U, A, M, I, _ = pack(ob, order)
            n = ob.name.encode()
            f.write(struct.pack("<I", len(n)) + n + struct.pack("<II", len(P), len(I)))
            four = np.zeros((len(M), 4), np.uint8)
            four[:, 0] = M
            for a in (P, N, U, A, four, I):
                f.write(a.tobytes())
            total += len(I) // 3
            lo, hi = P.min(0), P.max(0)
            print("  %-16s %6d triangles  %.2f x %.2f x %.2f m  %.1f s" % (ob.name, len(I) // 3, hi[0] - lo[0], hi[2] - lo[2], hi[1], time.time() - t0))
    os.replace(path + ".new", path)
    print("%d props, %d triangles" % (len(objects), total))


def write_gun(path, ob, slots):
    """One gun in the layout Models.fetch reads: a surface per finish, with wear and dirt in UV2."""
    order = {n: i for i, n in enumerate(slots)}
    P, N, U, A, M, I, _ = pack(ob, order, 0.03, 0.0035)
    keep = [i for i in range(len(slots)) if (M == i).any()]
    wear = np.where(A[:, 1] > 0.15, 0.5 + 0.5 * A[:, 1], 0.5 - 0.42 * (1 - A[:, 0]))
    tri = I.reshape(-1, 3)
    with open(path + ".new", "wb") as f:
        f.write(struct.pack("<II", len(keep), 0))
        for i in keep:
            mine = np.nonzero(M == i)[0]
            new = np.zeros(len(M), np.int32)
            new[mine] = np.arange(len(mine))
            t = new[tri[M[tri[:, 0]] == i]].reshape(-1)
            f.write(struct.pack("<III", list(slots.values())[i], len(mine), len(t)))
            f.write(P[mine].tobytes() + N[mine].tobytes())
            f.write(P[mine][:, [2, 1]].astype("<f4").tobytes())
            f.write(np.stack([P[mine][:, 0], wear[mine]], 1).astype("<f4").tobytes())
            f.write(t.astype("<i4").tobytes())
    os.replace(path + ".new", path)
    print("  %-16s %6d triangles  x %.3f to %.3f" % (ob.name, len(tri), P[:, 0].min(), P[:, 0].max()))


def write_worn(path, items):
    """Things people wear: like write_props, plus the bones and weights of the clothing under each vertex."""
    names = [f[0] for f in finishes()]
    order = {n: i for i, n in enumerate(names)}
    with open(path + ".new", "wb") as f:
        head = ",".join(names).encode()
        f.write(struct.pack("<II", len(head), len(items)))
        f.write(head)
        for ob, body, anchors in items:
            P, N, U, A, M, I, src = pack(ob, order, 0.05, 0.004)
            n = ob.name.encode()
            f.write(struct.pack("<I", len(n)) + n + struct.pack("<II", len(P), len(I)))
            four = np.zeros((len(M), 4), np.uint8)
            four[:, 0] = M
            bone, weight = np.zeros((len(P), 4), "<i4"), np.zeros((len(P), 4), "<f4")
            for i, v in enumerate(src):
                at = anchors[v] or Vector((P[i][0], -P[i][2], P[i][1]))
                bone[i], weight[i] = body.weights(at)
            for a in (P, N, U, A, four, I, bone, weight):
                f.write(a.tobytes())
            print("  %-16s %6d triangles" % (ob.name, len(I) // 3))
    os.replace(path + ".new", path)


def flat_text(text, size):
    """Lettering as flat points and faces, centred on the origin."""
    c = bpy.data.curves.new("text", "FONT")
    c.body, c.size, c.resolution_u, c.align_x, c.align_y = text, size, 2, "CENTER", "CENTER"
    ob = bpy.data.objects.new("text", c)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    out = [v.co.to_2d() for v in me.vertices], [list(q.vertices) for q in me.polygons]
    bpy.data.objects.remove(ob)
    return out


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()
