"""Every piece of office furniture. Run through tools/make_props.ps1.

Pieces stand on z = 0 and face +X, with their length along Y. Sizes match the floor cells the level
generator reserves (half a metre each), and low pieces stay near 0.78 m because cover and vaulting use it.
Each has a function; @prop gives its name in the game. scripts/level_view.gd places them.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

MAKERS = {}


def prop(*names):
    def add(f):
        for i, n in enumerate(names):
            MAKERS[n] = (f, i)
        return f
    return add


# ---------------------------------------------------------------- chairs

def star_base(p, mat, r=0.29, z=0.075, casters=True):
    for i in range(5):
        with p.at(rot=(0, 0, 72 * i + 10)):
            p.box(mat, (r * 0.52, 0, z + 0.012), (r * 0.98, 0.042, 0.026), 0.008, 1, rot=(0, 4, 0), top=(1, 0.6))
            if casters:
                for s in (-1, 1):
                    p.cyl("rubber", (r, s * 0.017, 0.027), 0.027, 0.018, 10, 0.004, rot=(90, 0, 0))
                p.box("dark", (r, 0, 0.045), (0.034, 0.02, 0.03), 0.006, 1)
    p.lathe(mat, [(0, z - 0.02), (0.045, z - 0.02), (0.05, z + 0.03), (0.036, z + 0.06), (0.036, z + 0.10), (0, z + 0.10)], seg=12)


def back_shell(w, h, z0, x0, lean, curl, lumbar):
    """Point on a curved backrest: u across, v up."""
    def f(u, v):
        y = (u - 0.5) * w * (1 - 0.18 * smooth(0.55, 1, v) - 0.10 * smooth(0.25, 0, v))
        x = x0 - lean * v + curl * (2 * u - 1) ** 2 + lumbar * math.exp(-((v - 0.28) / 0.2) ** 2)
        return (x, y, z0 + h * v)
    return f


@prop("chair_task", "chair_taped", "chair_jacket")
def chair_task(p, kind):
    """The bullpen chair. One has been mended with tape and lost an arm; one still has somebody's jacket on it."""
    star_base(p, "graphite")
    p.cyl("chrome", (0, 0, 0.29), 0.022, 0.26, 10)
    p.box("dark", (0.0, 0, 0.415), (0.22, 0.17, 0.045), 0.012, 1, top=(1.25, 1.2))
    p.cushion("fabric", (0.015, 0, 0.475), (0.47, 0.49, 0.085), 0.04, 0.010, 5, rot=(0, 1.5, 0))
    f = back_shell(0.48, 0.48, 0.60, -0.225, 0.06, 0.055, 0.028)
    p.sheet("mesh", lambda u, v: f(*soften(u, v, 0.17)), 10, 10, 0.012)
    rim = [f(0.5 + 0.5 * a, 0.5 + 0.5 * b) for a, b in rounded_rect(1.0, 1.0, 0.34, 4)]
    p.tube("graphite", rim, 0.013, 6, True)
    p.tube("graphite", [(-0.06, 0, 0.42), (-0.24, 0, 0.44), (-0.285, 0, 0.60), (-0.245, 0, 0.76)], 0.021, 6, smooth_n=3)
    for s in ((1,) if kind == 1 else (-1, 1)):
        p.tube("graphite", [(-0.02, s * 0.12, 0.42), (-0.02, s * 0.265, 0.43), (-0.02, s * 0.285, 0.52), (-0.02, s * 0.285, 0.655)], 0.014, 6, smooth_n=2)
        p.box("rubber", (0.0, s * 0.285, 0.67), (0.25, 0.075, 0.028), 0.012, 2)
    if kind == 1:
        for a, y in ((14, 0.06), (-9, -0.07)):
            p.box("steel", (0.03, y, 0.527), (0.40, 0.052, 0.006), 0.002, 1, rot=(0, 1, a))
        p.box("steel", (0.03, 0.0, 0.530), (0.055, 0.36, 0.006), 0.002, 1, rot=(0, 1, 5))
    if kind == 2:
        # Shoulders over the top of the back, body hanging down behind it.
        def coat(u, v):
            a = (u - 0.5) * 2
            fold = 0.012 * math.sin(u * 23) * smooth(0.25, 1, v)
            if v < 0.35:                               # lapels, then the collar
                t = v / 0.35
                gap = 0.05 * (1 - t) ** 2
                y = a * (0.200 + 0.045 * t)
                return (-0.195 - 0.055 * t ** 2 - 0.02 * a * a, y + math.copysign(gap, a), 0.90 + 0.20 * math.sin(t * PI / 2) + 0.022 * math.sin(PI * t) - 0.055 * a * a)
            t = (v - 0.35) / 0.65
            return (-0.262 - 0.075 * math.sin(PI * min(1, t * 1.4) / 2) + fold, a * (0.25 + 0.025 * t), 1.10 - 0.055 * a * a - 0.56 * t)
        p.sheet("navy", coat, 16, 16, 0.012)
        for s in (-1, 1):
            p.tube("navy", [(-0.29, s * 0.235, 1.05), (-0.29, s * 0.285, 0.95), (-0.28, s * 0.29, 0.78), (-0.25, s * 0.275, 0.62)], lambda t: 0.045 - 0.012 * t, 7, smooth_n=2)
        p.box("red", (-0.330, 0.0, 1.05), (0.006, 0.05, 0.03), 0)


def diamond(u, v, nu, nv):
    """Height 0..1 of deep-buttoned upholstery: pillows between creases, deepest at the buttons."""
    a, b = u * nu + v * nv, u * nu - v * nv
    x, y = abs(math.sin(PI * a)), abs(math.sin(PI * b))
    return 0.72 * (x * y) ** 0.55 + 0.28 * min(1.0, (x + y) * 1.2)


def buttons(nu, nv, lo=0.04, hi=0.96):
    """Where the buttons of that pattern sit, as (u, v)."""
    n = int(nu + nv) + 2
    out = {(round((a + b) / (2 * nu), 4), round((a - b) / (2 * nv), 4)) for a in range(-n, 2 * n) for b in range(-n, 2 * n)}
    return [q for q in sorted(out) if lo < q[0] < hi and lo < q[1] < hi]


@prop("chair_exec")
def chair_exec(p, kind):
    """High-backed, deep-buttoned, and a little too tall for whoever bought it."""
    star_base(p, "brass", 0.31)
    p.cyl("chrome", (0, 0, 0.29), 0.026, 0.26, 12)
    p.box("dark", (0, 0, 0.42), (0.26, 0.2, 0.05), 0.012, 1)
    p.cushion("leather", (0.02, 0, 0.485), (0.52, 0.52, 0.12), 0.05, 0.016, 6, "hide")
    base = back_shell(0.60, 0.68, 0.50, -0.20, 0.13, 0.085, 0.02)

    def front(u, v):
        x, y, z = base(*soften(u, v, 0.10))
        edge = min(u, 1 - u, v, 1 - v)
        k = smooth(0.02, 0.12, edge)
        return (x + 0.012 + 0.058 * diamond(u, v, 2, 2) * k, y, z)
    p.sheet("leather", front, 28, 30)
    for u, v in buttons(2, 2):
        p.ball("hide", front(u, v), 0.011, 7, 5)
    p.sheet("leather", lambda u, v: Vector(base(*soften(1 - u, v, 0.10))) - Vector((0.045 * (abs(math.sin(PI * u) * math.sin(PI * v)) ** 0.4), 0, 0)), 12, 12)
    rim = [Vector(base(0.5 + 0.5 * a, 0.5 + 0.5 * b)) + Vector((0.012, 0, 0)) for a, b in rounded_rect(1.0, 1.0, 0.20, 3)]
    p.tube("leather", rim, 0.026, 7, True)
    for s in (-1, 1):
        p.tube("brass", [(0.12, s * 0.23, 0.44), (0.16, s * 0.305, 0.50), (0.14, s * 0.315, 0.66)], 0.014, 7, smooth_n=3)
        p.tube("brass", [(-0.14, s * 0.23, 0.44), (-0.17, s * 0.305, 0.50), (-0.16, s * 0.315, 0.66)], 0.014, 7, smooth_n=3)
        p.cushion("leather", (-0.005, s * 0.315, 0.685), (0.36, 0.085, 0.055), 0.026, 0.004, 4)


@prop("chair_meet")
def chair_meet(p, kind):
    """Boardroom tub chair on a chrome sled."""
    p.cushion("leather", (0.03, 0, 0.455), (0.46, 0.44, 0.10), 0.04, 0.012, 5, "hide")

    def tub(u, v):
        a = (u - 0.5) * PI * 1.18
        r = 0.262 + 0.022 * v
        z = 0.40 + v * (0.40 - 0.13 * smooth(0.35, 1.0, abs(2 * u - 1)))
        return (-r * math.cos(a) + 0.02, r * 1.02 * math.sin(a), z)
    p.sheet("leather", lambda u, v: tub(1 - u, v), 18, 5, 0.045)
    rim = [Vector(tub(i / 18, 1)) + Vector((0.021 * math.cos((i / 18 - 0.5) * PI), 0, 0.004)) for i in range(19)]
    p.tube("leather", rim, 0.030, 6)
    for s in (-1, 1):
        p.tube("chrome", [(-0.16, s * 0.19, 0.40), (0.20, s * 0.20, 0.40), (0.235, s * 0.20, 0.36), (0.215, s * 0.20, 0.03), (0.17, s * 0.20, 0.013), (-0.24, s * 0.20, 0.013)], 0.011, 6, smooth_n=2)
    p.tube("chrome", [(-0.24, -0.20, 0.013), (-0.24, 0.20, 0.013)], 0.011, 6)


@prop("chair_cafe")
def chair_cafe(p, kind):
    """Moulded shell on splayed timber legs, in whatever colour the room is given."""
    def shell(u, v):
        s = (u - 0.5) * 2
        w = mix(0.205, 0.185, v)
        if v < 0.45:                                   # seat
            t = v / 0.45
            x = mix(0.23, -0.12, t)
            z = 0.455 - 0.028 * math.sin(PI * min(1, t * 1.1)) - 0.035 * smooth(0.25, 0, t)
        else:
            t = (v - 0.45) / 0.55
            x = -0.12 - 0.105 * math.sin(t * PI / 2) - 0.04 * t
            z = 0.44 + 0.055 * t + 0.32 * t ** 1.25
        z += 0.040 * abs(s) ** 2.4 * (1 - 0.7 * smooth(0.4, 0.8, v))
        x += 0.050 * s * s * smooth(0.45, 0.8, v)
        return (x, w * s * (1 - 0.35 * smooth(0.86, 1.0, v) * abs(s) ** 3), z)
    p.sheet("any", lambda u, v: shell(*soften(u, v, 0.20)), 12, 18, 0.012)
    for x, y in ((0.12, 0.11), (0.12, -0.11), (-0.10, 0.11), (-0.10, -0.11)):
        p.tube("pale", [(x, y, 0.425), (x * 1.75, y * 1.75, 0.0)], lambda t: 0.015 - 0.006 * t, 7)
    p.tube("dark", [(0.15, 0.137, 0.33), (-0.125, -0.137, 0.33)], 0.005, 4)
    p.tube("dark", [(0.15, -0.137, 0.33), (-0.125, 0.137, 0.33)], 0.005, 4)


# ----------------------------------------------------------------- desks

def drawers(p, mat, c, s, n, pull="brass", face=1):
    """Pedestal of drawers facing along X (face = 1 or -1)."""
    p.box(mat, c, s, 0.004, 1, grain="z")
    h = (s[2] - 0.02) / n
    for i in range(n):
        z = c[2] - s[2] / 2 + 0.01 + h * (i + 0.5)
        p.box(mat, (c[0] + face * (s[0] / 2 + 0.007), c[1], z), (0.018, s[1] - 0.022, h - 0.012), 0.004, 1, grain="y")
        p.tube(pull, [(c[0] + face * (s[0] / 2 + 0.014), c[1] - 0.05, z), (c[0] + face * (s[0] / 2 + 0.036), c[1] - 0.045, z), (c[0] + face * (s[0] / 2 + 0.036), c[1] + 0.045, z), (c[0] + face * (s[0] / 2 + 0.014), c[1] + 0.05, z)], 0.005, 5)


