"""The three guns the building's own people carry. Run through tools/make_props.ps1.

The grip's middle is the origin and the barrel points along +X. scripts/figure.gd holds them by the numbers
in its HOLD table: the pistol's muzzle is at 0.18 m, the submachine gun's at 0.33 m and the shotgun's at 0.62 m.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *

# finish in Blender -> surface number in models.gd's FINISH.guard
SLOTS = {"graphite": 0, "rubber": 1, "walnut": 2, "chrome": 3, "brass": 4, "leather": 5, "red": 9}


def turn(pts, a, c=(0, 0)):
    s, k = math.sin(a), math.cos(a)
    return [(c[0] + (x - c[0]) * k - (z - c[1]) * s, c[1] + (x - c[0]) * s + (z - c[1]) * k) for x, z in pts]


def guard_loop(p, x, z, w, h, r=0.0032, mat="rubber"):
    p.tube(mat, [(x - w, 0, z), (x - w * 0.92, 0, z - h * 0.8), (x - w * 0.55, 0, z - h), (x + w * 0.55, 0, z - h), (x + w * 0.95, 0, z - h * 0.75), (x + w, 0, z)], r, 6, smooth_n=2)


def bore(p, mat, x, z, r, n=14):
    """A dark hole in the end of a barrel."""
    p.lathe(mat, [(r, 0), (0, 0.0005)], (x, 0, z), n, (0, 90, 0))


def pistol(p):
    """Service pistol: company issue, crest on the grip, light under the barrel."""
    top = 0.0785
    p.side("graphite", [(-0.040, 0.047), (-0.043, 0.056), (-0.040, 0.074), (-0.034, top), (0.146, top), (0.157, 0.073), (0.158, 0.047)], 0.027, 0.0026)
    for s in (-1, 1):
        for i in range(6):                             # gripping cuts, back and front
            p.box("rubber", (-0.031 + 0.0062 * i, s * 0.0133, 0.0635), (0.0026, 0.0016, 0.022), 0, rot=(0, 14, 0))
        for i in range(4):
            p.box("rubber", (0.124 + 0.0062 * i, s * 0.0133, 0.0635), (0.0026, 0.0016, 0.022), 0, rot=(0, 14, 0))
        p.box("brass", (0.040, s * 0.0137, 0.0600), (0.040, 0.0008, 0.0022), 0)
    p.box("chrome", (0.066, -0.0065, 0.0745), (0.036, 0.0145, 0.0092), 0.001, 1)          # chamber, seen through the port
    p.box("brass", (0.052, -0.0140, 0.0705), (0.012, 0.002, 0.0035), 0.0006, 1)
    p.cyl("graphite", (0.166, 0, 0.064), 0.0078, 0.024, 14, 0.001, (0, 90, 0))
    p.lathe("chrome", [(0.0078, 0), (0.0078, 0.004), (0.0050, 0.004)], (0.1760, 0, 0.064), 14, (0, 90, 0))
    bore(p, "rubber", 0.1785, 0.064, 0.0052)
    p.box("graphite", (0.147, 0, 0.0812), (0.007, 0.0032, 0.0062), 0.0008, 1, top=(0.6, 1))
    p.box("red", (0.1432, 0, 0.0822), (0.0006, 0.0020, 0.0020), 0)
    for s in (-1, 1):
        p.box("graphite", (-0.030, s * 0.0048, 0.0812), (0.008, 0.0050, 0.0062), 0.0008, 1)
        p.box("chrome", (-0.0342, s * 0.0048, 0.0818), (0.0006, 0.0018, 0.0018), 0)
    # Frame, dust cover and rail
    p.side("rubber", [(-0.048, 0.046), (-0.050, 0.038), (-0.038, 0.030), (0.080, 0.029), (0.086, 0.033), (0.138, 0.033), (0.140, 0.046)], 0.0245, 0.002)
    grip = turn([(-0.026, 0.040), (0.022, 0.040), (0.0235, 0.012), (0.0205, -0.004), (0.0225, -0.020), (0.0195, -0.036), (0.0225, -0.056), (0.024, -0.082), (-0.024, -0.082), (-0.028, -0.050), (-0.0295, -0.018), (-0.025, 0.012)], -0.30, (0, 0.03))
    p.side("rubber", grip, 0.0285, 0.0060, 3)
    p.side("graphite", turn([(-0.0255, -0.081), (0.0275, -0.081), (0.0285, -0.090), (-0.0265, -0.090)], -0.30, (0, 0.03)), 0.030, 0.002)
    mid = turn([(-0.003, -0.022)], -0.30, (0, 0.03))[0]
    for s in (-1, 1):
        with p.at((mid[0], s * 0.0142, mid[1]), (s * -90, 0, 0)):                        # the crest
            p.lathe("brass", [(0.0098, -0.001), (0.0098, 0.0012), (0.0085, 0.0018), (0.0078, 0.0010), (0, 0.0010)], seg=18)
            for i in range(3):                         # three bars, each taller than the last
                h = 0.0040 + 0.0028 * i
                p.box("chrome", (-0.0036 + 0.0036 * i, s * (h / 2 - 0.0045), 0.0012), (0.0024, h, 0.0012), 0)
        for i in range(5):
            q = turn([(-0.003, -0.040 - 0.0068 * i)], -0.30, (0, 0.03))[0]
            p.box("rubber", (q[0], s * 0.0146, q[1]), (0.034, 0.0014, 0.0026), 0, rot=(0, 17.2, 0))
    guard_loop(p, 0.053, 0.032, 0.030, 0.034)
    p.side("graphite", [(0.044, 0.032), (0.051, 0.032), (0.0545, 0.018), (0.0525, 0.007), (0.0490, 0.0075), (0.0490, 0.018)], 0.006, 0.0012, 1)
    # Light, switched off to save the company money
    p.box("graphite", (0.108, 0, 0.0225), (0.044, 0.021, 0.0175), 0.0035, 2)
    p.cyl("graphite", (0.134, 0, 0.0215), 0.0098, 0.014, 14, 0.001, (0, 90, 0))
    p.lathe("chrome", [(0.0082, 0), (0.004, 0.0012), (0, 0.0014)], (0.1405, 0, 0.0215), 12, (0, 90, 0))
    q = turn([(-0.020, -0.094)], -0.30, (0, 0.03))[0]
    p.tube("chrome", [(q[0] + 0.006 * math.cos(a), 0, q[1] + 0.006 * math.sin(a)) for a in [TAU * i / 10 for i in range(10)]], 0.0012, 5, True)


def smg(p):
    """What the directors' own guards carry: slotted shroud, brass side plates, two magazines taped together."""
    p.side("graphite", [(-0.090, 0.040), (-0.092, 0.076), (-0.080, 0.090), (0.150, 0.090), (0.160, 0.084), (0.160, 0.040)], 0.034, 0.0035)
    for s in (-1, 1):
        p.side("brass", [(-0.066, 0.052), (-0.070, 0.074), (-0.010, 0.078), (0.052, 0.074), (0.058, 0.060), (0.046, 0.052)], 0.0012, 0, 1, s * 0.0174)
        p.side("graphite", [(-0.060, 0.0555), (-0.062, 0.0705), (-0.010, 0.0740), (0.046, 0.0705), (0.051, 0.0605), (0.043, 0.0555)], 0.0012, 0, 1, s * 0.0177)
        for i in range(4):                             # a little engraving
            x = -0.046 + 0.026 * i
            p.tube("brass", [(x + 0.0065 * math.cos(a) * (1 - a / 14), s * 0.0184, 0.0640 + 0.0065 * math.sin(a) * (1 - a / 14)) for a in [0.75 * k for k in range(12)]], 0.0007, 4)
        p.cyl("chrome", (-0.078, s * 0.0174, 0.050), 0.004, 0.002, 10, 0.0005, (90, 0, 0))
    p.box("rubber", (0.090, -0.0165, 0.0715), (0.040, 0.0035, 0.0130), 0.001, 1)
    p.box("chrome", (0.090, -0.0150, 0.0715), (0.034, 0.0035, 0.0095), 0.001, 1)
    # Barrel in a slotted shroud
    p.cyl("graphite", (0.232, 0, 0.066), 0.0195, 0.150, 16, 0.002, (0, 90, 0))
    for a in range(6):
        for i in range(5):
            with p.at((0.180 + 0.024 * i, 0, 0.066), (60 * a + 30, 0, 0)):
                p.box("rubber", (0, 0, 0.0190), (0.0150, 0.0055, 0.0030), 0.0012, 1)
    p.cyl("chrome", (0.300, 0, 0.066), 0.0088, 0.05, 12, 0.001, (0, 90, 0))
    p.lathe("graphite", [(0.0095, 0), (0.0135, 0.002), (0.0135, 0.022), (0.0105, 0.026), (0.0062, 0.026)], (0.303, 0, 0.066), 14, (0, 90, 0))
    bore(p, "rubber", 0.3278, 0.066, 0.0064)
    p.side("rubber", [(0.166, 0.050), (0.160, 0.040), (0.172, 0.034), (0.272, 0.036), (0.282, 0.050)], 0.036, 0.005)
    # Low sight with a red lens
    p.box("graphite", (0.010, 0, 0.0945), (0.050, 0.018, 0.009), 0.002, 1)
    p.side("graphite", [(-0.010, 0.098), (-0.006, 0.124), (0.020, 0.124), (0.030, 0.098)], 0.022, 0.0025, 1)
    p.box("red", (-0.0085, 0, 0.1115), (0.0020, 0.0150, 0.0160), 0.001, 1, rot=(0, 8, 0))
    p.box("graphite", (0.262, 0, 0.0895), (0.010, 0.005, 0.016), 0.0012, 1)
    # Grip, trigger, magazines
    grip = turn([(-0.024, 0.040), (0.021, 0.040), (0.0225, 0.0), (0.0195, -0.030), (0.0235, -0.082), (-0.022, -0.085), (-0.0265, -0.030), (-0.024, 0.010)], -0.30, (0, 0.03))
    p.side("rubber", grip, 0.0275, 0.0060, 3)
    for i in range(7):
        q = turn([(-0.0025, -0.006 - 0.0095 * i)], -0.30, (0, 0.03))[0]
        for s in (-1, 1):
            p.box("rubber", (q[0], s * 0.0138, q[1]), (0.034, 0.0016, 0.0040), 0.0006, 1, rot=(0, 17.2, 0))
    guard_loop(p, 0.052, 0.040, 0.030, 0.036, 0.0034, "graphite")
    p.side("chrome", [(0.044, 0.042), (0.051, 0.042), (0.055, 0.024), (0.052, 0.012), (0.0485, 0.0125), (0.0495, 0.024)], 0.006, 0.0012, 1)
    p.box("graphite", (0.106, 0, 0.034), (0.046, 0.030, 0.026), 0.003, 1)
    for x, lift, m in ((0.105, 0.0, "graphite"), (0.139, -0.020, "graphite")):
        curve = [(x + 0.040 * (k / 7) ** 2, 0.040 + lift - 0.165 * k / 7) for k in range(8)]
        p.side(m, [(a - 0.0145, z) for a, z in curve] + [(a + 0.0145, z + 0.004 * (i / 7)) for i, (a, z) in reversed(list(enumerate(curve)))], 0.0205, 0.002, 1)
        for i in range(4):
            a, z = curve[2 + i]
            for s in (-1, 1):
                p.cyl("brass", (a, s * 0.0104, z), 0.0022, 0.0008, 6, 0, (90, 0, 0))
    p.box("red", (0.1385, 0, -0.030), (0.0665, 0.0225, 0.020), 0.001, 1, rot=(0, -9, 0))   # tape
    p.box("red", (0.1475, 0, -0.072), (0.0665, 0.0225, 0.014), 0.001, 1, rot=(0, -14, 0))
    # Wire stock
    for s in (-1, 1):
        p.tube("chrome", [(-0.088, s * 0.012, 0.080), (-0.170, s * 0.013, 0.080), (-0.300, s * 0.013, 0.078), (-0.324, s * 0.013, 0.060)], 0.0042, 7, smooth_n=2)
        p.tube("chrome", [(-0.088, s * 0.012, 0.050), (-0.180, s * 0.013, 0.034), (-0.316, s * 0.013, -0.012)], 0.0042, 7, smooth_n=2)
    p.side("rubber", [(-0.318, 0.086), (-0.330, 0.080), (-0.334, 0.030), (-0.330, -0.024), (-0.318, -0.028), (-0.314, 0.030)], 0.036, 0.004)