@prop("pod")
def pod(p, kind):
    """Four desks around a felt screen, with notes pinned where the boss can't see them."""
    rng = p.rng
    for a in (0, 90, 180, 270):
        with p.at(rot=(0, 0, a)):
            for z, h in ((0.36, 0.56), (0.92, 0.50)):
                p.box("felt", (0.50, 0, z), (0.93, 0.042, h), 0.012, 1)
            p.box("graphite", (0.50, 0, 1.185), (0.97, 0.056, 0.028), 0.006, 1)
            p.box("graphite", (0.50, 0, 0.655), (0.93, 0.048, 0.018), 0.003, 1)
            p.box("graphite", (0.982, 0, 0.60), (0.034, 0.056, 1.198), 0.008, 1)
            p.box("graphite", (0.86, 0, 0.012), (0.10, 0.22, 0.022), 0.006, 1)
    p.cyl("graphite", (0, 0, 0.61), 0.036, 1.22, 12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            pts = [(sx * x, sy * y) for x, y in ((0.03, 0.03), (0.965, 0.03), (0.965, 0.90), (0.95, 0.945), (0.905, 0.965), (0.03, 0.965))]
            if sx * sy < 0:
                pts.reverse()
            p.prism("pale", pts, 0.718, 0.746, 0.004, 1, grain="y")
            p.prism("dark", [(x * 0.998, y * 0.998) for x, y in pts], 0.708, 0.718, 0)
            drawers(p, "grey", (sx * 0.66, sy * 0.80, 0.33), (0.50, 0.27, 0.62), 3, "dark", sx)
            p.box("graphite", (sx * 0.94, sy * 0.10, 0.36), (0.035, 0.05, 0.70), 0.008, 1)
            p.cyl("rubber", (sx * 0.10, sy * 0.52, 0.748), 0.032, 0.006, 12, 0.002)
            # Cable down from the desk
            p.tube("rubber", [(sx * 0.10, sy * 0.52, 0.74), (sx * 0.13, sy * 0.54, 0.45), (sx * 0.07, sy * 0.44, 0.12), (sx * 0.04, sy * 0.20, 0.02)], 0.008, 5, smooth_n=3)
            for k in range(3):
                y = sy * (0.18 + 0.25 * k + rng.uniform(-0.04, 0.04))
                p.box(rng.choice(["note", "paper", "pink", "paper"]), (sx * 0.0225, y, rng.uniform(0.88, 1.06)), (0.004, rng.uniform(0.07, 0.15), rng.uniform(0.07, 0.17)), 0, rot=(rng.uniform(-7, 7), 0, 0))


def keyboard(p, c, keys="graphite", body="dark"):
    x, y, z = c
    p.box(body, (x, y, z + 0.009), (0.145, 0.44, 0.018), 0.005, 1, rot=(0, 3, 0))
    for r in range(5):
        run = [(-0.19 + 0.0285 * k, 0.024) for k in range(14)] if r else [(-0.16, 0.05), (-0.03, 0.15), (0.12, 0.08)]
        for ky, w in run:
            p.box(keys, (x + 0.052 - r * 0.0265, y - ky, z + 0.0215 + 0.0012 * r), (0.022, w, 0.008), 0, top=(0.8, 0.86), open_bottom=True)


def mouse(p, c, mat="dark"):
    p.ball(mat, (c[0], c[1], c[2] + 0.008), 0.032, 10, 6, 0.62)
    p.tube("rubber", [(c[0] - 0.03, c[1], c[2] + 0.008), (c[0] - 0.12, c[1] + 0.02, c[2] + 0.005), (c[0] - 0.24, c[1] - 0.02, c[2] + 0.005)], 0.003, 4, smooth_n=2)


def mug(p, c, mat="white", full=True, turn=0):
    with p.at(c, (0, 0, turn)):
        p.lathe(mat, [(0, 0), (0.034, 0), (0.038, 0.006), (0.040, 0.092), (0.037, 0.094), (0.035, 0.090), (0.035, 0.070), (0, 0.070)], seg=12)
        if full:
            p.lathe("coffee", [(0.0345, 0.072), (0, 0.0725)], seg=12)
        p.tube(mat, [(0.038, 0, 0.022), (0.068, 0, 0.030), (0.068, 0, 0.066), (0.038, 0, 0.074)], 0.0055, 5, smooth_n=2)


def paper_cup(p, c, lid=True):
    p.lathe("white", [(0, 0), (0.028, 0), (0.038, 0.105), (0, 0.105)], c, 10)
    p.lathe("card", [(0.0325, 0.03), (0.0385, 0.078)], c, 10)
    if lid:
        p.lathe("dark", [(0.040, 0.103), (0.040, 0.112), (0.034, 0.120), (0, 0.117)], c, 10)


def can(p, c, mat="red", rot=(0, 0, 0)):
    with p.at(c, rot):
        p.lathe(mat, [(0, 0), (0.024, 0), (0.030, 0.010), (0.030, 0.106), (0.025, 0.116)], seg=10)
        p.lathe("steel", [(0.025, 0.116), (0.023, 0.114), (0, 0.113)], seg=10)


def sheets(p, c, n, mess=5.0, size=(0.297, 0.21), mat="paper"):
    """Stack of paper, straight or slumped."""
    z = c[2]
    x, y, a = c[0], c[1], 0.0
    for i in range(n):
        h = p.rng.uniform(0.004, 0.013)
        a += p.rng.uniform(-mess, mess)
        x += p.rng.uniform(-0.0012, 0.0012) * mess
        y += p.rng.uniform(-0.0012, 0.0012) * mess
        p.box(mat if p.rng.random() < 0.82 else p.rng.choice(["note", "pink", "card"]), (x, y, z + h / 2), (size[0], size[1], h), 0, rot=(0, 0, a))
        z += h
    return z


def pen(p, c, a, mat="navy"):
    d = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) * 0.07
    c = Vector(c) + Vector((0, 0, 0.005))
    p.tube(mat, [c - d, c + d * 0.8, c + d], lambda t: 0.0045 if t < 0.9 else 0.001, 5)


def phone(p, c, a=0, mat="dark"):
    with p.at(c, (0, 0, a)):
        p.box(mat, (0, 0, 0.028), (0.20, 0.19, 0.045), 0.010, 1, rot=(0, 9, 0), top=(0.9, 0.95))
        p.box(mat, (-0.015, 0.062, 0.066), (0.205, 0.046, 0.026), 0.012, 2, rot=(0, 9, 0))
        for i in range(4):
            for j in range(3):
                p.box("white", (0.045 - 0.026 * i, -0.075 + 0.026 * j, 0.049 + 0.004 * i), (0.017, 0.018, 0.009), 0, rot=(0, 9, 0), open_bottom=True)
        p.box("ledg", (-0.075, -0.048, 0.0635), (0.018, 0.07, 0.004), 0, rot=(0, 9, 0))
        p.tube("rubber", [(0.08 + 0.006 * math.sin(i * 1.9), 0.062 + 0.02 * math.sin(i * 0.3) + 0.008 * math.cos(i * 1.9), 0.04 - 0.0014 * min(i, 24)) if i < 25 else (0.09, 0.02, 0.012) for i in range(26)], 0.003, 4)


def frame_photo(p, c, a, mat="brass", w=0.13, h=0.17):
    with p.at(c, (0, 0, a)):
        with p.at((0, 0, h * 0.49), (0, -14, 0)):
            p.box(mat, (0, 0, 0), (0.012, w, h), 0.003, 1)
            p.box("paper", (0.0065, 0, 0), (0.002, w - 0.024, h - 0.024), 0)
            p.box("navy", (0.008, 0, 0.02), (0.001, w - 0.05, h - 0.10), 0)
            p.ball("skin", (0.008, 0.012, -0.012), 0.017, 8, 5)
            p.ball("skin", (0.008, -0.018, -0.020), 0.013, 8, 5)
        p.box(mat, (-0.035, 0, 0.045), (0.05, 0.02, 0.006), 0, rot=(0, 50, 0))


def bull(p, c, a=0, s=1.0, mat="gold"):
    """A charging bull, head down. The market only goes up."""
    with p.at(c, (0, 0, a), s):
        p.tube(mat, [(-0.125, 0, 0.120), (-0.09, 0, 0.125), (0.0, 0, 0.118), (0.07, 0, 0.135), (0.115, 0, 0.115), (0.15, 0, 0.082)], lambda t: 0.018 + 0.036 * math.sin(PI * min(1, t * 0.98 + 0.12)) ** 0.8 + 0.010 * smooth(0.45, 0.75, t) * smooth(1.0, 0.8, t), 9, smooth_n=3)
        p.ball(mat, (0.158, 0, 0.068), 0.026, 9, 6, 1.1, (0, 35, 0))
        p.box(mat, (0.176, 0, 0.044), (0.026, 0.028, 0.026), 0.008, 1, rot=(0, 35, 0))
        for q in (-1, 1):
            p.tube(mat, [(0.155, q * 0.016, 0.088), (0.165, q * 0.050, 0.096), (0.195, q * 0.058, 0.112)], lambda t: 0.0085 * (1 - t) + 0.0012, 6, smooth_n=3)
            p.tube(mat, [(0.075, q * 0.028, 0.10), (0.092, q * 0.032, 0.055), (0.075 + 0.03 * q, q * 0.032, 0.012), (0.095 + 0.03 * q, q * 0.032, 0.006)], lambda t: 0.019 - 0.011 * min(1, t * 1.6), 6, smooth_n=2)
            p.tube(mat, [(-0.095, q * 0.026, 0.11), (-0.088, q * 0.032, 0.060), (-0.115 - 0.02 * q, q * 0.032, 0.040), (-0.105 - 0.02 * q, q * 0.032, 0.006)], lambda t: 0.024 - 0.015 * min(1, t * 1.6), 6, smooth_n=2)
        p.tube(mat, [(-0.135, 0, 0.13), (-0.165, 0.01, 0.150), (-0.150, 0.03, 0.180), (-0.175, 0.04, 0.195)], lambda t: 0.005 + 0.004 * t, 5, smooth_n=3)


@prop("monitor", "monitor_two", "monitor_old")
def monitor(p, kind):
    """Sits at the origin of the desk top. The third is the one IT keeps asking to replace."""
    if kind == 2:
        p.lathe("cream", [(0, 0), (0.115, 0), (0.12, 0.012), (0.07, 0.030), (0.07, 0.045), (0, 0.045)], (-0.03, 0, 0), 14)
        p.box("cream", (0.05, 0, 0.225), (0.13, 0.43, 0.36), 0.018, 2)
        p.box("cream", (-0.13, 0, 0.225), (0.27, 0.36, 0.30), 0.03, 2, rot=(0, 0, 0), top=(0.92, 0.86))
        p.sheet("screen", lambda u, v: (0.127 - 0.005 * ((2 * u - 1) ** 2 + (2 * v - 1) ** 2), (u - 0.5) * 0.335, 0.250 + (v - 0.5) * 0.250), 8, 6, uv="unit")
        for s in (-1, 1):
            p.box("graphite", (0.115, s * 0.174, 0.250), (0.022, 0.014, 0.276), 0.004, 1)
            p.box("graphite", (0.115, 0, 0.250 + s * 0.131), (0.022, 0.360, 0.014), 0.004, 1)
        for i in range(9):
            p.box("dark", (-0.03 - 0.024 * i, 0, 0.374 - 0.0003 * i), (0.010, 0.24, 0.004), 0)
        p.box("ledg", (0.117, -0.17, 0.085), (0.004, 0.012, 0.008), 0)
        p.box("note", (0.118, 0.198, 0.33), (0.004, 0.05, 0.05), 0, rot=(4, 0, 0))
        keyboard(p, (0.27, 0, 0), "white", "cream")
        mouse(p, (0.27, -0.30, 0), "cream")
        return
    for y, a in (((0, 0),) if kind == 0 else ((-0.222, 12), (0.222, -12))):
        with p.at((0 if kind == 0 else 0.03, y, 0), (0, 0, a)):
            p.box("dark", (0, 0, 0.305), (0.022, 0.56 if kind == 0 else 0.435, 0.335), 0.006, 1)
            p.box("dark", (-0.018, 0, 0.30), (0.03, 0.30, 0.18), 0.012, 1, top=(0.7, 0.85))
            w = 0.272 if kind == 0 else 0.209
            p.sheet("screen", lambda u, v: (0.0118, (u - 0.5) * 2 * w, 0.150 + v * 0.314), 1, 1, uv="unit")
            p.box("graphite", (-0.035, 0, 0.16), (0.018, 0.055, 0.30), 0.005, 1, rot=(0, 4, 0))
            if kind == 0:
                p.slab("graphite", (-0.01, 0, 0.007), (0.17, 0.24, 0.014), 0.03, 0.004, 1, 3)
    if kind == 1:
        p.slab("graphite", (-0.02, 0, 0.007), (0.19, 0.40, 0.014), 0.04, 0.004, 1, 3)
        p.tube("graphite", [(-0.025, -0.21, 0.27), (-0.05, 0, 0.27), (-0.025, 0.21, 0.27)], 0.015, 6, smooth_n=2)
    keyboard(p, (0.27, 0, 0))
    mouse(p, (0.27, -0.30, 0))


@prop("laptop")
def laptop(p, kind):
    p.slab("steel", (0.10, 0, 0.010), (0.23, 0.33, 0.016), 0.012, 0.004, 1, 2)
    p.box("dark", (0.085, 0, 0.0185), (0.115, 0.28, 0.002), 0)
    for r in range(5):
        for k in range(12):
            p.box("graphite", (0.040 + r * 0.0215, -0.127 + 0.0232 * k, 0.0205), (0.017, 0.019, 0.003), 0, open_bottom=True)
    p.box("graphite", (0.180, 0, 0.0185), (0.055, 0.10, 0.0015), 0)
    with p.at((-0.018, 0, 0.018), (0, -14, 0)):
        p.box("steel", (0, 0, 0.115), (0.007, 0.33, 0.23), 0.003, 1)
        p.sheet("screen", lambda u, v: (0.0045, (u - 0.5) * 0.31, 0.012 + v * 0.205), 1, 1, uv="unit")


# What each desk says about its owner. The monitor stands at x = -0.25, the chair is out at +X.
@prop("clutter_tidy", "clutter_hoard", "clutter_family", "clutter_trader", "clutter_fired")
def clutter(p, kind):
    rng = p.rng
    if kind == 0:            # everything squared to the edge
        sheets(p, (0.10, 0.36, 0), 2, 0)
        pen(p, (0.10, 0.36, 0.022), 0)
        p.box("dark", (0.30, 0.36, 0.004), (0.10, 0.10, 0.008), 0.002, 1)
        mug(p, (0.30, 0.36, 0.008), "navy", True, 90)
        for i in range(3):
            p.box("graphite", (-0.30, -0.36, 0.012 + 0.055 * i), (0.30, 0.22, 0.006), 0.002, 1)
            for x in (-0.14, 0.14):
                p.box("graphite", (-0.30 + x, -0.465, 0.03 + 0.055 * i), (0.008, 0.008, 0.055), 0)
        sheets(p, (-0.30, -0.36, 0.125), 1, 0)
        pen(p, (0.30, -0.30, 0), 0, "red")
        pen(p, (0.30, -0.33, 0), 0, "dark")
    elif kind == 1:          # never thrown anything away
        z = sheets(p, (-0.10, 0.36, 0), 15, 6)
        paper_cup(p, (-0.10, 0.36, z))
        sheets(p, (-0.28, -0.36, 0), 11, 7)
        sheets(p, (0.24, 0.34, 0), 4, 14)
        paper_cup(p, (0.33, -0.40, 0), False)
        paper_cup(p, (0.40, -0.31, 0))
        can(p, (0.23, -0.41, 0), "green")
        can(p, (0.32, 0.18, 0.030), "green", (90, 0, 35))
        for i in range(5):
            p.ball("paper", (rng.uniform(0.14, 0.32), rng.uniform(-0.33, -0.22), 0.022), 0.024, 6, 4)
        p.box("note", (0.35, 0.40, 0.03), (0.075, 0.075, 0.03), 0, rot=(0, 0, 20))
        pen(p, (0.36, 0.30, 0.02), 60, "red")
    elif kind == 2:          # counting the minutes till home
        frame_photo(p, (-0.26, 0.35, 0), -35)
        frame_photo(p, (-0.10, 0.41, 0), -60, "white", 0.11, 0.14)
        p.lathe("orange", [(0, 0), (0.035, 0), (0.050, 0.065), (0.052, 0.080), (0.046, 0.080), (0.044, 0.068), (0, 0.068)], (0.16, 0.38, 0), 12)
        p.lathe("soil", [(0.045, 0.069), (0, 0.072)], (0.16, 0.38, 0), 12)
        p.lathe("leaf", [(0.022, 0.066), (0.034, 0.095), (0.036, 0.130), (0.024, 0.165), (0, 0.175)], (0.16, 0.38, 0), 18, wob=lambda a, z: 1 + 0.16 * math.cos(a * 9))
        p.ball("pink", (0.16, 0.38, 0.180), 0.012, 7, 5)
        mug(p, (0.28, -0.34, 0), "pink", True, 200)
        p.box("teal", (-0.28, -0.36, 0.05), (0.13, 0.24, 0.10), 0.006, 1)
        p.sheet("paper", lambda u, v: (-0.28 + (u - 0.5) * 0.10, -0.36 + 0.02 * math.sin(u * 9), 0.095 + 0.075 * v), 6, 1, 0.003)
        p.box("paper", (0.26, 0.33, 0.002), (0.21, 0.297, 0.004), 0, rot=(0, 0, 12))      # a child's drawing
        p.box("note", (0.28, 0.38, 0.0045), (0.04, 0.04, 0.001), 0, rot=(0, 0, 40))
        p.box("green", (0.32, 0.30, 0.0045), (0.03, 0.18, 0.001), 0, rot=(0, 0, 12))
        p.box("red", (0.26, 0.29, 0.0045), (0.07, 0.06, 0.001), 0, rot=(0, 0, 12))
    elif kind == 3:          # two phones and an ulcer
        phone(p, (0.00, 0.37, 0), -12)
        phone(p, (0.23, 0.36, 0), 6, "red")
        bull(p, (-0.24, 0.34, 0), 20, 0.72)
        can(p, (-0.15, -0.36, 0), "steel")
        can(p, (-0.07, -0.42, 0), "steel")
        can(p, (-0.20, -0.42, 0), "steel")
        for i in range(4):
            p.box("paper", (0.18 + 0.03 * i, -0.38 + 0.02 * i, 0.003 + 0.002 * i), (0.10, 0.24, 0.002), 0, rot=(0, 0, rng.uniform(-30, 30)))
        # A ribbon of ticker tape off the edge of the desk
        p.sheet("paper", lambda u, v: (0.28 + 0.03 * math.sin(v * 9) + 0.026 * u, -0.30 + 0.2 * v + 0.02 * math.cos(v * 14), 0.012 + 0.018 * math.sin(v * 21) ** 2), 1, 26, 0.0015)
    else:                    # a life in a box, waiting for security
        p.box("card", (-0.02, 0.0, 0.005), (0.36, 0.44, 0.010), 0)
        for s in (-1, 1):
            p.box("card", (-0.02 + s * 0.178, 0, 0.13), (0.006, 0.44, 0.26), 0, grain="y")
            p.box("card", (-0.02, s * 0.218, 0.13), (0.36, 0.006, 0.26), 0)
            p.box("dark", (-0.02, s * 0.222, 0.19), (0.09, 0.002, 0.03), 0)
            p.box("card", (-0.02 + s * 0.235, 0, 0.235), (0.12, 0.44, 0.004), 0, rot=(0, s * 24, 0), grain="y")
        frame_photo(p, (0.05, 0.12, 0.10), 40)
        p.lathe("teal", [(0.05, 0.06), (0.06, 0.20), (0.055, 0.21), (0, 0.20)], (-0.10, -0.12, 0), 12)
        for i in range(9):
            a = i * 2.4
            tip = Vector((math.cos(a), math.sin(a), 0)) * rng.uniform(0.08, 0.16)
            p.sheet("leaf", lambda u, v: Vector((-0.10, -0.12, 0.21)) + tip * v + Vector((-tip.y, tip.x, 0)).normalized() * ((u - 0.5) * 0.045 * math.sin(PI * min(1, v + 0.06))) + Vector((0, 0, 0.17 * v - 0.20 * v * v)), 2, 5, 0.002)
        mug(p, (0.09, -0.08, 0.13), "white", False, 30)
        p.box("green", (-0.08, 0.13, 0.16), (0.17, 0.03, 0.22), 0.004, 1, rot=(0, 0, 8))
        p.box("navy", (-0.08, 0.09, 0.15), (0.16, 0.025, 0.21), 0.004, 1, rot=(4, 0, 2))
        p.box("paper", (0.30, 0.22, 0.003), (0.297, 0.21, 0.003), 0, rot=(0, 0, 25))


def banker_lamp(p, c, a=0):
    with p.at(c, (0, 0, a)):
        p.lathe("brass", [(0, 0), (0.085, 0), (0.088, 0.010), (0.050, 0.022), (0.016, 0.034), (0.010, 0.060), (0.012, 0.15), (0.009, 0.26), (0, 0.27)], seg=14)
        p.tube("brass", [(0, 0, 0.25), (0, 0, 0.315), (0.03, 0, 0.335)], 0.006, 6, smooth_n=2)
        # Half-round green glass shade, open below
        p.sheet("shade", lambda u, v: (0.03 + 0.062 * math.cos(PI * u), (v - 0.5) * 0.27, 0.290 + 0.058 * math.sin(PI * u)), 10, 4, 0.004)
        for s in (-1, 1):
            p.lathe("shade", [(0.062, 0), (0, 0.006)], (0.03, s * 0.135, 0.290), 10, (s * -90, 0, 0) if s > 0 else (90, 0, 180), None, PI)
        p.box("amber", (0.03, 0, 0.288), (0.10, 0.25, 0.006), 0)
        p.tube("brass", [(0.05, 0.05, 0.28), (0.05, 0.05, 0.20)], 0.0016, 4)
        p.ball("brass", (0.05, 0.05, 0.197), 0.006, 6, 4)


def nameplate(p, c, a=0):
    with p.at(c, (0, 0, a)):
        p.prism("walnut", [(-0.03, -0.13), (0.03, -0.13), (0.03, 0.13), (-0.03, 0.13)], 0, 0.012, 0.003, 1, "y")
        p.box("brass", (0.004, 0, 0.034), (0.006, 0.23, 0.048), 0.002, 1, rot=(0, -28, 0))
        for i in range(7):
            p.box("dark", (0.0085, -0.075 + 0.025 * i, 0.036), (0.002, 0.013, 0.018), 0, rot=(0, -28, 0))


def decanter(p, c, mat="amberglass"):
    p.lathe(mat, [(0, 0), (0.044, 0), (0.050, 0.010), (0.046, 0.070), (0.018, 0.115), (0.014, 0.150), (0.022, 0.160), (0, 0.160)], c, 12, wob=lambda a, z: 1 + 0.05 * math.cos(a * 6) * (z < 0.08))
    p.ball("glass", (c[0], c[1], c[2] + 0.180), 0.020, 8, 5)


def tumbler(p, c, full=True):
    p.lathe("glass", [(0, 0), (0.030, 0), (0.034, 0.075), (0.031, 0.075), (0.028, 0.012), (0, 0.012)], c, 10)
    if full:
        p.lathe("amberglass", [(0.029, 0.030), (0, 0.031)], c, 10)


@prop("desk_office", "desk_boss")
def desk(p, kind):
    """2.5 m by 1 m. The first is a lawyer's desk that came with the lease. The second was chosen to be looked up at."""
    if kind == 0:
        p.slab("wood", (0, 0, 0.755), (0.98, 2.46, 0.050), 0.07, 0.010, 3, 4, "y")
        p.slab("wood", (0, 0, 0.722), (0.93, 2.40, 0.020), 0.05, 0.004, 1, 4, "y")
        p.slab("brass", (0.12, 0, 0.7805), (0.60, 1.02, 0.003), 0.03, 0.001, 1, 3)
        p.slab("hide", (0.12, 0, 0.7815), (0.585, 1.005, 0.0035), 0.025, 0.001, 1, 3)
        for s in (-1, 1):
            drawers(p, "wood", (0, s * 0.93, 0.38), (0.84, 0.46, 0.66), 3)
            p.box("walnut", (0, s * 0.93, 0.035), (0.86, 0.48, 0.07), 0.006, 1, grain="y")
            for q in (-1, 1):
                p.box("wood", (-0.425, s * 0.93 + q * 0.11, 0.40), (0.012, 0.17, 0.50), 0.005, 1, grain="z")
        p.box("wood", (-0.36, 0, 0.45), (0.03, 1.42, 0.50), 0.004, 1, grain="y")
        for q in (-0.46, 0, 0.46):
            p.box("wood", (-0.378, q, 0.45), (0.014, 0.40, 0.38), 0.006, 1, grain="z")
        banker_lamp(p, (-0.18, 0.92, 0.78), 160)
        phone(p, (0.05, -0.86, 0.78), 15)
        nameplate(p, (-0.36, 0.0, 0.78), 180)
        sheets(p, (0.10, 0.80, 0.78), 4, 6)
        sheets(p, (-0.16, -1.02, 0.78), 5, 3, mat="card")
        p.lathe("brass", [(0, 0), (0.036, 0), (0.038, 0.09), (0.034, 0.09), (0.032, 0.01), (0, 0.01)], (-0.30, -0.55, 0.78), 12)
        for a in range(4):
            p.tube(["navy", "red", "dark", "brass"][a], [(-0.30, -0.55, 0.79), (-0.30 + 0.03 * math.cos(a * 1.7), -0.55 + 0.03 * math.sin(a * 1.7), 0.93)], 0.004, 5)
        mug(p, (0.22, -0.62, 0.78), "green", True, 60)
    else:
        # A slab of black marble on two brass-bound blocks
        p.slab("marble", (0, 0, 0.752), (1.0, 2.48, 0.060), 0.02, 0.006, 2, 2, "y")
        p.box("brass", (0, 0, 0.716), (0.94, 2.42, 0.014), 0.002, 1)
        for s in (-1, 1):
            p.box("walnut", (0, s * 0.92, 0.38), (0.82, 0.46, 0.66), 0.006, 1, grain="z")
            for i in range(9):
                p.tube("walnut", [(-0.415, s * 0.92 - 0.205 + 0.051 * i, 0.07), (-0.415, s * 0.92 - 0.205 + 0.051 * i, 0.69)], 0.022, 6)
            for z in (0.055, 0.695):
                p.box("brass", (0, s * 0.92, z), (0.86, 0.50, 0.020), 0.004, 1)
            p.box("marble", (0, s * 0.92, 0.022), (0.88, 0.52, 0.044), 0.006, 1)
            for i in range(3):
                p.box("walnut", (0.415, s * 0.92, 0.17 + 0.205 * i), (0.016, 0.42, 0.19), 0.005, 1, grain="y")
                p.ball("brass", (0.435, s * 0.92, 0.17 + 0.205 * i), 0.016, 8, 5)
        p.box("walnut", (-0.30, 0, 0.42), (0.04, 1.40, 0.56), 0.004, 1, grain="y")
        p.lathe("brass", [(0, 0), (0.15, 0), (0.15, 0.012), (0.125, 0.018), (0, 0.018)], (-0.32, 0, 0.44), 24, (0, -90, 0))
        bull(p, (-0.352, 0, 0.36), 90, 0.9)
        # Its owner's things
        p.box("marble", (-0.24, 0.72, 0.796), (0.17, 0.34, 0.028), 0.005, 1)
        bull(p, (-0.24, 0.72, 0.810), 90, 1.25)
        banker_lamp(p, (-0.14, -0.96, 0.782), 170)
        decanter(p, (-0.24, -0.62, 0.782))
        tumbler(p, (-0.13, -0.56, 0.782))
        tumbler(p, (-0.30, -0.50, 0.782), False)
        p.lathe("glass", [(0, 0), (0.075, 0), (0.085, 0.032), (0.070, 0.032), (0.058, 0.010), (0, 0.010)], (0.12, 0.60, 0.782), 14)
        p.tube("walnut", [(0.10, 0.60, 0.806), (0.17, 0.665, 0.828)], 0.010, 7)       # a cigar, still lit
        p.ball("ledr", (0.10, 0.60, 0.806), 0.0095, 6, 4)
        p.slab("hide", (0.24, 0, 0.784), (0.44, 0.74, 0.004), 0.02, 0.001, 1, 3)
        sheets(p, (0.26, 0.25, 0.786), 1, 0)
        pen(p, (0.26, -0.25, 0.787), 10, "gold")
        phone(p, (0.06, -0.80, 0.782), 10)
        nameplate(p, (-0.38, 0.22, 0.782), 180)