def shotgun(p):
    """The heavies' pump gun, kept by someone who enjoys the work."""
    p.side("graphite", [(-0.086, 0.036), (-0.094, 0.060), (-0.078, 0.084), (-0.040, 0.0895), (0.140, 0.0895), (0.146, 0.080), (0.146, 0.034), (-0.020, 0.030)], 0.037, 0.0055, 3)
    p.box("rubber", (0.052, -0.0180, 0.066), (0.074, 0.003, 0.021), 0.001, 1)
    p.box("chrome", (0.052, -0.0165, 0.066), (0.068, 0.003, 0.016), 0.002, 1)
    for z, r, x1 in ((0.074, 0.0125, 0.619), (0.045, 0.0135, 0.552)):
        p.cyl("graphite", ((x1 + 0.12) / 2, 0, z), r, x1 - 0.12, 16, 0.0015, (0, 90, 0))
    bore(p, "rubber", 0.6194, 0.074, 0.0092)
    p.cyl("chrome", (0.556, 0, 0.045), 0.0145, 0.016, 14, 0.002, (0, 90, 0))
    # Perforated heat shield over the barrel
    def shield(u, v):
        a = mix(-1.9, 1.9, u)
        return (mix(0.150, 0.500, v), -0.0178 * math.sin(a), 0.074 + 0.0178 * math.cos(a))
    p.sheet("graphite", shield, 12, 1, 0.0016)
    for i in range(9):
        for a in (-55, 0, 55):
            with p.at((0.172 + 0.0375 * i + (0.018 if a else 0), 0, 0.074), (a, 0, 0)):
                p.cyl("rubber", (0, 0, 0.0178), 0.0052, 0.0010, 10, 0)
    p.box("graphite", (0.508, 0, 0.060), (0.014, 0.030, 0.052), 0.004, 1)
    p.ball("brass", (0.608, 0, 0.0895), 0.0042, 9, 6)
    # Pump
    p.lathe("walnut", [(0.0150, -0.082), (0.0225, -0.080)] + [(0.0245 - 0.0030 * (i % 2), -0.070 + 0.0100 * i) for i in range(15)] + [(0.0225, 0.080), (0.0150, 0.082)], (0.340, 0, 0.047), 14, (0, 90, 0))
    # Shells on the side, one missing
    p.box("leather", (0.030, 0.0205, 0.060), (0.140, 0.004, 0.036), 0.0015, 1)
    for i in range(6):
        if i == 3:
            continue
        x = -0.026 + 0.0225 * i
        p.cyl("red", (x, 0.0315, 0.066), 0.0092, 0.046, 12, 0.001)
        p.cyl("brass", (x, 0.0315, 0.038), 0.0098, 0.014, 12, 0.001)
        p.tube("leather", [(x - 0.0098, 0.024, 0.060), (x - 0.0070, 0.0395, 0.060), (x + 0.0070, 0.0395, 0.060), (x + 0.0098, 0.024, 0.060)], 0.0022, 4)
    # Stock: wood, with a leather cheek rest laced on and a row of notches
    p.side("walnut", [(-0.082, 0.078), (-0.084, 0.036), (-0.120, 0.006), (-0.180, -0.018), (-0.404, -0.088), (-0.410, -0.060), (-0.412, 0.026), (-0.240, 0.032), (-0.160, 0.040)], 0.036, 0.011, 3)
    p.side("rubber", [(-0.404, -0.092), (-0.424, -0.088), (-0.428, -0.030), (-0.424, 0.026), (-0.410, 0.030)], 0.038, 0.004)
    p.side("leather", [(-0.225, 0.0365), (-0.222, -0.012), (-0.360, -0.040), (-0.365, 0.0330)], 0.0415, 0.006)
    for i in range(6):
        for s in (-1, 1):
            p.tube("brass", [(-0.240 - 0.021 * i, s * 0.0212, -0.006 - 0.0045 * i), (-0.250 - 0.021 * i, s * 0.0212, 0.004 - 0.0045 * i)], 0.0011, 4)
    for i in range(7):
        p.box("rubber", (-0.105 - 0.0085 * i, -0.0182, 0.030 - 0.0042 * i), (0.0020, 0.002, 0.016), 0, rot=(0, -20 if i % 5 != 4 else 50, 0))
    guard_loop(p, 0.022, 0.034, 0.034, 0.040, 0.0034, "graphite")
    p.side("chrome", [(0.014, 0.036), (0.021, 0.036), (0.0245, 0.020), (0.0215, 0.008), (0.0180, 0.0085), (0.0190, 0.020)], 0.006, 0.0012, 1)


def main():
    clear()
    for name, make in (("gun_guard", pistol), ("gun_elite", smg), ("gun_heavy", shotgun)):
        p = Prop(name, False)
        make(p)
        write_gun(os.path.join(ROOT, "models", name + ".bin"), p.finish(42), SLOTS)
    if "-blend" in sys.argv:
        for i, ob in enumerate(o for o in bpy.data.objects if o.type == "MESH"):
            ob.location = (0, i * -0.4, 0)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "tools", "blender", "guns.blend"), compress=True)


main()