# The boardroom table is laid from half-metre lengths, so it can be any size. 1.5 m wide.
@prop("table_end", "table_mid", "table_leg")
def table(p, kind):
    """Lengths run along X here. The end piece closes off the +X side."""
    if kind == 2:
        p.slab("walnut", (0, 0, 0.36), (0.30, 0.62, 0.62), 0.06, 0.006, 1, 3, "z")
        for z in (0.055, 0.665):
            p.slab("brass", (0, 0, z), (0.33, 0.65, 0.022), 0.07, 0.004, 1, 3)
        p.slab("dark", (0, 0, 0.022), (0.42, 0.86, 0.044), 0.08, 0.010, 1, 3)
        return
    e = 0.25
    if kind == 1:
        for y, w, m in ((0.44, 0.62, "wood"), (-0.44, 0.62, "wood"), (0, 0.17, "walnut")):
            p.box(m, (0, y, 0.755), (0.5, w, 0.046), 0)
        for s in (-1, 1):
            p.box("brass", (0, s * 0.107, 0.755), (0.5, 0.044, 0.0475), 0)
            p.box("walnut", (0, s * 0.735, 0.748), (0.5, 0.032, 0.032), 0)
        p.box("walnut", (0, 0, 0.715), (0.5, 1.36, 0.034), 0)
        return
    # Boat-shaped end: a flat ellipse cut across the length
    def arc(h, n=18, x=0.235):
        return [(-e + (x + e) * math.cos(a) ** 0.55 if abs(a) < PI / 2 else -e, h * math.sin(a)) for a in [-PI / 2 + PI * i / n for i in range(n + 1)]]
    p.prism("walnut", arc(0.751), 0.732, 0.764, 0.004, 1, "y")
    p.prism("wood", arc(0.735, x=0.215), 0.732, 0.778, 0.005, 2)
    p.prism("brass", arc(0.129, x=0.17), 0.76, 0.7788, 0, 1)
    p.prism("walnut", arc(0.085, x=0.126), 0.76, 0.7794, 0, 1)
    p.prism("walnut", arc(0.68, x=0.18), 0.698, 0.732, 0.004, 1)


@prop("table_kit")
def table_kit(p, kind):
    """What a long meeting leaves in the middle of the table."""
    for a in (0, 120, 240):
        with p.at((0, 0, 0), (0, 0, a)):
            p.box("dark", (0.085, 0, 0.020), (0.15, 0.062, 0.026), 0.012, 2, rot=(0, 5, 0), top=(0.9, 0.7))
            p.box("graphite", (0.10, 0, 0.0325), (0.085, 0.036, 0.004), 0, rot=(0, 5, 0))
    p.lathe("dark", [(0, 0), (0.062, 0), (0.062, 0.030), (0.045, 0.042), (0, 0.042)], seg=14)
    p.lathe("ledr", [(0.012, 0.0425), (0, 0.044)], seg=8)
    p.lathe("glass", [(0, 0), (0.050, 0), (0.056, 0.05), (0.036, 0.14), (0.034, 0.19), (0.044, 0.215), (0.040, 0.215), (0, 0.10)], (0.36, 0.0, 0), 14)
    for x, y in ((0.46, 0.055), (0.47, -0.05), (0.27, 0.06)):
        p.lathe("glass", [(0, 0), (0.026, 0), (0.030, 0.095), (0.027, 0.095), (0, 0.02)], (x, y, 0), 10)


@prop("notes_a", "notes_b", "notes_c")
def notes(p, kind):
    """One place at the boardroom table, facing the chair at +X."""
    if kind == 0:
        p.box("hide", (0, 0, 0.006), (0.31, 0.23, 0.012), 0.003, 1)
        p.box("paper", (0.004, 0, 0.013), (0.28, 0.20, 0.003), 0)
        pen(p, (0.0, 0.14, 0), 5, "brass")
    elif kind == 1:
        sheets(p, (0, 0, 0), 4, 9)
        paper_cup(p, (-0.10, 0.20, 0))
        pen(p, (0.02, 0.02, 0.03), 35, "red")
    else:
        laptop(p, 0)
        mug(p, (0.12, -0.24, 0), "white", True, 120)


@prop("round", "round_lunch")
def round_table(p, kind):
    p.lathe("graphite", [(0, 0), (0.27, 0), (0.27, 0.010), (0.10, 0.030), (0.036, 0.075), (0.030, 0.30), (0.036, 0.66), (0.11, 0.708), (0, 0.708)], seg=24)
    p.lathe("steel", [(0, 0.708), (0.487, 0.708), (0.493, 0.715), (0.493, 0.738), (0.489, 0.742), (0.0, 0.742)], seg=36)
    p.lathe("white", [(0.487, 0.740), (0.485, 0.7445), (0, 0.7445)], seg=36)
    t = 0.7445
    if kind == 0:
        paper_cup(p, (0.20, 0.12, t))
        paper_cup(p, (-0.16, 0.22, t), False)
        p.lathe("coffee", [(0.043, 0.0012), (0.037, 0.0016)], (0.05, -0.26, t), 16)     # a ring nobody wiped up
        # A paper, folded open at the share prices
        p.sheet("paper", lambda u, v: (-0.10 + (u - 0.5) * 0.36, -0.10 + (v - 0.5) * 0.29, t + 0.004 + 0.012 * abs(math.sin(u * PI * 2)) ** 0.6), 12, 2, 0.003)
        p.lathe("glass", [(0, 0), (0.030, 0), (0.030, 0.09), (0.020, 0.10), (0, 0.10)], (0.02, 0.05, t), 10)
    else:
        p.box("pink", (0.02, 0.02, t + 0.004), (0.30, 0.24, 0.008), 0)
        for s in (-1, 1):
            p.box("pink", (0.02 + s * 0.149, 0.02, t + 0.028), (0.003, 0.24, 0.05), 0)
            p.box("pink", (0.02, 0.02 + s * 0.119, t + 0.028), (0.30, 0.003, 0.05), 0)
        p.box("pink", (-0.19, 0.02, t + 0.125), (0.004, 0.24, 0.18), 0, rot=(0, -22, 0))
        for i, m in enumerate(["amberglass", "plum", "coffee", "pink", "mustard"]):
            c = (-0.07 + 0.09 * (i % 3), 0.075 - 0.10 * (i // 3), t + 0.022)
            ring = [(c[0] + 0.024 * math.cos(a), c[1] + 0.024 * math.sin(a), c[2]) for a in [TAU * k / 10 for k in range(10)]]
            p.tube("mustard", ring, 0.0155, 7, True)
            p.tube(m, [(x, y, z + 0.0055) for x, y, z in ring], 0.0125, 6, True)
        for q in ((0.26, -0.20), (-0.26, -0.22), (-0.22, 0.28)):
            mug(p, (q[0], q[1], t), p.rng.choice(["teal", "white", "mustard"]), True, p.rng.uniform(0, 360))
        p.box("paper", (0.20, 0.25, t + 0.002), (0.13, 0.13, 0.004), 0, rot=(0, 0, 30))


# ---------------------------------------------------------------- sofas

def sofa_feet(p, mat, hx, hy, r=0.024, h=0.075):
    for x in (-hx, hx):
        for y in (-hy, hy):
            p.lathe(mat, [(0, 0), (r * 0.7, 0), (r, h * 0.35), (r * 0.6, h * 0.6), (r * 1.25, h), (0, h)], (x, y, 0), 10)


@prop("sofa_club")
def sofa_club(p, kind):
    """Deep-buttoned club sofa: the back and arms are one roll of leather, studded at the ends."""
    # Plan of the roll: up one arm, along the back, down the other. Corners are rounded.
    hx, hy, r = 0.365, 0.850, 0.15
    path = [(0.44, -hy)] + [(-hx + r - r * math.sin(a), -hy + r - r * math.cos(a)) for a in [PI / 2 * i / 5 for i in range(6)]] + [(-hx + r - r * math.cos(a), hy - r + r * math.sin(a)) for a in [PI / 2 * i / 5 for i in range(6)]] + [(0.44, hy)]
    dense, acc = [], [0.0]
    for a, b in zip(path, path[1:]):
        n = max(1, round(math.dist(a, b) / 0.024))
        for i in range(n):
            dense.append((mix(a[0], b[0], i / n), mix(a[1], b[1], i / n)))
    dense.append(path[-1])
    for a, b in zip(dense, dense[1:]):
        acc.append(acc[-1] + math.dist(a, b))
    whole = acc[-1]
    # Section, from the seat up over the roll and down the outside. x is outward from the path.
    sec = [(-0.080, 0.36), (-0.081, 0.41), (-0.083, 0.46), (-0.087, 0.51), (-0.093, 0.56)] + [(0.010 - 0.112 * math.cos(a), 0.625 + 0.112 * math.sin(a)) for a in [mix(-0.30, PI + 0.70, i / 17) for i in range(18)]] + [(0.082, 0.48), (0.086, 0.30), (0.086, 0.10)]
    sl = [0.0]
    for a, b in zip(sec, sec[1:]):
        sl.append(sl[-1] + math.dist(a, b))
    verts, faces, uvs = [], [], []
    nb = round(whole / 0.21)
    for i, (x, y) in enumerate(dense):
        a, b = dense[max(0, i - 1)], dense[min(len(dense) - 1, i + 1)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        out = Vector((t.y, -t.x))
        if out.dot(Vector((x - 0.1, y))) < 0:
            out = -out
        for j, (o, z) in enumerate(sec):
            k = sl[j] / 0.56
            tuft = diamond(acc[i] / whole, k, nb, 1.5) if k < 1.0 else 1.0
            fade = smooth(1.08, 0.86, k) * smooth(0.0, 0.05, acc[i]) * smooth(0.0, 0.05, whole - acc[i])
            d = -0.046 * (1 - tuft) * fade
            c = Vector((0.010, 0.625)) if z > 0.57 else Vector((0.07, z))
            q = Vector((o, z))
            dirn = (q - c).normalized() if (q - c).length > 1e-5 else Vector((0, 0))
            q = q + dirn * d
            verts.append((x + out.x * q.x, y + out.y * q.x, q.y))
    m = len(sec)
    for u, v in buttons(nb, 1.5, 0.015, 0.985):
        i = min(range(len(acc)), key=lambda a: abs(acc[a] - u * whole))
        j = min(range(m), key=lambda a: abs(sl[a] - v * 0.56))
        p.ball("hide", verts[i * m + j], 0.011, 6, 4)
    for i in range(len(dense) - 1):
        for j in range(m - 1):
            f = [i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1]
            faces.append(f)
            uvs.append([(acc[q // m], sl[q % m]) for q in f])
    p.emit(verts, faces, "leather", uvs)
    for s in (-1, 1):                                  # scrolled fronts, with a row of studs
        loop = [(0.44, s * (hy + o), z) for o, z in sec]
        p.emit([(x + 0.0, y, z) for x, y, z in loop] + [(x + 0.012, mix(y, s * (hy + 0.015), 0.10), mix(z, 0.5, 0.05)) for x, y, z in loop], [[k, k + 1, k + 1 + m, k + m] if s < 0 else [k + m, k + 1 + m, k + 1, k] for k in range(m - 1)] + [list(range(m, 2 * m)) if s < 0 else list(range(2 * m - 1, m - 1, -1))], "leather")
        for k in range(3, m - 1):
            p.ball("brass", (0.449, s * (hy + sec[k][0] * 0.86 + 0.002), mix(sec[k][1], 0.6, 0.12)), 0.0085, 6, 4)
        p.ball("brass", (0.452, s * (hy + 0.018), 0.635), 0.020, 8, 5, 0.6, (0, 90, 0))
    p.box("leather", (0.04, 0, 0.225), (0.80, 1.66, 0.27), 0.02, 2, grain="y")
    for s in (-1, 1):
        p.box("leather", (0.06, s * (hy + 0.002), 0.245), (0.75, 0.155, 0.29), 0.01, 1)
    for y in (-0.515, 0, 0.515):
        p.cushion("leather", (0.085, y, 0.415), (0.72, 0.512, 0.15), 0.05, 0.022, 6, "hide", sag=0.012)
    sofa_feet(p, "walnut", 0.36, 0.86, 0.032, 0.09)


@prop("sofa_shell")
def sofa_shell(p, kind):
    """Lounge sofa: a curved velvet shell of fat channels on a brass plinth."""
    path, r = [], 0.34
    x0, y0 = -0.375, 0.875
    raw = [(0.34, -y0), (0.2, -y0)] + [(x0 + r - r * math.sin(a), -y0 + r - r * math.cos(a)) for a in [PI / 2 * i / 12 for i in range(13)]]
    raw += [(x, -y) for x, y in reversed(raw)]
    want = 0.108
    line, acc = [raw[0]], 0.0                          # even steps along the shell
    for a, b in zip(raw, raw[1:]):
        d = math.dist(a, b)
        t = want - acc
        while t <= d + 1e-6:
            line.append((mix(a[0], b[0], t / d), mix(a[1], b[1], t / d)))
            t += want
        acc = d - (t - want)
    n = len(line)
    for i, (x, y) in enumerate(line):
        a = abs(2 * i / (n - 1) - 1)
        h = 0.76 - 0.20 * smooth(0.45, 1.0, a)
        out = Vector((x - 0.10, y * 0.55)).normalized() * 0.03
        p.tube("velvet", [(x - out.x, y - out.y, 0.13), (x - out.x * 0.5, y - out.y * 0.5, 0.42), (x + out.x * 0.6, y + out.y * 0.6, h - 0.05), (x + out.x * 0.7, y + out.y * 0.7, h)], lambda t: 0.066 * (1 - 0.45 * smooth(0.86, 1.0, t)), 8, smooth_n=3)
        p.ball("velvet", (x + out.x * 0.7, y + out.y * 0.7, h - 0.002), 0.040, 8, 5, 0.6)
    outline = [(-0.36, -0.60), (-0.22, -0.80), (0.0, -0.86), (0.34, -0.86), (0.43, -0.74), (0.455, -0.4), (0.465, 0), (0.455, 0.4), (0.43, 0.74), (0.34, 0.86), (0.0, 0.86), (-0.22, 0.80), (-0.36, 0.60)]
    p.prism("velvet", outline, 0.12, 0.28, 0.02, 2, "y")
    p.prism("velvet", [(x * 0.985 + 0.003, y * 0.93) for x, y in outline], 0.275, 0.435, 0.055, 4, "y")
    p.prism("brass", [(x * 0.93, y * 0.95) for x, y in outline], 0.03, 0.12, 0.004, 1)
    p.prism("dark", [(x * 0.88, y * 0.92) for x, y in outline], 0.0, 0.03, 0)
    p.cushion("teal", (-0.10, -0.48, 0.585), (0.11, 0.38, 0.36), 0.052, 0.040, 6, "brass", (0, -30, 24))
    p.tube("mustard", [(-0.10, 0.34, 0.505), (-0.02, 0.70, 0.505)], 0.080, 14)


@prop("sofa_lobby")
def sofa_lobby(p, kind):
    """Lift lobby: square black cushions caged in chrome. Nobody has ever been comfortable on it."""
    for z in (0.13, 0.60):
        p.tube("chrome", [(0.42, -0.925, z), (-0.40, -0.925, z), (-0.44, -0.885, z), (-0.44, 0.885, z), (-0.40, 0.925, z), (0.42, 0.925, z)], 0.016, 8)
    p.tube("chrome", [(0.42, -0.925, 0.13), (0.42, 0.925, 0.13)], 0.016, 8)
    for x, y in ((0.42, -0.925), (0.42, 0.925), (-0.425, -0.912), (-0.425, 0.912)):
        p.tube("chrome", [(x, y, 0.0), (x, y, 0.60)], 0.016, 8)
    for s in (-1, 1):
        p.cushion("hide", (0.03, s * 0.42, 0.24), (0.74, 0.82, 0.18), 0.03, 0.010, 5, "graphite")
        p.cushion("hide", (0.03, s * 0.42, 0.385), (0.74, 0.82, 0.12), 0.03, 0.016, 5, "graphite")
        p.cushion("hide", (-0.35, s * 0.42, 0.50), (0.14, 0.82, 0.42), 0.035, 0.014, 5, "graphite")
        p.cushion("hide", (0.02, s * 0.855, 0.385), (0.78, 0.10, 0.44), 0.03, 0.006, 4, "graphite")
    # Somebody's evening paper and umbrella
    p.sheet("paper", lambda u, v: (0.08 + (v - 0.5) * 0.30, 0.36 + (u - 0.5) * 0.40, 0.464 + 0.018 * abs(math.sin(u * PI))), 10, 2, 0.006)
    p.tube("dark", [(0.36, -0.10, 0.475), (-0.18, -0.24, 0.485)], lambda t: 0.024 - 0.014 * abs(2 * t - 0.7), 7, smooth_n=0)
    p.tube("walnut", [(0.36, -0.10, 0.475), (0.43, -0.082, 0.475), (0.45, -0.050, 0.475), (0.42, -0.030, 0.475)], 0.009, 6, smooth_n=3)


# ----------------------------------------------------------- against the wall

BOOKS = ["red", "navy", "green", "mustard", "hide", "leather", "plum", "teal", "paper"]


def shelf_row(p, y0, y1, z, x, high, rng, look):
    """Fills one shelf with books, or something better than books."""
    y = y0 + 0.012
    run = rng.choice(look)
    while y < y1 - 0.03:
        if rng.random() < 0.09 and y1 - y > 0.24:
            for i in range(rng.randint(2, 4)):         # lying flat
                p.box(rng.choice(look), (x, y + 0.11, z + 0.018 + 0.034 * i), (0.17, 0.21, 0.031), 0.003, 1, rot=(0, 0, rng.uniform(-6, 6)))
            y += 0.235
            continue
        if rng.random() < 0.07:
            y += rng.uniform(0.05, 0.12)
            continue
        if rng.random() < 0.22:
            run = rng.choice(look)
        w = rng.uniform(0.020, 0.052)
        if y + w > y1 - 0.01:
            break
        h = min(high - 0.03, rng.uniform(0.24, 0.35))
        lean = rng.uniform(4, 11) if rng.random() < 0.06 else 0
        dx = rng.uniform(-0.012, 0.012)
        p.box(run, (x + dx, y + w / 2 + lean * 0.002, z + h / 2), (0.20, w * 0.95, h), 0, rot=(lean, 0, 0), open_bottom=True)
        if rng.random() < 0.55:
            for q in (0.18, 0.80):
                p.box("brass", (x + dx + 0.1005, y + w / 2 + lean * 0.002, z + h * q), (0.0015, w * 0.93, 0.010), 0, open_bottom=True)
        y += w + lean * 0.004


def oddity(p, c, k):
    """Things people put on shelves instead of reading."""
    x, y, z = c
    if k == 0:                                         # a bust of nobody in particular
        p.lathe("stone", [(0, 0), (0.050, 0), (0.050, 0.020), (0.026, 0.035), (0.030, 0.065), (0.075, 0.085), (0.080, 0.115), (0.034, 0.145), (0.028, 0.165), (0, 0.17)], (x, y, z), 12)
        p.ball("stone", (x + 0.004, y, z + 0.205), 0.043, 10, 7, 1.25)
        p.box("stone", (x + 0.047, y, z + 0.200), (0.018, 0.012, 0.022), 0.005, 1)
    elif k == 1:                                       # salesman of the year, 1987
        p.box("walnut", (x, y, z + 0.022), (0.085, 0.085, 0.044), 0.004, 1)
        p.lathe("gold", [(0, 0.044), (0.026, 0.044), (0.008, 0.070), (0.010, 0.105), (0.044, 0.150), (0.052, 0.215), (0.047, 0.215), (0.036, 0.155), (0, 0.13)], (x, y, z), 14)
        for s in (-1, 1):
            p.tube("gold", [(x, y + s * 0.047, z + 0.200), (x, y + s * 0.082, z + 0.190), (x, y + s * 0.070, z + 0.150), (x, y + s * 0.040, z + 0.142)], 0.0045, 5, smooth_n=2)
    elif k == 2:
        p.lathe("brass", [(0, 0), (0.055, 0), (0.050, 0.012), (0.010, 0.024), (0.008, 0.055), (0, 0.055)], (x, y, z), 12)
        p.ball("teal", (x, y, z + 0.145), 0.082, 14, 9)
        p.tube("brass", [(x + 0.094 * math.cos(a), y, z + 0.145 + 0.094 * math.sin(a)) for a in [mix(-1.9, 1.35, i / 12) for i in range(13)]], 0.004, 5)
        p.ball("mustard", (x + 0.030, y + 0.028, z + 0.165), 0.058, 8, 6, 0.9)
    elif k == 3:
        bull(p, (x, y, z), 0, 0.8)
    elif k == 4:                                       # a ship in a bottle
        with p.at((x, y, z + 0.055), (90, 0, 0)):
            p.lathe("greenglass", [(0, -0.12), (0.048, -0.12), (0.052, -0.10), (0.052, 0.04), (0.018, 0.085), (0.016, 0.125), (0, 0.125)], seg=12)
        p.box("walnut", (x, y + 0.03, z + 0.008), (0.09, 0.14, 0.016), 0.003, 1)
    else:                                              # a skull, for perspective
        p.ball("paper", (x - 0.008, y, z + 0.080), 0.058, 12, 8, 0.95)
        p.box("paper", (x + 0.030, y, z + 0.036), (0.052, 0.062, 0.050), 0.014, 2, top=(1.1, 1.25))
        for s in (-1, 1):
            p.ball("dark", (x + 0.043, y + s * 0.022, z + 0.075), 0.0145, 7, 5)
        p.box("dark", (x + 0.053, y, z + 0.053), (0.008, 0.010, 0.014), 0)


@prop("books_law", "books_mess")
def bookshelf(p, kind):
    """0.5 m deep, 2.5 m long, 2 m tall. One is bound by the yard; the other gets used."""
    rng = p.rng
    m = "walnut" if kind == 0 else "wood"
    p.box(m, (-0.215, 0, 1.0), (0.02, 2.44, 1.92), 0, grain="y")
    p.box(m, (0, 0, 0.045), (0.46, 2.46, 0.09), 0.006, 1, grain="y")
    p.box(m, (0, 0, 1.95), (0.47, 2.48, 0.035), 0.006, 1, grain="y")
    p.box(m, (0.01, 0, 1.985), (0.50, 2.50, 0.035), 0.012, 2, grain="y")
    bays = 3
    w = 2.44 / bays
    for i in range(bays + 1):
        p.box(m, (0, -1.22 + w * i, 1.02), (0.44, 0.032, 1.86), 0.003, 1, grain="z")
        if kind == 0:
            p.box("brass", (0.222, -1.22 + w * i, 1.02), (0.004, 0.010, 1.80), 0)
    for row in range(4):
        z = 0.09 + 0.462 * row
        for i in range(bays):
            y0, y1 = -1.22 + w * i + 0.018, -1.22 + w * (i + 1) - 0.018
            if row:
                p.box(m, (0, (y0 + y1) / 2, z - 0.012), (0.42, y1 - y0, 0.024), 0, grain="y")
            odd = (row * 3 + i * 5 + kind * 2) % 7
            if odd < 3 and row:
                k = (row + i * 2 + kind * 3) % 6
                oddity(p, (0.10, y1 - 0.12, z), k)
                y1 -= 0.25
            look = [["leather", "green"], ["navy", "leather"], ["hide", "leather"], ["green", "hide"]][row] if kind == 0 else BOOKS
            shelf_row(p, y0, y1, z, 0.09, 0.43, rng, look)
    if kind == 0:                                      # tops are what the overhead camera sees most
        oddity(p, (0.05, -0.86, 2.0), 0)
        oddity(p, (0.05, 0.92, 2.0), 1)
        p.tube("paper", [(0.06, -0.25, 2.03), (0.02, 0.38, 2.03)], 0.028, 8)
        p.tube("paper", [(-0.02, -0.20, 2.03), (-0.05, 0.42, 2.03)], 0.026, 8)
    else:
        for y, a in ((-0.95, 4), (-0.52, -7)):
            p.box("card", (-0.02, y, 2.13), (0.38, 0.33, 0.25), 0.004, 1, rot=(0, 0, a))
            p.box("white", (-0.02, y, 2.235), (0.40, 0.35, 0.06), 0.005, 1, rot=(0, 0, a))
        sheets(p, (0.0, 0.25, 2.0), 7, 8)
        for i in range(5):
            p.box(BOOKS[i], (0.0, 0.85, 2.02 + 0.036 * i), (0.20, 0.27, 0.034), 0.003, 1, rot=(0, 0, rng.uniform(-14, 14)))


@prop("cabinet")
def cabinet(p, kind):
    """Three filing cabinets. Someone left in a hurry."""
    rng = p.rng
    for i, y in enumerate((-0.485, 0, 0.485)):
        p.box("grey", (-0.01, y, 0.90), (0.44, 0.47, 1.78), 0.008, 1, grain="z")
        for k in range(5):
            z = 0.045 + 0.348 * k + 0.174
            out = 0.27 if (i, k) == (2, 4) else 0.0
            p.box("grey", (0.222 + out, y, z), (0.022, 0.44, 0.330), 0.006, 1)
            p.box("steel", (0.242 + out, y, z - 0.03), (0.018, 0.13, 0.020), 0.005, 1)
            p.box("steel", (0.235 + out, y, z + 0.055), (0.006, 0.10, 0.045), 0.002, 1)
            p.box("paper", (0.2385 + out, y, z + 0.055), (0.002, 0.085, 0.032), 0)
            if out:
                for s in (-1, 1):
                    p.box("grey", (0.09 + out / 2, y + s * 0.205, z - 0.02), (0.30, 0.006, 0.24), 0)
                p.box("grey", (0.09 + out / 2, y, z - 0.13), (0.30, 0.41, 0.006), 0)
                for q in range(11):
                    p.box(rng.choice(["card", "card", "note", "pink", "paper"]), (0.235 + 0.021 * q, y + rng.uniform(-0.01, 0.01), z - 0.005 + rng.uniform(-0.02, 0.03)), (0.006, 0.36, 0.25), 0, rot=(0, rng.uniform(-9, 9), 0))
        p.cyl("chrome", (0.236, y + 0.19, 1.74), 0.011, 0.012, 8, 0.002, (0, 90, 0))
    for y, h, a in ((-0.52, 0.24, 5), (-0.12, 0.24, -8)):
        p.box("card", (-0.02, y, 1.79 + h / 2), (0.36, 0.32, h), 0.004, 1, rot=(0, 0, a))
        p.box("white", (-0.02, y, 1.79 + h - 0.02), (0.38, 0.34, 0.055), 0.005, 1, rot=(0, 0, a))
        p.box("dark", (0.165, y, 1.79 + h * 0.45), (0.004, 0.07, 0.022), 0, rot=(0, 0, a))
    p.lathe("dark", [(0, 0), (0.085, 0), (0.080, 0.014), (0.014, 0.026), (0.012, 0.13), (0, 0.13)], (-0.02, 0.48, 1.79), 12)
    for r in (0.055, 0.095, 0.13):                     # desk fan
        p.tube("steel", [(0.045 - 0.10 * r, 0.48 + r * math.cos(a), 1.95 + r * math.sin(a)) for a in [TAU * k / 14 for k in range(14)]], 0.003, 4, True)
    for k in range(4):
        with p.at((0.01, 0.48, 1.95), (90 * k, 0, 0)):
            p.box("teal", (0, 0.055, 0), (0.004, 0.09, 0.055), 0, rot=(0, 24, 0))
    p.cyl("dark", (-0.02, 0.48, 1.95), 0.035, 0.08, 10, 0.008, (0, 90, 0))


@prop("credenza")
def credenza(p, kind):
    """Slatted sideboard, 2 m long, with the coffee the meeting runs on."""
    p.box("walnut", (0, 0, 0.50), (0.44, 1.94, 0.70), 0.008, 2, grain="y")
    p.slab("walnut", (0, 0, 0.868), (0.49, 2.0, 0.034), 0.02, 0.006, 2, 2, "y")
    for i in range(46):
        p.box("walnut", (0.226, -0.932 + 0.0414 * i, 0.50), (0.016, 0.026, 0.62), 0.005, 1, grain="z")
    for y in (-0.03, 0.03):
        p.cyl("brass", (0.238, y, 0.55), 0.020, 0.014, 12, 0.003, (0, 90, 0))
    for y in (-0.85, 0.85):
        for x in (-0.17, 0.17):
            p.tube("brass", [(x, y, 0.16), (x * 1.12, y * 1.02, 0.0)], lambda t: 0.018 - 0.007 * t, 8)
    t = 0.885
    p.slab("steel", (0, -0.45, t + 0.008), (0.34, 0.62, 0.012), 0.05, 0.004, 1, 3)
    p.lathe("chrome", [(0, 0), (0.066, 0), (0.070, 0.02), (0.066, 0.17), (0.040, 0.22), (0.036, 0.25), (0, 0.27)], (-0.03, -0.64, t + 0.014), 14)
    p.tube("dark", [(0.03, -0.64, t + 0.21), (0.085, -0.64, t + 0.20), (0.080, -0.64, t + 0.10), (0.036, -0.64, t + 0.08)], 0.009, 6, smooth_n=2)
    for i in range(6):
        p.lathe("white", [(0, 0), (0.022, 0), (0.036, 0.050), (0.033, 0.050), (0, 0.008)], (-0.08 + 0.085 * (i % 3), -0.42 + 0.10 * (i // 3), t + 0.014), 10)
    sheets(p, (0.02, 0.25, t), 6, 2, mat="card")
    p.lathe("greenglass", [(0, 0), (0.05, 0), (0.105, 0.045), (0.100, 0.048), (0.04, 0.012), (0, 0.012)], (0.0, 0.62, t), 16)
    for i in range(9):
        a = i * 2.4
        p.ball("white" if i % 3 else "red", (0.05 * math.cos(a) * (i / 9), 0.62 + 0.05 * math.sin(a) * (i / 9), t + 0.028), 0.014, 6, 4)


def bottle(p, c, k):
    m = ["amberglass", "greenglass", "glass", "amberglass", "dark"][k % 5]
    prof = [
        [(0, 0), (0.036, 0), (0.038, 0.01), (0.038, 0.16), (0.014, 0.20), (0.013, 0.27), (0.017, 0.275), (0.017, 0.29), (0, 0.29)],
        [(0, 0), (0.038, 0), (0.040, 0.012), (0.039, 0.14), (0.016, 0.235), (0.014, 0.31), (0, 0.31)],
        [(0, 0), (0.044, 0), (0.046, 0.01), (0.044, 0.12), (0.016, 0.155), (0.015, 0.215), (0.021, 0.22), (0.021, 0.25), (0, 0.25)],
        [(0, 0), (0.050, 0), (0.054, 0.02), (0.046, 0.10), (0.018, 0.14), (0.016, 0.19), (0.026, 0.20), (0.026, 0.225), (0, 0.23)],
        [(0, 0), (0.033, 0), (0.034, 0.19), (0.013, 0.225), (0.012, 0.29), (0, 0.29)],
    ][k % 5]
    p.lathe(m, prof, c, 9)
    r = prof[2][0]
    p.lathe(["paper", "mustard", "navy", "red", "paper"][k % 5], [(r + 0.0012, 0.045), (r + 0.0012, 0.105)], c, 9)


@prop("bar_short", "bar_long")
def bar(p, kind):
    """Fluted front, marble top, brass rail. 2 m in the boss's office, 3 m in the lounge."""
    rng = p.rng
    L = (2.0, 3.0)[kind]
    n = round((L - 0.06) / 0.062)
    p.box("walnut", (-0.03, 0, 0.47), (0.40, L - 0.04, 0.82), 0.004, 1, grain="z")
    for i in range(n + 1):
        y = -(L - 0.08) / 2 + (L - 0.08) * i / n
        p.tube("walnut", [(0.172, y, 0.10), (0.172, y, 0.86)], 0.027, 6, cap=False)
    p.box("dark", (-0.03, 0, 0.05), (0.42, L - 0.06, 0.10), 0.004, 1)
    p.box("brass", (0.0, 0, 0.872), (0.47, L - 0.01, 0.014), 0.003, 1)
    p.slab("marble", (0, 0, 0.900), (0.50, L, 0.042), 0.03, 0.008, 2, 3, "y")
    p.tube("brass", [(0.245, -L / 2 + 0.05, 0.155), (0.245, L / 2 - 0.05, 0.155)], 0.015, 8)
    for i in range(3 + kind):
        y = mix(-L / 2 + 0.14, L / 2 - 0.14, i / (2 + kind))
        p.tube("brass", [(0.17, y, 0.155), (0.245, y, 0.155)], 0.010, 6)
    t = 0.921
    for i in range(6 + 4 * kind):
        bottle(p, (-0.16 + 0.055 * (i % 2), -L / 2 + 0.18 + 0.105 * i, t), rng.randint(0, 4))
    y = L / 2 - 0.30                                   # ice bucket with something open in it
    p.lathe("chrome", [(0, 0), (0.075, 0), (0.100, 0.17), (0.106, 0.175), (0.096, 0.175), (0.075, 0.03), (0, 0.03)], (-0.06, y, t), 16)
    with p.at((-0.06, y, t + 0.03), (16, -12, 0)):
        p.lathe("greenglass", [(0, 0), (0.042, 0), (0.042, 0.14), (0.016, 0.22), (0.014, 0.25)], seg=10)
        p.lathe("gold", [(0.017, 0.215), (0.0165, 0.29), (0, 0.295)], seg=10)
    for i in range(7):
        p.box("glass", (-0.06 + rng.uniform(-0.06, 0.06), y + rng.uniform(-0.06, 0.06), t + 0.155), (0.03, 0.03, 0.03), 0.004, 1, rot=(rng.uniform(0, 90), rng.uniform(0, 90), 0))
    for i in range(3):                                 # coupes, one tipped over
        c = (0.12, y - 0.24 - 0.12 * i, t)
        rot = (0, 0, 0) if i < 2 else (0, 97, 60)
        with p.at((c[0], c[1], c[2] + (0.042 if i == 2 else 0)), rot):
            p.lathe("glass", [(0, 0), (0.030, 0), (0.028, 0.004), (0.004, 0.010), (0.004, 0.080), (0.030, 0.095), (0.043, 0.125), (0.040, 0.125), (0, 0.095)], seg=12)
    p.lathe("chrome", [(0, 0), (0.030, 0), (0.042, 0.11), (0.040, 0.125), (0.024, 0.155), (0.020, 0.185), (0, 0.19)], (0.06, -0.10, t), 12)
    p.ball("banana", (0.15, 0.06, t + 0.026), 0.026, 9, 6, 1.15, (90, 0, 30))
    p.ball("banana", (0.10, 0.10, t + 0.026), 0.026, 9, 6, 1.15, (90, 0, 100))


@prop("counter")
def counter(p, kind):
    """Break-room kitchenette, 3 m by 1 m: sink, coffee, and a rota nobody follows."""
    rng = p.rng
    p.box("dark", (-0.03, 0, 0.05), (0.86, 2.92, 0.10), 0)
    p.box("white", (-0.02, 0, 0.48), (0.92, 2.96, 0.77), 0.004, 1)
    for i in range(5):
        y = -1.184 + 0.592 * i
        p.box("teal", (0.448, y, 0.475), (0.020, 0.578, 0.74), 0.005, 1)
        p.box("brass", (0.466, y + (0.22 if i % 2 else -0.22), 0.72), (0.014, 0.016, 0.15), 0.005, 1)
    # Worktop in four pieces, leaving a hole for the sink
    sy, sw, sd = 0.72, 0.50, 0.40
    for c, s in (((0, -0.515, 0.885), (1.0, 1.97, 0.040)), ((0, 1.235, 0.885), (1.0, 0.53, 0.040)), ((0.36, sy, 0.885), (0.28, sw, 0.040)), ((-0.34, sy, 0.885), (0.32, sw, 0.040))):
        p.box("stone", c, s, 0, grain="y")
    for x, y, a, b in ((0.21, sy, 0.012, sw), (-0.17, sy, 0.012, sw), (0.02, sy - sw / 2, sd, 0.012), (0.02, sy + sw / 2, sd, 0.012)):
        p.box("steel", (x, y, 0.815), (a, b, 0.185), 0.002, 1)
    p.box("steel", (0.02, sy, 0.725), (sd, sw, 0.012), 0)
    p.cyl("dark", (0.02, sy, 0.733), 0.026, 0.006, 10, 0.001)
    p.tube("chrome", [(-0.26, sy, 0.905), (-0.26, sy, 1.12), (-0.20, sy, 1.19), (-0.10, sy, 1.17), (-0.07, sy, 1.09)], 0.013, 8, smooth_n=3)
    p.tube("chrome", [(-0.26, sy + 0.05, 0.915), (-0.26, sy + 0.13, 0.945)], 0.008, 6)
    mug(p, (0.06, sy + 0.12, 0.735), "mustard", False, 40)
    p.lathe("white", [(0, 0), (0.07, 0), (0.10, 0.02), (0.095, 0.02), (0, 0.006)], (-0.04, sy - 0.08, 0.745), 14, (8, 6, 0))
    t = 0.905
    # Espresso machine
    p.box("chrome", (-0.20, -0.95, t + 0.19), (0.40, 0.56, 0.36), 0.02, 2)
    p.box("dark", (0.045, -0.95, t + 0.028), (0.18, 0.54, 0.056), 0.008, 1)
    p.box("steel", (0.055, -0.95, t + 0.060), (0.15, 0.50, 0.006), 0)
    p.box("red", (0.010, -0.95, t + 0.300), (0.05, 0.56, 0.12), 0.012, 2)
    for y in (-1.08, -0.82):
        p.cyl("chrome", (0.05, y, t + 0.215), 0.035, 0.05, 12)
        p.tube("dark", [(0.08, y, t + 0.205), (0.20, y, t + 0.195)], 0.013, 7)
        p.lathe("white", [(0, 0), (0.020, 0), (0.032, 0.045), (0.029, 0.045), (0, 0.01)], (0.06, y, t + 0.063), 10)
    for i in range(8):
        p.lathe("white", [(0, 0), (0.020, 0), (0.032, 0.045), (0.029, 0.045), (0, 0.01)], (-0.30 + 0.09 * (i // 4), -1.12 + 0.11 * (i % 4), t + 0.37), 10)
    for i in range(3):
        p.box("ledg" if i else "ledr", (0.037, -1.12 + 0.03 * i, t + 0.30), (0.004, 0.014, 0.014), 0)
    # Microwave
    p.box("white", (-0.22, -0.25, t + 0.14), (0.38, 0.52, 0.28), 0.012, 1)
    p.box("dark", (-0.027, -0.20, t + 0.14), (0.010, 0.36, 0.22), 0.004, 1)
    p.box("chrome", (-0.010, -0.405, t + 0.14), (0.016, 0.018, 0.20), 0.005, 1)
    p.box("ledg", (-0.028, -0.455, t + 0.215), (0.006, 0.06, 0.020), 0)
    sheets(p, (-0.22, -0.25, t + 0.28), 3, 12)
    # Fruit bowl: two apples and the bananas everyone avoids
    p.lathe("walnut", [(0, 0), (0.06, 0), (0.14, 0.060), (0.133, 0.063), (0.05, 0.014), (0, 0.014)], (0.10, 0.22, t), 16)
    for i in range(4):
        p.tube("banana", [(0.02 + 0.026 * i, 0.12, t + 0.075), (0.04 + 0.030 * i, 0.20, t + 0.050 + 0.006 * i), (0.03 + 0.030 * i, 0.29, t + 0.070)], lambda u: 0.004 + 0.013 * math.sin(PI * min(1, u * 0.94 + 0.03)) ** 0.5, 6, smooth_n=3)
    p.ball("red", (0.16, 0.18, t + 0.062), 0.034, 10, 7, 0.92)
    p.ball("green", (0.17, 0.26, t + 0.060), 0.033, 10, 7, 0.92)
    # Drying rack
    for k in range(7):
        p.tube("steel", [(-0.30, 1.10 + 0.045 * k, t + 0.01), (-0.30, 1.10 + 0.045 * k, t + 0.09), (0.02, 1.10 + 0.045 * k, t + 0.09), (0.02, 1.10 + 0.045 * k, t + 0.01)], 0.0035, 4)
    for k in range(4):
        p.lathe("white", [(0, 0), (0.05, 0.004), (0.095, 0.016), (0.090, 0.018), (0, 0.008)], (-0.14, 1.115 + 0.045 * k, t + 0.105), 14, (84, 0, 0))
    p.box("green", (0.32, 0.98, t + 0.012), (0.075, 0.11, 0.024), 0.008, 1, rot=(0, 0, 20))


# ----------------------------------------------------------- machines and stores

@prop("copier", "copier_jam")
def copier(p, kind):
    """The office copier. It has jammed, and it knows whose fault that is."""
    p.box("cream", (0, 0, 0.42), (0.68, 0.66, 0.76), 0.014, 2)
    p.box("dark", (0, 0, 0.025), (0.62, 0.60, 0.05), 0)
    for i in range(3):
        z = 0.15 + 0.155 * i
        p.box("white", (0.345, 0, z), (0.018, 0.62, 0.145), 0.006, 1)
        p.box("dark", (0.352, 0, z + 0.045), (0.012, 0.22, 0.026), 0.004, 1)
        p.box("ledb" if i < 2 else "ledr", (0.3555, 0.26, z + 0.045), (0.003, 0.02, 0.010), 0)
    p.box("dark", (0.03, 0.0, 0.665), (0.64, 0.60, 0.13), 0)
    p.box("cream", (0.0, 0, 0.80), (0.70, 0.68, 0.14), 0.014, 2)
    p.box("graphite", (0.36, -0.06, 0.88), (0.17, 0.44, 0.030), 0.008, 1, rot=(0, 18, 0))
    p.sheet("screen", lambda u, v: Vector((0.415, -0.17 + 0.18 * u, 0.881)) + Vector((-0.095, 0, 0.031)) * v, 1, 1, uv="unit")
    for i in range(4):
        for j in range(3):
            p.box("white", (0.40 - 0.026 * i, 0.055 + 0.028 * j, 0.889 + 0.0085 * i), (0.018, 0.020, 0.010), 0, rot=(0, 18, 0), open_bottom=True)
    p.box("ledg" if kind == 0 else "ledr", (0.375, -0.225, 0.896), (0.030, 0.030, 0.012), 0.004, 1, rot=(0, 18, 0))
    p.box("cream", (0.0, -0.42, 0.70), (0.36, 0.22, 0.012), 0.004, 1, rot=(14, 0, 0))     # catch tray
    if kind == 0:
        p.box("cream", (-0.02, 0, 0.94), (0.60, 0.66, 0.13), 0.02, 2)
        p.box("dark", (0.02, 0.02, 1.008), (0.32, 0.46, 0.006), 0)
        p.box("cream", (0.02, 0.13, 1.045), (0.33, 0.30, 0.012), 0.004, 1, rot=(-13, 0, 0))
        sheets(p, (0.02, 0.10, 1.045), 2, 1, (0.21, 0.297))
        sheets(p, (0.0, -0.42, 0.71), 3, 5, (0.297, 0.21))
    else:
        p.box("glass", (-0.03, 0, 0.873), (0.42, 0.54, 0.008), 0)
        with p.at((-0.31, 0, 0.90), (0, -62, 0)):
            p.box("cream", (0.29, 0, 0.03), (0.60, 0.66, 0.07), 0.016, 2)
            p.box("white", (0.29, 0, -0.008), (0.54, 0.60, 0.010), 0)
        for k in range(3):                             # sheets concertinaed out of the side
            p.sheet("paper", lambda u, v: (-0.10 + 0.09 * k + 0.21 * u, -0.33 - 0.26 * v, 0.72 - 0.05 * v + 0.022 * math.sin(v * 25 + k) - 0.01 * k), 1, 14, 0.002)
        for i in range(8):
            a = p.rng.uniform(0, TAU)
            p.ball("paper", (0.0 + 0.30 * math.cos(a), -0.40 + 0.07 * math.sin(a), 0.030), 0.034, 6, 4)
        p.box("note", (0.02, 0.10, 0.879), (0.10, 0.10, 0.003), 0, rot=(0, 0, 12))
        p.box("note", (0.345, 0.12, 0.72), (0.004, 0.14, 0.09), 0)


SNACKS = ["red", "mustard", "teal", "orange", "plum", "green", "navy", "pink"]


@prop("vend_snack", "vend_cola")
def vending(p, kind):
    """0.95 m square, 1.9 m tall."""
    rng = p.rng
    body = ("dark", "red")[kind]
    p.box("dark", (0, 0, 0.04), (0.86, 0.86, 0.08), 0)
    p.box(body, (-0.40, 0, 0.98), (0.10, 0.92, 1.82), 0.008, 1)
    for s in (-1, 1):
        p.box(body, (0.0, s * 0.445, 0.98), (0.88, 0.03, 1.82), 0.008, 1)
    p.box(body, (0, 0, 1.87), (0.90, 0.92, 0.05), 0.012, 2)
    p.box(body, (0, 0, 0.20), (0.88, 0.90, 0.26), 0.008, 1)
    if kind == 0:
        p.box(body, (0.0, -0.33, 1.08), (0.88, 0.24, 1.56), 0.008, 1)
        p.box("cold", (-0.30, 0.10, 1.10), (0.01, 0.62, 1.44), 0)
        p.box("vend", (0.40, 0.10, 1.80), (0.06, 0.62, 0.075), 0.006, 1)
        for r in range(5):
            z = 0.46 + 0.265 * r
            p.box("steel", (0.05, 0.10, z), (0.66, 0.62, 0.012), 0)
            for c in range(6):
                y = -0.15 + 0.10 * c
                m = SNACKS[(r * 3 + c * (r + 1)) % 8]
                gone = rng.random() < 0.18
                for d in range(3):
                    if gone and d == 0:
                        continue
                    h = 0.15 if r > 1 else 0.19
                    if r < 2:
                        p.lathe(m, [(0, 0), (0.030, 0), (0.030, 0.12), (0.012, 0.16), (0.012, 0.18), (0, 0.18)], (0.30 - 0.12 * d, y, z + 0.006), 7)
                    else:
                        p.box(m, (0.31 - 0.10 * d, y, z + 0.006 + h / 2), (0.028, 0.074, h), 0.010, 1, rot=(0, -5, 0))
                p.tube("steel", [(0.385, y - 0.03, z + 0.012), (0.385, y + 0.03, z + 0.012)], 0.003, 4)
        p.box("chrome", (0.425, 0.10, 0.405), (0.02, 0.64, 0.02), 0)
        p.box("chrome", (0.425, 0.10, 1.755), (0.02, 0.64, 0.02), 0)
        p.box("dark", (0.443, 0.08, 0.22), (0.014, 0.52, 0.16), 0.006, 1)
        p.box("steel", (0.443, -0.33, 1.28), (0.012, 0.16, 0.34), 0.004, 1)
        for i in range(4):
            for j in range(3):
                p.box("white", (0.452, -0.375 + 0.042 * j, 1.17 + 0.042 * i), (0.010, 0.030, 0.030), 0.003, 1)
        p.box("ledr", (0.451, -0.33, 1.385), (0.006, 0.12, 0.040), 0)
        p.box("dark", (0.446, -0.33, 0.90), (0.010, 0.10, 0.12), 0.004, 1)
    else:
        p.box("cold", (0.415, 0.09, 1.16), (0.03, 0.64, 1.28), 0.006, 1)
        p.box("chrome", (0.42, 0.09, 1.16), (0.02, 0.69, 1.33), 0.006, 1)
        p.box(body, (0.40, -0.35, 1.16), (0.08, 0.20, 1.56), 0.006, 1)
        # One huge bottle on the lit panel, sweating
        p.sheet("red", lambda u, v: (0.433 + 0.020 * math.sin(PI * u), 0.09 + (u - 0.5) * 2 * mix(0.135, 0.045, smooth(0.52, 0.80, v)), 0.62 + 1.05 * v), 6, 14)
        p.sheet("white", lambda u, v: (0.437 + 0.020 * math.sin(PI * u), 0.09 + (u - 0.5) * 0.262, 0.86 + 0.16 * v + 0.030 * math.sin(u * TAU)), 8, 1)
        for i in range(5):
            p.box("white", (0.443, -0.35, 1.52 - 0.085 * i), (0.012, 0.13, 0.058), 0.005, 1)
            p.box(SNACKS[i], (0.450, -0.35, 1.52 - 0.085 * i), (0.003, 0.11, 0.040), 0)
        p.box("dark", (0.443, 0.09, 0.30), (0.014, 0.40, 0.16), 0.006, 1)
        p.box("steel", (0.443, -0.35, 0.96), (0.012, 0.10, 0.14), 0.004, 1)
    # Vents and what has been lobbed up on top
    for i in range(9):
        p.box("rubber", (-0.30 + 0.045 * i, 0, 1.896), (0.018, 0.62, 0.006), 0)
    can(p, (0.25, 0.30, 1.925), "red", (90, 0, 40))
    p.ball("orange", (-0.24, -0.34, 1.93), 0.036, 10, 7)


@prop("rack_a", "rack_b")
def rack(p, kind):
    """Two server cabinets side by side, 1 m deep, 1.5 m long. Cables run end to end across the tops."""
    rng = p.rng
    for y in (-0.375, 0.375):
        p.box("dark", (0, y, 0.03), (0.92, 0.70, 0.06), 0)
        for s in (-1, 1):
            p.box("dark", (0, y + s * 0.355, 1.03), (0.96, 0.024, 1.98), 0.004, 1)
            for x in (-0.45, 0.45):
                p.box("graphite", (x, y + s * 0.325, 1.03), (0.03, 0.036, 1.92), 0)
        p.box("dark", (0, y, 2.035), (0.98, 0.735, 0.035), 0.008, 1)
        for face in (-1, 1):                           # both long sides show, whichever way it stands
            z = 0.10
            while z < 1.90:
                u = rng.choice([1, 1, 2, 2, 4])
                h = 0.0445 * u
                if z + h > 1.96:
                    break
                m = rng.choice(["graphite", "graphite", "steel", "dark"])
                inset = rng.uniform(0.0, 0.012)
                p.box(m, (face * (0.435 - inset), y, z + h / 2), (0.03, 0.60, h - 0.005), 0)
                if u == 2:
                    for q in range(6):
                        p.box("dark", (face * (0.451 - inset), y - 0.20 + 0.074 * q, z + h / 2), (0.006, 0.062, h - 0.018), 0)
                        if rng.random() < 0.6:
                            p.box("ledg" if rng.random() < 0.7 else "ledb", (face * (0.456 - inset), y - 0.18 + 0.074 * q, z + 0.016), (0.004, 0.010, 0.007), 0)
                elif u == 1:
                    for q in range(rng.randint(2, 9)):
                        p.box(rng.choice(["ledb", "ledb", "ledg"]), (face * (0.452 - inset), y - 0.22 + 0.034 * q, z + h / 2), (0.004, 0.014, 0.010), 0)
                else:
                    p.box("dark", (face * (0.452 - inset), y - 0.05, z + h / 2), (0.006, 0.36, h * 0.72), 0)
                    p.box("ledb", (face * (0.454 - inset), y + 0.21, z + h * 0.7), (0.006, 0.05, 0.018), 0)
                z += h
            for k in range(3):                         # patch leads
                a, b = rng.uniform(0.3, 1.0), rng.uniform(1.1, 1.8)
                s = rng.choice([-1, 1])
                p.tube(rng.choice(["navy", "mustard", "red", "teal"]), [(face * 0.455, y + rng.uniform(-0.2, 0.2), a), (face * 0.500, y + s * 0.27, mix(a, b, 0.3)), (face * 0.500, y + s * 0.28, mix(a, b, 0.7)), (face * 0.455, y + rng.uniform(-0.2, 0.2), b)], 0.006, 3, smooth_n=2)
        for fx in (-0.27, 0.27):                       # fans in the roof
            for fy in (-0.17, 0.17):
                c = (fx, y + fy, 2.053)
                p.lathe("rubber", [(0.125, 0), (0.125, 0.004), (0, 0.004)], c, 18)
                for r in (0.060, 0.118):
                    p.tube("steel", [(c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] + 0.010) for a in [TAU * k / 14 for k in range(14)]], 0.0045, 3, True)
                for a in (0, 90):
                    with p.at(c, (0, 0, a + 45)):
                        p.box("steel", (0, 0, 0.008), (0.24, 0.006, 0.004), 0)
    # Cable ladder and its bundle, continuous from one unit to the next
    for x in (-0.105, 0.105):
        p.box("steel", (x, 0, 2.105), (0.010, 1.5, 0.045), 0)
    for k in range(5):
        p.box("steel", (0, -0.60 + 0.30 * k, 2.088), (0.21, 0.022, 0.008), 0)
    cols = ["navy", "teal", "mustard", "navy", "red", "dark", "teal"]
    for i, m in enumerate(cols):
        x = -0.078 + 0.026 * i
        p.tube(m, [(x, -0.75, 2.104), (x + 0.006, -0.35, 2.106 + 0.006 * (i % 2)), (x - 0.006, 0.05, 2.104), (x + 0.004, 0.42, 2.107), (x, 0.75, 2.104)], 0.0105, 5, smooth_n=2, cap=False)
    if kind == 1:                                      # someone left a coffee up here. Of all places.
        paper_cup(p, (-0.36, 0.05, 2.053))
        p.box("card", (0.36, -0.36, 2.10), (0.20, 0.30, 0.10), 0.003, 1, rot=(0, 0, 12))


def carton(p, c, s, a=0, label=True, open_top=False):
    with p.at(c, (0, 0, a)):
        if open_top:
            p.box("card", (0, 0, 0.004), (s[0], s[1], 0.008), 0)
            for q in (-1, 1):
                p.box("card", (q * s[0] / 2, 0, s[2] / 2), (0.007, s[1], s[2]), 0, grain="y")
                p.box("card", (0, q * s[1] / 2, s[2] / 2), (s[0], 0.007, s[2]), 0)
                p.box("card", (q * (s[0] / 2 + 0.075), 0, s[2] - 0.045), (0.18, s[1] * 0.98, 0.005), 0, rot=(0, q * 32, 0), grain="y")
                p.box("card", (0, q * (s[1] / 2 + 0.085), s[2] + 0.018), (s[0] * 0.98, 0.18, 0.005), 0, rot=(q * 16, 0, 0))
        else:
            p.box("card", (0, 0, s[2] / 2), s, 0.006, 1)
            p.box("tape", (0, 0, s[2] / 2), (s[0] + 0.0015, 0.05, s[2] + 0.0015), 0)
        if label:
            p.box("paper", (s[0] / 2 + 0.003, s[1] * 0.22, s[2] * 0.6), (0.002, 0.11, 0.075), 0)


@prop("shelf_a", "shelf_b", "shelf_c")
def shelf(p, kind):
    """Steel racking, 1 m deep, 1.5 m long, 2 m tall, and what a company can't bring itself to throw out."""
    rng = p.rng
    levels = (0.10, 0.74, 1.38, 1.97)
    for x in (-0.46, 0.46):
        for y in (-0.72, 0.72):
            p.box("navy", (x, y, 1.0), (0.05, 0.035, 2.0), 0.004, 1)
            for k in range(12):
                p.box("rubber", (x + math.copysign(0.026, x), y, 0.16 + 0.155 * k), (0.002, 0.012, 0.035), 0)
    for z in levels:
        for x in (-0.46, 0.46):
            p.box("orange", (x, 0, z - 0.028), (0.036, 1.41, 0.066), 0.004, 1)
        p.box("steel", (0, 0, z), (0.93, 1.42, 0.018), 0, grain="y")
    for li, z in enumerate(levels[:3]):
        z += 0.010
        what = (li + kind) % 3
        if what == 0:
            for y in (-0.48, 0.0, 0.48):
                carton(p, (rng.uniform(-0.06, 0.06), y, z), (rng.uniform(0.62, 0.80), rng.uniform(0.38, 0.44), rng.uniform(0.32, 0.46)), rng.uniform(-4, 4))
        elif what == 1:                                # archive boxes, two deep
            for y in (-0.53, -0.18, 0.18, 0.53):
                for x in (-0.22, 0.22):
                    for h in (0, 1):
                        if rng.random() < 0.2 and h:
                            continue
                        a = rng.uniform(-3, 3)
                        p.box("white", (x, y, z + 0.125 + 0.265 * h), (0.38, 0.31, 0.25), 0.003, 1, rot=(0, 0, a))
                        p.box("cream", (x, y, z + 0.232 + 0.265 * h), (0.40, 0.33, 0.052), 0.004, 1, rot=(0, 0, a))
                        p.box("dark", (x + math.copysign(0.192, x), y, z + 0.13 + 0.265 * h), (0.003, 0.08, 0.026), 0, rot=(0, 0, a))
        else:
            carton(p, (0, -0.44, z), (0.70, 0.46, 0.40), 3)
            for i in range(3):                         # old computers
                with p.at((0.05, 0.05 + 0.24 * i, z), (0, 0, rng.uniform(-8, 8))):
                    p.box("cream", (0, 0, 0.21), (0.44, 0.19, 0.42), 0.008, 1)
                    p.box("dark", (0.222, 0, 0.33), (0.004, 0.14, 0.04), 0)
                    p.box("grey", (0.222, 0, 0.26), (0.004, 0.14, 0.03), 0)
    t = 1.981
    if kind == 0:
        carton(p, (-0.05, -0.44, t), (0.74, 0.46, 0.30), 4)
        carton(p, (0.06, 0.08, t), (0.60, 0.40, 0.24), -6)
        for i in range(5):
            p.tube("paper", [(-0.30, 0.44 + 0.055 * i, t + 0.03), (0.36, 0.42 + 0.055 * i, t + 0.03)], 0.026, 7)
        p.tube("paper", [(-0.28, 0.50, t + 0.078), (0.34, 0.53, t + 0.078)], 0.026, 7)
    elif kind == 1:                                    # last year's office tree, still in its lights
        carton(p, (0, -0.10, t), (0.44, 1.05, 0.26), 0, True, True)
        for i in range(26):
            a = rng.uniform(-0.5, 0.5)
            q = Vector((rng.uniform(-0.14, 0.14), -0.10 + a, t + 0.20))
            p.tube("green", [q, q + Vector((rng.uniform(-0.09, 0.09), rng.uniform(-0.12, 0.12), rng.uniform(0.05, 0.13)))], lambda u: 0.024 * (1 - 0.75 * u), 5)
        for i in range(12):
            p.ball(["ledr", "amber", "ledg", "gold"][i % 4], (rng.uniform(-0.15, 0.15), -0.10 + rng.uniform(-0.45, 0.45), t + rng.uniform(0.27, 0.31)), 0.016, 7, 5)
        carton(p, (0.02, 0.60, t), (0.50, 0.22, 0.20), 7)
    else:                                              # spare parts, and a mannequin somebody finds funny
        carton(p, (0, 0.42, t), (0.62, 0.50, 0.28), -5)
        p.tube("cream", [(-0.05, -0.62, t + 0.12), (-0.02, -0.42, t + 0.13), (0.0, -0.20, t + 0.11), (0.0, -0.04, t + 0.12)], lambda u: 0.085 + 0.045 * math.sin(u * TAU * 0.9 + 0.6), 12, smooth_n=4)
        p.tube("cream", [(-0.05, -0.60, t + 0.12), (-0.05, -0.68, t + 0.13)], 0.040, 10)
        p.tube("cream", [(0.10, -0.50, t + 0.10), (0.27, -0.36, t + 0.06), (0.32, -0.12, t + 0.05)], lambda u: 0.038 - 0.014 * u, 8, smooth_n=3)
        p.lathe("graphite", [(0, 0), (0.12, 0), (0.12, 0.02), (0, 0.02)], (-0.30, -0.10, t), 14)


@prop("crate_move", "crate_trolley")
def crate(p, kind):
    """Low boxes in the store room."""
    rng = p.rng
    if kind == 0:
        for i in range(5):
            p.box("pale", (-0.36 + 0.18 * i, 0, 0.115), (0.12, 0.84, 0.020), 0.003, 1, grain="y")
        for y in (-0.36, 0, 0.36):
            p.box("pale", (0, y, 0.055), (0.86, 0.085, 0.10), 0.004, 1)
        carton(p, (-0.19, -0.18, 0.126), (0.44, 0.44, 0.34), 2)
        carton(p, (0.22, -0.20, 0.126), (0.34, 0.42, 0.30), -5)
        carton(p, (-0.20, 0.25, 0.126), (0.40, 0.36, 0.28), 4)
        carton(p, (0.21, 0.24, 0.126), (0.36, 0.36, 0.30), 0, True, True)
        for i in range(5):
            p.box(rng.choice(BOOKS), (0.11 + 0.05 * i, 0.24, 0.31), (0.030, 0.24, 0.26), 0.003, 1, rot=(0, rng.uniform(-6, 6), 0))
        carton(p, (-0.15, -0.14, 0.468), (0.40, 0.34, 0.26), 22)
    else:
        p.box("graphite", (0, 0, 0.13), (0.86, 0.60, 0.03), 0.008, 1)
        for x in (-0.33, 0.33):
            for y in (-0.22, 0.22):
                p.cyl("rubber", (x, y, 0.055), 0.055, 0.034, 14, 0.006, (90, 0, 0))
                p.box("steel", (x, y, 0.10), (0.05, 0.05, 0.03), 0)
        p.tube("orange", [(-0.40, -0.25, 0.14), (-0.42, -0.25, 0.78), (-0.42, -0.19, 0.84), (-0.42, 0.19, 0.84), (-0.42, 0.25, 0.78), (-0.40, 0.25, 0.14)], 0.015, 8)
        p.tube("orange", [(-0.41, -0.25, 0.45), (-0.41, 0.25, 0.45)], 0.012, 7)
        carton(p, (-0.12, 0.0, 0.146), (0.44, 0.52, 0.30), 2)
        carton(p, (0.28, 0.02, 0.146), (0.28, 0.46, 0.26), -4)
        carton(p, (-0.13, 0.04, 0.450), (0.38, 0.40, 0.26), 9)
        with p.at((0.27, 0.02, 0.41), (0, 0, 20)):     # toner, leaking
            p.cyl("dark", (0, 0, 0.09), 0.055, 0.18, 12)
            p.cyl("teal", (0, 0, 0.09), 0.056, 0.08, 12, 0)


# ------------------------------------------------------------ plants and doors

@prop("pot_flute", "pot_legs", "pot_square")
def pot(p, kind):
    """0.19 m radius and 0.44 m tall, to suit the plants grown in scripts/flora.gd."""
    rng = p.rng
    if kind == 0:
        p.lathe("concrete", [(0, 0), (0.125, 0), (0.135, 0.012), (0.185, 0.40), (0.200, 0.405), (0.204, 0.440), (0.180, 0.442), (0.172, 0.425), (0, 0.425)], seg=48, wob=lambda a, z: 1 + (0.075 * abs(math.cos(a * 8)) - 0.05 if 0.01 < z < 0.401 else 0))
    elif kind == 1:
        p.lathe("brass", [(0, 0.12), (0.150, 0.12), (0.172, 0.135), (0.190, 0.42), (0.194, 0.440), (0.182, 0.440), (0.176, 0.425), (0, 0.425)], seg=24)
        for a in (30, 150, 270):
            with p.at(rot=(0, 0, a)):
                p.tube("walnut", [(0.182, 0, 0.30), (0.190, 0, 0.12), (0.200, 0, 0.0)], lambda t: 0.017 - 0.006 * t, 7)
        p.tube("walnut", [(0.186 * math.cos(TAU * k / 20), 0.186 * math.sin(TAU * k / 20), 0.20) for k in range(20)], 0.010, 6, True)
    else:
        for a in (0, 90, 180, 270):
            with p.at(rot=(0, 0, a)):
                p.box("brass", (0.164, 0, 0.436), (0.020, 0.348, 0.016), 0.003, 1)
        p.box("soil", (0, 0, 0.434), (0.31, 0.31, 0.012), 0)
        p.box("marble", (0, 0, 0.215), (0.31, 0.31, 0.41), 0)
    if kind != 2:
        p.lathe("soil", [(0.172, 0.430), (0.08, 0.444), (0, 0.440)], seg=18)
    for i in range(12):
        a, r = rng.uniform(0, TAU), rng.uniform(0.04, 0.15)
        p.ball(rng.choice(["graphite", "concrete", "concrete"]), (r * math.cos(a), r * math.sin(a), 0.442), rng.uniform(0.010, 0.018), 6, 4, 0.6)
    if kind == 0:                                      # the smokers use this one
        for i in range(3):
            a = 1.1 + 0.5 * i
            p.tube("white", [(0.13 * math.cos(a), 0.13 * math.sin(a), 0.445), (0.13 * math.cos(a) + 0.018, 0.13 * math.sin(a) + 0.01, 0.472)], 0.0045, 5)


@prop("door")
def door(p, kind):
    """One leaf, hinged at the origin and running out along +X. Same on both sides."""
    W, H, T = 0.742, 2.10, 0.046
    for x, w in ((0.055, 0.11), (W - 0.055, 0.11)):
        p.box("wood", (x, 0, H / 2), (w, T, H), 0.004, 1, grain="z")
    for z, h in ((0.12, 0.24), (1.02, 0.16), (H - 0.07, 0.14)):
        p.box("wood", (W / 2, 0, z), (W - 0.20, T, h), 0.003, 1)
    for z0, z1 in ((0.24, 0.94), (1.10, H - 0.14)):
        z, h = (z0 + z1) / 2, z1 - z0
        p.box("wood", (W / 2, 0, z), (W - 0.20, 0.018, h + 0.02), 0, grain="z")
        p.box("walnut", (W / 2, 0, z), (W - 0.31, 0.036, h - 0.10), 0.009, 1, grain="z")
    for s in (-1, 1):
        p.box("brass", (W / 2, s * (T / 2 + 0.001), 0.105), (W - 0.06, 0.003, 0.17), 0)
        x = W - 0.065
        p.box("brass", (x, s * (T / 2 + 0.003), 1.02), (0.048, 0.006, 0.20), 0.002, 1)
        p.tube("brass", [(x, s * T / 2, 1.04), (x, s * (T / 2 + 0.048), 1.04), (x - 0.012, s * (T / 2 + 0.056), 1.04), (x - 0.135, s * (T / 2 + 0.052), 1.036)], lambda t: 0.0105, 7)
        p.cyl("dark", (x, s * (T / 2 + 0.006), 0.965), 0.006, 0.004, 8, 0, (90, 0, 0))
    p.box("brass", (W / 2, 0, H + 0.001), (W - 0.02, T * 0.55, 0.004), 0)
    for z in (0.25, 1.05, 1.85):
        p.cyl("brass", (0.0, 0, z), 0.011, 0.11, 8)


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = [a for a in args if not a.startswith("-")]
    part = next((a[7:].split("/") for a in args if a.startswith("-shard=")), None)
    out = next((a[5:] for a in args if a.startswith("-out=")), os.path.join(ROOT, "models", "props.bin"))
    names = [n for n in MAKERS if not only or any(o in n for o in only)]
    if part:
        names = names[int(part[0])::int(part[1])]
    clear()
    obs = []
    for n in names:
        f, i = MAKERS[n]
        p = Prop(n, not n.startswith(("clutter", "monitor", "laptop", "notes", "table_")))
        if n.startswith(("clutter", "monitor", "laptop", "notes", "table_kit")):
            p.ground = True          # they stand on a desk, which shades them the same way
        f(p, i)
        obs.append(p.finish())
    write_props(out, obs)
    if "-blend" in args:
        # Lay everything out in rows so the file is easy to browse.
        x = y = row = 0.0
        for ob in obs:
            d = ob.dimensions
            if x > 14:
                x, y, row = 0.0, y - row - 0.8, 0.0
            ob.location = (x + d.x / 2, y, 0)
            x += d.x + 0.7
            row = max(row, d.y)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "tools", "blender", "furniture.blend"), compress=True)


main()
