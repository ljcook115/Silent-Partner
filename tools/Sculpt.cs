// Offline sculptor for guns. Shapes are signed distance fields, meshed with surface nets.
// Run through tools/make_models.ps1. Barrels point +X, up is +Y. Units are metres.
using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;

public struct V {
    public double x, y, z;
    public V(double a, double b, double c) { x = a; y = b; z = c; }
    public static V operator +(V a, V b) { return new V(a.x + b.x, a.y + b.y, a.z + b.z); }
    public static V operator -(V a, V b) { return new V(a.x - b.x, a.y - b.y, a.z - b.z); }
    public static V operator *(V a, double k) { return new V(a.x * k, a.y * k, a.z * k); }
    public double Dot(V b) { return x * b.x + y * b.y + z * b.z; }
    public double Len() { return Math.Sqrt(x * x + y * y + z * z); }
    public V Cross(V b) { return new V(y * b.z - z * b.y, z * b.x - x * b.z, x * b.y - y * b.x); }
}

public class Part { public int Mat; public Func<V, double> F; public V Lo, Hi; public double Cell; public int Rigid = -1; }

public static class Sculpt {
    // ---------------------------------------------------------------- shapes
    static double Cl(double v, double a, double b) { return v < a ? a : v > b ? b : v; }
    static double Mix(double a, double b, double t) { return a + (b - a) * t; }
    static double Smooth(double a, double b, double x) { x = Cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
    static double Cap(V p, V a, V b, double r1, double r2) {
        V pa = p - a, ba = b - a; double h = Cl(pa.Dot(ba) / ba.Dot(ba), 0, 1); return (pa - ba * h).Len() - Mix(r1, r2, h);
    }
    static double Ell(V p, V c, double rx, double ry, double rz) {
        V q = p - c; double a = new V(q.x / rx, q.y / ry, q.z / rz).Len(), b = new V(q.x / rx / rx, q.y / ry / ry, q.z / rz / rz).Len();
        return b < 1e-9 ? -Math.Min(rx, Math.Min(ry, rz)) : a * (a - 1) / b;
    }
    static double Box(V p, V c, double hx, double hy, double hz, double r) {
        double x = Math.Abs(p.x - c.x) - hx + r, y = Math.Abs(p.y - c.y) - hy + r, z = Math.Abs(p.z - c.z) - hz + r;
        return new V(Math.Max(x, 0), Math.Max(y, 0), Math.Max(z, 0)).Len() + Math.Min(Math.Max(x, Math.Max(y, z)), 0) - r;
    }
    static double U(double a, double b, double k) { double h = Math.Max(k - Math.Abs(a - b), 0) / k; return Math.Min(a, b) - h * h * k / 4; }
    static double I(double a, double b, double k) { return -U(-a, -b, k); }
    static V RotZ(V p, V c, double a) { V q = p - c; double s = Math.Sin(a), k = Math.Cos(a); return new V(c.x + q.x * k + q.y * s, c.y - q.x * s + q.y * k, p.z); }

    // ------------------------------------------------------------------ guns
    // Origin is the middle of the grip; barrel points +X. Materials: 0 steel, 1 polymer, 2 wood, 3 bright metal, 4 frame, 5 sight dots, 6 suppressor, 7 slide flats, 8 levers, 9 red mark.
    static double Cyl(V p, double x0, double x1, double y, double r) { double a = Math.Sqrt((p.y - y) * (p.y - y) + p.z * p.z) - r; return Math.Max(a, Math.Max(x0 - p.x, p.x - x1)); }
    static Part Gun(int mat, V lo, V hi, double cell, Func<V, double> f) { Part q = new Part(); q.Mat = mat; q.Lo = lo; q.Hi = hi; q.Cell = cell; q.F = f; q.Rigid = 0; return q; }

    static List<Part> Pistol(bool can) {
        List<Part> g = new List<Part>();
        g.Add(Gun(0, new V(-.07, .02, -.03), new V(.2, .1, .03), .0021, delegate (V p) {
            double d = Box(p, new V(.06, .062, 0), .098, .0165, .0135, .004);
            for (int i = 0; i < 6; i++) d = Math.Max(d, -Box(new V(p.x, p.y, Math.Abs(p.z)), new V(-.028 + i * .0075, .062, .0145), .0018, .013, .002, .0005));
            d = Math.Max(d, -Box(p, new V(.066, .074, .012), .02, .007, .008, .001));
            d = Math.Min(d, Box(p, new V(.148, .081, 0), .004, .004, .002, .001)); d = Math.Min(d, Math.Max(Box(p, new V(-.028, .081, 0), .005, .004, .008, .001), -Box(p, new V(-.028, .086, 0), .01, .005, .002, .0005)));
            return U(d, Cyl(p, .15, .172, .062, .0085), .002);
        }));
        g.Add(Gun(1, new V(-.08, -.09, -.03), new V(.15, .06, .03), .0023, delegate (V p) {
            V q = RotZ(p, new V(0, .03, 0), -.3); double grip = Box(q, new V(-.002, -.028, 0), .024, .058, .0145, .009);
            grip += .0007 * Math.Sin(q.x * 900) * Math.Sin(q.y * 900);
            double d = U(grip, Box(p, new V(.05, .038, 0), .088, .0095, .012, .003), .008);
            double tg = Math.Max(Box(p, new V(.052, .014, 0), .03, .021, .006, .012), -Box(p, new V(.052, .015, 0), .024, .0155, .02, .01)); d = Math.Min(d, tg);
            d = Math.Min(d, Cap(p, new V(.046, .028, 0), new V(.05, .008, 0), .0035, .003));
            return Math.Min(d, Box(q, new V(-.002, -.09, 0), .026, .005, .0155, .003));
        }));
        if (can) g.Add(Gun(0, new V(.16, .03, -.03), new V(.4, .1, .03), .0023, delegate (V p) {
            double d = Cyl(p, .172, .375, .062, .0175); for (int i = 0; i < 5; i++) d = Math.Max(d, -Math.Max(Math.Abs(p.x - .186 - i * .008) - .0016, .0162 - Math.Sqrt((p.y - .062) * (p.y - .062) + p.z * p.z)));
            return Math.Max(d, -Cyl(p, .36, .4, .062, .006));
        }));
        return g;
    }
    static double CylR(V p, double x0, double x1, double y, double r, double e) { // rounded ends
        double a = Math.Sqrt((p.y - y) * (p.y - y) + p.z * p.z) - r + e, b = Math.Abs(p.x - (x0 + x1) / 2) - (x1 - x0) / 2 + e;
        return Math.Sqrt(Math.Max(a, 0) * Math.Max(a, 0) + Math.Max(b, 0) * Math.Max(b, 0)) + Math.Min(Math.Max(a, b), 0) - e;
    }
    static double CylZ(V p, double x, double y, double z0, double z1, double r) { double a = Math.Sqrt((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y)) - r; return Math.Max(a, Math.Max(z0 - p.z, p.z - z1)); }
    static V Mir(V p) { return new V(p.x, p.y, Math.Abs(p.z)); }
    static V P(double x, double y, double z) { return new V(x, y, z); }
    // Pointed checkering cut `deep` into a surface.
    static double Check(double u, double v, double pitch, double deep) { double k = Math.PI / pitch; return deep * (1 - .5 * (Math.Abs(Math.Sin((u + v) * k)) + Math.Abs(Math.Sin((u - v) * k)))); }

    // Suppressor. style 0: smooth with fine rings, 1: fluted, 2: heavy bands
    static Part Can(double x0, double x1, double y, double r, int style) {
        return Gun(6, P(x0 - .004, y - r - .004, -r - .004), P(x1 + .004, y + r + .004, r + .004), .0008, delegate (V p) {
            double ry = p.y - y, rad = Math.Sqrt(ry * ry + p.z * p.z), th = Math.Atan2(p.z, ry), d = CylR(p, x0 + .010, x1, y, r, .0016);
            d = Math.Min(d, CylR(p, x0, x0 + .018, y, r * .86 + .0006 * Math.Cos(th * 28), .001)); // knurled collar
            double[] rings = style == 2 ? new double[] { .032, .040, .080, .088, .128, .136 } : new double[] { .024, .031, -.024 };
            foreach (double q in rings) { double c = q < 0 ? x1 + q : x0 + q; d = Math.Max(d, -Math.Max(Math.Abs(p.x - c) - .0016, r - .0012 - rad)); }
            if (style == 1) { double f = Math.Abs(((th / (Math.PI / 4)) % 1 + 1) % 1 - .5) * (Math.PI / 4) * r, l = Math.Max(0, Math.Abs(p.x - (x0 + x1) / 2 - .002) - (x1 - x0) * .29); d = I(d, .0036 - Math.Sqrt(f * f + l * l + (rad - r - .0010) * (rad - r - .0010)), .0008); }
            d = Math.Max(d, -Cyl(p, x1 - .0022, x1 + .02, y, r * .70)); return Math.Max(d, -Cyl(p, x1 - .03, x1 + .02, y, .0062));
        });
    }

    // Signed distance to a closed outline given as x, y, x, y, ...
    static double Poly(double x, double y, double[] v) {
        int n = v.Length / 2; double d = 1e9; bool inside = false;
        for (int i = 0, j = n - 1; i < n; j = i++) {
            double ax = v[i * 2], ay = v[i * 2 + 1], ex = v[j * 2] - ax, ey = v[j * 2 + 1] - ay, wx = x - ax, wy = y - ay, t = Cl((wx * ex + wy * ey) / (ex * ex + ey * ey), 0, 1), dx = wx - ex * t, dy = wy - ey * t;
            d = Math.Min(d, dx * dx + dy * dy); if ((ay > y) != (ay + ey > y) && x < ex * (y - ay) / ey + ax) inside = !inside;
        }
        return (inside ? -1 : 1) * Math.Sqrt(d);
    }
    // An outline given thickness h either side of z = 0, with edges rounded by e.
    static double Ext(double d2, double z, double h, double e) { double a = d2 + e, b = Math.Abs(z) - h + e; return Math.Sqrt(Math.Max(a, 0) * Math.Max(a, 0) + Math.Max(b, 0) * Math.Max(b, 0)) + Math.Min(Math.Max(a, b), 0) - e; }

    // The Widower: Beretta 92, traced from a side-on reference picture. Outlines are in the picture's pixels
    // (muzzle to the left, seen from the gun's left side); Px turns them into metres around the grip.
    const double PX = .0001325;
    static double Bx(double x) { return (1285 - x) * PX; }
    static double By(double y) { return .066 - (y - 122) * PX; }
    static double[] Px(params double[] q) { double[] r = new double[q.Length]; for (int i = 0; i < q.Length; i += 2) { r[i] = Bx(q[i]); r[i + 1] = By(q[i + 1]); } return r; }

    static List<Part> Beretta() {
        List<Part> g = new List<Part>();
        double[] frame = Px(80, 272, 86, 345, 250, 350, 400, 356, 470, 366, 520, 384, 560, 410, 592, 446, 610, 486, 620, 532, 618, 582, 660, 596, 740, 616, 850, 629, 950, 622, 1010, 613, 1050, 624, 1085, 655, 1110, 740, 1135, 840, 1155, 920, 1157, 980, 1147, 1030, 1163, 1052,
            1300, 1055, 1440, 1050, 1518, 1052, 1560, 1028, 1578, 950, 1565, 870, 1520, 740, 1470, 602, 1433, 522, 1420, 460, 1438, 402, 1475, 371, 1520, 358, 1572, 356, 1588, 340, 1576, 322, 1532, 300, 1494, 268, 1482, 238, 1466, 216, 1452, 272);
        double[] hole = Px(643, 485, 652, 445, 680, 412, 716, 399, 840, 397, 950, 398, 990, 410, 1020, 440, 1036, 480, 1038, 520, 1026, 560, 1000, 588, 960, 599, 850, 606, 760, 598, 700, 580, 664, 550, 648, 520);
        double[] top = Px(-24, 62, -12, 50, 58, 50, 68, 68, 72, 131, 645, 131, 664, 158, 846, 158, 862, 55, 1040, 53, 1350, 55, 1374, 66, 1402, 102, 1446, 184, 95, 184, 62, 152, 0, 142, -24, 132), flat = Px(95, 180, 1444, 180, 1476, 274, 95, 274);
        double[] rear = Px(1244, 64, 1262, 22, 1272, 11, 1292, 13, 1312, 64), front = Px(-10, 54, 0, 20, 18, 20, 30, 54), lever = Px(1194, 184, 1212, 214, 1282, 266, 1334, 214, 1364, 152, 1334, 110, 1258, 108, 1230, 160);
        double[] panel = Px(1062, 335, 1240, 334, 1290, 384, 1372, 470, 1392, 560, 1436, 680, 1490, 820, 1527, 930, 1537, 1018, 1240, 1019, 1216, 920, 1188, 800, 1162, 690, 1140, 640, 1086, 540, 1066, 420);
        // upper slide: glossy, open over the barrel
        g.Add(Gun(0, P(-.026, .054, -.017), P(.178, .084, .017), .0006, delegate (V p) {
            double d = Ext(Poly(p.x, p.y, top), p.z, Mix(.0133, .0094, Smooth(.0600, .0765, p.y)), .0022); d = Math.Max(d, -Box(p, P(.1085, .0720, 0), .0525, .0170, .0098, .002));
            d = Math.Max(d, -Box(Mir(p), P(Bx(1196), By(94), .0128), .0011, .0011, .004, .001)); // firing pin block
            d = Math.Min(d, Math.Max(Ext(Poly(p.x, p.y, rear), p.z, .0076, .0006), -Box(p, P(0, .0815, 0), .02, .0034, .0017, .0002))); return Math.Min(d, Ext(Poly(p.x, p.y, front), p.z, .0016, .0005));
        }));
        // lower slide: the wide satin flat with the grip serrations
        g.Add(Gun(7, P(-.028, .042, -.017), P(.160, .062, .017), .0006, delegate (V p) {
            V a = Mir(p); double d = Ext(Poly(p.x, p.y, flat), p.z, .0142, .0010);
            for (int i = 0; i < 19; i++) d = Math.Max(d, -Box(a, P(.0132 + i * .00222 + (p.y - .052) * .14, .0520, .0146), .00058, .0056, .0012, .0002)); return d;
        }));
        g.Add(Gun(7, P(.010, .054, -.010), P(.196, .076, .010), .0008, delegate (V p) { double d = CylR(p, .020, .1766, .066, .0073, .0008); d = Math.Min(d, Cyl(p, .17, .192, .066, .0062)); return Math.Min(d, Box(p, P(.0660, .0650, 0), .0095, .0078, .0092, .002)); }));
        g.Add(Gun(3, P(.138, .038, -.006), P(.173, .049, .006), .0007, delegate (V p) { return CylR(p, .140, .1705, .0437, .0036, .0012); }));
        g.Add(Gun(0, P(.140, .046, -.010), P(.172, .064, .010), .0008, delegate (V p) { return CylR(p, .144, .1670, .0545, .0064, .001); }));
        // frame: dust cover, trigger guard, grip and tail in one piece
        g.Add(Gun(4, P(-.044, -.061, -.018), P(.163, .078, .018), .0007, delegate (V p) {
            V a = Mir(p); double ahead = Smooth(.023, .033, p.x), tail = Smooth(-.024, -.032, p.x) * Smooth(.022, .032, p.y);
            double h = Mix(Mix(.0122, .0080, tail), Mix(.0056, .0128, Smooth(.0265, .0345, p.y)), ahead), d2 = Math.Max(Poly(p.x, p.y, frame), -Poly(p.x, p.y, hole)), d = Ext(d2, p.z, h, .0024);
            d = Math.Max(d, -Box(p, P(Bx(786), By(330), -.0132), .0050, .0050, .0022, .001)); // takedown recess, left side only
            if (p.x > .0870 && p.y > .007 && p.y < .020) d += .0007 * (.5 + .5 * Math.Cos(p.y * 2 * Math.PI / .0024)); // grooves on the front of the guard
            d = Math.Min(d, Math.Max(CylZ(a, Bx(1108), By(595), .008, .0132, .0058), -CylZ(a, Bx(1108), By(595), .012, .02, .0042)));
            double hx = Bx(1462), hy = By(98), ring = Math.Sqrt((p.x - hx) * (p.x - hx) + (p.y - hy) * (p.y - hy)), ham = U(ring - .0040, U(Cap(P(p.x, p.y, 0), P(hx, hy, 0), P(Bx(1436), By(190), 0), .0036, .0044), Cap(P(p.x, p.y, 0), P(hx, hy, 0), P(Bx(1408), By(84), 0), .0026, .0014), .002), .002);
            d = Math.Min(d, Math.Max(Math.Max(ham, .0019 - ring), a.z - .0037)); return Math.Min(d, Box(p, P(-.0033, -.0590, 0), .0206, .0046, .0110, .0016));
        }));
        g.Add(Gun(0, P(.044, .000, -.007), P(.074, .040, .007), .0006, delegate (V p) { // trigger
            double[] c = Px(868, 372, 884, 430, 882, 478, 852, 530, 782, 570); double d = 9; for (int i = 0; i < 4; i++) d = Math.Min(d, Cap(p, P(c[i * 2], c[i * 2 + 1], 0), P(c[i * 2 + 2], c[i * 2 + 3], 0), .0034 - i * .0004, .0030 - i * .0004)); return d;
        }));
        // levers and buttons
        g.Add(Gun(8, P(-.016, -.004, -.021), P(.090, .070, .021), .0006, delegate (V p) {
            V a = Mir(p); double d = Ext(Poly(p.x, p.y, lever), a.z - .0156, .0015, .0007), cx = Bx(1300), cy = By(152); d = Math.Min(d, CylZ(a, cx, cy, .0160, .0186, .0050)); d = Math.Max(d, -CylZ(a, cx, cy, .0178, .03, .0026));
            d = Math.Min(d, Box(p, P(Bx(687), By(328), -.0138), .0062, .0057, .0020, .0016)); d = Math.Max(d, -CylZ(p, Bx(687), By(362), -.03, -.0150, .0012)); d = Math.Min(d, CylZ(p, Bx(687), By(322), 0, .0142, .0038));
            d = Math.Min(d, Box(p, P(Bx(945), By(325), -.0138), .0118, .0047, .0018, .0012)); d = Math.Min(d, Cap(p, P(Bx(1000), By(286), -.0150), P(Bx(1148), By(284), -.0156), .0016, .0021));
            return Math.Min(d, CylZ(a, Bx(1108), By(595), .006, .0146, .0034));
        }));
        g.Add(Gun(9, P(-.004, .049, -.020), P(.004, .058, .020), .0006, delegate (V p) { return CylZ(Mir(p), Bx(1288), By(226), .0160, .0175, .0017); })); // red fire mark
        // grips
        g.Add(Gun(1, P(-.036, -.055, -.021), P(.032, .040, .021), .0006, delegate (V p) {
            V a = Mir(p); double d2 = Poly(p.x, p.y, panel), mag = Math.Sqrt((p.x - Bx(1108)) * (p.x - Bx(1108)) + (p.y - By(595)) * (p.y - By(595))); d2 = Math.Max(d2, .0066 - mag);
            double h = .0168 - 9.0 * (p.x + .006 + p.y * -.30) * (p.x + .006 + p.y * -.30), d = Math.Max(Ext(d2, a.z, h, .0030), .010 - a.z);
            double med = Math.Sqrt((p.x - Bx(1284)) * (p.x - Bx(1284)) + (p.y - By(650)) * (p.y - By(650))) - .0112, sc = Math.Min(Math.Sqrt((p.x - Bx(1212)) * (p.x - Bx(1212)) + (p.y - By(408)) * (p.y - By(408))), Math.Sqrt((p.x - Bx(1350)) * (p.x - Bx(1350)) + (p.y - By(940)) * (p.y - By(940)))) - .0046;
            double edge = Math.Min(Math.Min(-d2 - .0034, By(400) - p.y), Math.Min(med, sc)); if (edge > 0) d += Check(p.x, p.y, .0022, .0010) * Math.Min(1, edge / .0006);
            return Math.Max(d, -Math.Max(Math.Abs(d2 + .0026) - .0004, .0145 - a.z)); // line inside the border
        }));
        g.Add(Gun(3, P(-.014, -.048, -.021), P(.016, .034, .021), .0005, delegate (V p) { // medallion and screws
            V a = Mir(p); double mx = p.x - Bx(1284), my = p.y - By(650), r = Math.Sqrt(mx * mx + my * my), th = Math.Atan2(my, mx), relief = .0004 * Math.Cos(th * 8 + r * 900) * Smooth(.0085, .0070, r) * Smooth(.0010, .0025, r) + .0005 * Smooth(.0082, .0088, r);
            double d = Math.Max(r - .0100, Math.Abs(a.z - .0150) - .0020 - relief);
            foreach (double[] q in new double[][] { Px(1212, 408), Px(1350, 940) }) d = Math.Min(d, Math.Max(CylZ(a, q[0], q[1], .0120, .0166, .0038), -Box(a, P(q[0], q[1], .0166), .005, .0006, .0011, .0002))); return d;
        }));
        g.Add(Dots(P(Bx(1313), By(42), .0046), P(Bx(30), By(40), 0))); g.Add(Can(.182, .344, .066, .0165, 0)); return g;
    }
    // The Salesman: 1911. Round-topped slide, spur hammer, beavertail, wooden diamond grips.
    static List<Part> Colt() {
        List<Part> g = new List<Part>(); V piv = P(0, .030, 0); double rake = -.29;
        g.Add(Gun(0, P(-.054, .044, -.018), P(.158, .088, .018), .0008, delegate (V p) {
            double d = U(Box(p, P(.0520, .0595, 0), .1000, .0110, .0117, .0015), CylR(p, -.048, .152, .0665, .0117, .001), .0008);
            d = Math.Max(d, Math.Min(p.x - .1265, Math.Min(CylR(p, .10, .152, .0665, .0117, .001), CylR(p, .10, .152, .0530, .0090, .001)))); // stepped nose
            for (int i = 0; i < 12; i++) d = Math.Max(d, -Box(Mir(p), P(-.0435 + i * .0023 + (p.y - .061) * .22, .0610, .0122), .00065, .0092, .0013, .0003));
            d = Math.Max(d, -Box(p, P(.0500, .0760, .0080), .0225, .0085, .0092, .002)); d = Math.Max(d, -Box(p, P(.005, .0700, .0118), .0150, .0005, .0010, .0002));
            d = Math.Min(d, Math.Max(Math.Max(Box(p, P(-.030, .0795, 0), .0070, .0036, .0085, .001), (p.x + .030) * .45 + (p.y - .0830) * .89), -Box(p, P(-.030, .0835, 0), .02, .0030, .0017, .0002)));
            return Math.Min(d, Math.Max(Box(p, P(.1390, .0795, 0), .0060, .0036, .0016, .0005), (p.x - .1390) * .45 + (p.y - .0820) * .89));
        }));
        g.Add(Gun(3, P(.020, .040, -.014), P(.172, .082, .014), .0008, delegate (V p) {
            double d = Math.Min(Cyl(p, .026, .170, .0665, .0088), CylR(p, .1510, .1560, .0665, .0108, .0008)); d = Math.Min(d, CylR(p, .1490, .1545, .0530, .0076, .0012));
            double t = Math.Max(Box(p, P(.0350, .0205, 0), .0058, .0112, .0036, .0012), -CylZ(p, .0555, .0205, -1, 1, .0172)); foreach (double y in new double[] { .0138, .0205, .0272 }) t = Math.Max(t, -CylZ(p, .0332, y, -1, 1, .0017)); return Math.Min(d, t);
        }));
        g.Add(Gun(3, P(.028, .006, -.006), P(.046, .036, .006), .0006, delegate (V p) { double t = Math.Max(Box(p, P(.0350, .0205, 0), .0058, .0112, .0036, .0012), -CylZ(p, .0555, .0205, -1, 1, .0172)); foreach (double y in new double[] { .0138, .0205, .0272 }) t = Math.Max(t, -CylZ(p, .0332, y, -1, 1, .0017)); return t; }));
        g.Add(Gun(4, P(-.076, -.102, -.021), P(.114, .080, .021), .0009, delegate (V p) {
            V q = RotZ(p, piv, rake), a = Mir(p); double d = Box(p, P(.0320, .0428, 0), .0790, .0072, .0113, .002); d = Math.Max(d, (p.x - .111) * .5 - (p.y - .0400) * .866);
            d = U(d, Box(q, P(.0008, -.0125, 0), .0252, .0525, .0098, .004), .008); d = Math.Max(d, p.y - .0500); d = U(d, Ell(q, P(-.0240, -.0060, 0), .0060, .0130, .0070), .003);
            double tail = U(Cap(p, P(-.028, .0400, 0), P(-.050, .0435, 0), .0082, .0062), Cap(p, P(-.050, .0435, 0), P(-.0650, .0505, 0), .0060, .0032), .003); d = U(d, Math.Max(tail, a.z - .0092), .003);
            double back = Math.Min(.0040 - Math.Abs(q.z), .018 - Math.Abs(q.y + .036)); if (back > 0 && q.x < -.02) d += Check(q.z, q.y, .0024, .0008);
            d = Math.Min(d, Math.Max(Box(p, P(.0500, .0215, 0), .0305, .0170, .0050, .012), -Box(p, P(.0500, .0228, 0), .0252, .0124, .02, .0098)));
            double ham = U(Cap(p, P(-.0455, .0540, 0), P(-.0550, .0685, 0), .0040, .0034), Cap(p, P(-.0550, .0685, 0), P(-.0655, .0720, 0), .0034, .0022), .002); d = Math.Min(d, Math.Max(ham, a.z - .0034));
            d = Math.Min(d, Box(p, P(-.0310, .0470, -.0126), .0110, .0030, .0020, .001)); d = Math.Min(d, Box(p, P(-.0250, .0502, -.0148), .0080, .0014, .0030, .0008));
            d = Math.Min(d, Cap(p, P(.0330, .0470, -.0120), P(.0060, .0480, -.0125), .0028, .0024)); d = Math.Min(d, Box(p, P(.0040, .0498, -.0136), .0052, .0022, .0026, .0008)); d = Math.Min(d, CylZ(p, .0340, .0465, -.0136, .0128, .0026));
            return Math.Min(d, CylZ(p, .0195, .0195, -.0148, 0, .0040));
        }));
        g.Add(Gun(2, P(-.066, -.102, -.020), P(.034, .046, .020), .0007, delegate (V p) {
            V q = RotZ(p, piv, rake), a = Mir(q); double d = Box(a, P(.0005, -.0140, .0112), .0190, .0470, .0042, .0036), edge = Math.Min(.0160 - Math.Abs(q.x - .0005), .0435 - Math.Abs(q.y + .0140)), dia = 9;
            foreach (double y in new double[] { .0240, -.0520 }) dia = Math.Min(dia, (Math.Abs(q.x - .0005) / .0125 + Math.Abs(q.y - y) / .0190 - 1) * .008);
            if (edge > 0 && dia > 0) d += Check(q.x, q.y * .72, .0024, .0009) * Math.Min(1, Math.Min(edge, dia) / .0008); return d;
        }));
        g.Add(Gun(3, P(-.070, -.106, -.018), P(.032, .046, .018), .0007, delegate (V p) {
            V q = RotZ(p, piv, rake), a = Mir(q); double d = Box(q, P(.0010, -.0670, 0), .0258, .0030, .0104, .0012);
            foreach (double y in new double[] { .0240, -.0520 }) d = Math.Min(d, Math.Max(CylZ(a, .0005, y, .0120, .0160, .0036), -Box(a, P(.0005, y, .0160), .0045, .0006, .0010, .0002))); return d;
        }));
        g.Add(Dots(P(-.0372, .0800, .0044), P(.1335, .0808, 0))); g.Add(Can(.160, .345, .0665, .0185, 1)); return g;
    }

    // The Collector: TEC-9. Tube receiver, vented barrel shroud, magazine ahead of the trigger.
    static List<Part> Tec() {
        List<Part> g = new List<Part>(); V piv = P(0, .030, 0); double rake = -.22;
        g.Add(Gun(0, P(-.140, .040, -.022), P(.206, .096, .022), .0010, delegate (V p) {
            V a = Mir(p); double ry = p.y - .066, rad = Math.Sqrt(ry * ry + p.z * p.z), th = Math.Atan2(p.z, ry), d = CylR(p, -.112, .112, .066, .0165, .001);
            d = Math.Max(d, -Box(p, P(.030, .0665, -.0165), .046, .0030, .0070, .0015)); d = Math.Max(d, -Box(p, P(.046, .0705, .0150), .021, .0085, .0100, .002));
            d = Math.Min(d, CylR(p, -.124, -.098, .066, .0178 + .0005 * Math.Cos(th * 30), .0015)); d = Math.Min(d, Math.Max(CylR(p, .104, .200, .066, .0162, .0008), -Cyl(p, .110, .3, .066, .0128)));
            for (int i = 0; i < 5; i++) { double off = i % 2 == 0 ? 0 : .5, u = th / (Math.PI / 4) + off, f = (u - Math.Floor(u + .5)) * (Math.PI / 4) * rad, x = p.x - .1225 - i * .0160; if (rad > .010) d = Math.Max(d, .0050 - Math.Sqrt(x * x + f * f)); }
            d = Math.Min(d, Math.Max(Box(p, P(-.088, .0860, 0), .0060, .0050, .0065, .001), -Box(p, P(-.088, .0895, 0), .02, .0035, .0017, .0003))); d = Math.Min(d, Math.Max(Box(p, P(.1900, .0855, 0), .0080, .0062, .0016, .0006), (.182 - p.x) * .7 + (p.y - .0840) * .71));
            double loop = Math.Max(Math.Abs(Math.Sqrt((p.x + .1300) * (p.x + .1300) + (p.y - .0590) * (p.y - .0590)) - .0065) - .0014, a.z - .0016); d = Math.Min(d, loop);
            return Math.Min(d, U(Cap(p, P(.0480, .0340, 0), P(.0450, .0200, 0), .0032, .0030), Cap(p, P(.0450, .0200, 0), P(.0505, .0060, 0), .0030, .0024), .002));
        }));
        g.Add(Gun(3, P(-.030, .048, -.044), P(.212, .084, .018), .0010, delegate (V p) {
            double d = Math.Min(Cyl(p, .100, .210, .066, .0080), Math.Max(Cyl(p, -.020, .062, .066, .0142), -Box(p, P(.050, .070, .0140), .014, .0030, .004, .001)));
            return Math.Min(d, U(Cap(p, P(.0600, .0665, -.0120), P(.0600, .0665, -.0300), .0034, .0034), CylZ(p, .0600, .0665, -.0400, -.0270, .0056), .002));
        }));
        g.Add(Gun(1, P(-.120, -.098, -.022), P(.126, .058, .022), .0010, delegate (V p) {
            V q = RotZ(p, piv, rake), a = Mir(p); double d = Box(p, P(.0050, .0400, 0), .1150, .0125, .0152, .004); for (int i = 0; i < 2; i++) d = Math.Max(d, -Box(a, P(-.010, .0365 + i * .0070, .0156), .092, .0012, .0014, .0006));
            d = Math.Max(d, (-.110 - p.x) * .5 - (p.y - .0400) * .866 - .002);
            double grip = Box(q, P(0, -.0200, 0), .0240, .0550, .0145, .008); grip += .0007 * (.5 + .5 * Math.Cos(q.y * 2 * Math.PI / .0070)) * Smooth(.012, .004, Math.Abs(q.y + .028) - .030); d = U(d, grip, .012);
            d = Math.Min(d, Math.Max(Box(p, P(.0480, .0130, 0), .0310, .0200, .0056, .009), -Box(p, P(.0480, .0145, 0), .0255, .0150, .02, .0075)));
            d = U(d, Box(p, P(.0960, .0150, 0), .0225, .0230, .0152, .004), .003); return Math.Min(d, Box(p, P(.0960, -.0060, 0), .0240, .0032, .0165, .0025));
        }));
        g.Add(Gun(4, P(.060, -.175, -.016), P(.136, .000, .016), .0010, delegate (V p) {
            V m = RotZ(p, P(.096, .02, 0), .05), a = Mir(m); double d = Box(m, P(.0960, -.0760, 0), .0168, .0800, .0096, .003); d = Math.Max(d, -Box(a, P(.0930, -.0800, .0100), .0030, .0660, .0013, .0006));
            for (int i = 0; i < 5; i++) d = Math.Max(d, -CylZ(a, .1050, -.0300 - i * .0230, .0060, 1, .0016)); return Math.Min(d, Box(m, P(.0960, -.1570, 0), .0190, .0036, .0116, .002));
        }));
        g.Add(Can(.204, .384, .066, .0200, 2)); return g;
    }
    // The Broker's bat. The lower hand holds the origin; the barrel points +X.
    static double Turned(V p, double[] prof) { // x, radius pairs: a shape off a lathe
        double r = Math.Sqrt(p.y * p.y + p.z * p.z), d = 1e9; bool inside = false;
        for (int i = 0; i + 3 < prof.Length; i += 2) {
            double ax = prof[i], ay = prof[i + 1], ex = prof[i + 2] - ax, ey = prof[i + 3] - ay, t = Cl(((p.x - ax) * ex + (r - ay) * ey) / (ex * ex + ey * ey), 0, 1);
            double dx = p.x - ax - ex * t, dy = r - ay - ey * t; d = Math.Min(d, Math.Sqrt(dx * dx + dy * dy)); if (p.x >= ax && p.x < prof[i + 2] && r < ay + ey * (p.x - ax) / ex) inside = true;
        }
        return inside ? -d : d;
    }
    static List<Part> Bat() {
        List<Part> g = new List<Part>();
        double[] wood = { -.108, 0, -.107, .012, -.100, .0215, -.092, .0230, -.084, .0190, -.076, .0128, .10, .0125, .22, .0140, .34, .0185, .44, .0255, .54, .0315, .64, .0335, .71, .0330, .728, .0290, .7365, .0190, .7400, .0 };
        g.Add(Gun(2, P(-.112, -.036, -.036), P(.745, .036, .036), .0016, delegate (V p) { return Turned(p, wood); }));
        g.Add(Gun(1, P(-.080, -.018, -.018), P(.205, .018, .018), .0009, delegate (V p) { // wound tape
            double r = Math.Sqrt(p.y * p.y + p.z * p.z), th = Math.Atan2(p.z, p.y), u = (p.x / .014 + th / (2 * Math.PI)); u -= Math.Floor(u); return Math.Max(r - .0142 - .0007 * u - Math.Max(0, p.x - .10) * .010, Math.Max(-.074 - p.x, p.x - .195)); }));
        g.Add(Gun(4, P(.425, -.036, -.036), P(.475, .036, .036), .0010, delegate (V p) { double q = Turned(p, wood) - .0004; return Math.Max(q, Math.Min(Math.Abs(p.x - .440) - .0045, Math.Abs(p.x - .458) - .0025)); })); // painted rings
        return g;
    }
    static List<Part> Nails() {
        List<Part> g = new List<Part>(); g.Add(Gun(3, P(.50, -.075, -.075), P(.72, .075, .075), .0013, delegate (V p) {
            double d = 9; for (int i = 0; i < 11; i++) { double a = i * 2.4, x = .535 + (i * 7 % 11) * .0155; V u = P(0, Math.Cos(a), Math.Sin(a)), t = P(.18 * Math.Sin(i * 3.1), 0, 0); d = Math.Min(d, Cap(p, P(x, 0, 0) + u * .024, P(x, 0, 0) + (u + t) * .066, .0021, .0007)); d = Math.Min(d, Math.Max(Cap(p, P(x, 0, 0) - u * .0325, P(x, 0, 0) - u * .0360, .0042, .0042), .0330 - Math.Sqrt(p.y * p.y + p.z * p.z))); } return d; })); return g;
    }

    // Attachments. Each sits at the origin; figure.gd says where it goes on each gun.
    static List<Part> Sight() { // reflex sight
        List<Part> g = new List<Part>();
        g.Add(Gun(0, P(-.026, -.004, -.017), P(.026, .034, .017), .0008, delegate (V p) {
            double d = Box(p, P(0, .003, 0), .022, .005, .0125, .002), hood = Math.Max(Box(p, P(.010, .018, 0), .0055, .0140, .0140, .005), -Box(p, P(.010, .0185, 0), .02, .0112, .0112, .004)); d = Math.Min(d, hood);
            d = Math.Max(d, -Box(p, P(-.010, .009, 0), .006, .002, .006, .001)); return Math.Min(d, CylZ(p, -.004, .004, .012, .0152, .0035)); }));
        g.Add(Gun(9, P(.004, .004, -.013), P(.016, .032, .013), .0009, delegate (V p) { return Box(p, P(.010, .0185, 0), .0008, .0115, .0115, .0004); })); return g;
    }
    static List<Part> Laser() {
        List<Part> g = new List<Part>();
        g.Add(Gun(0, P(-.032, -.022, -.016), P(.034, .006, .016), .0008, delegate (V p) { double d = Box(p, P(0, -.007, 0), .026, .010, .0125, .003); for (int i = 0; i < 4; i++) d = Math.Max(d, -Box(Mir(p), P(-.014 + i * .007, -.007, .0127), .0012, .006, .0010, .0003)); d = Math.Min(d, CylR(p, .018, .030, -.007, .0068, .001)); return Math.Max(d, -Cyl(p, .026, .04, -.007, .0042)); }));
        g.Add(Gun(9, P(.020, -.014, -.006), P(.030, .000, .006), .0006, delegate (V p) { return Cyl(p, .022, .0275, -.007, .0040); })); return g;
    }
    static List<Part> LongMag() {
        List<Part> g = new List<Part>(); g.Add(Gun(4, P(-.026, -.046, -.015), P(.026, .006, .015), .0008, delegate (V p) { double d = Box(p, P(0, -.018, 0), .0195, .022, .0100, .002); for (int i = 0; i < 4; i++) d = Math.Max(d, -CylZ(Mir(p), 0, -.004 - i * .0085, .0088, 1, .0018)); return Math.Min(d, Box(p, P(0, -.0400, 0), .0225, .0035, .0125, .002)); })); return g;
    }
    static List<Part> Well() {
        List<Part> g = new List<Part>(); g.Add(Gun(3, P(-.036, -.016, -.024), P(.036, .012, .024), .0008, delegate (V p) { double k = Cl((.008 - p.y) / .020, 0, 1); return Math.Max(Box(p, P(0, -.002, 0), .0255 + .006 * k, .0095, .0135 + .0055 * k, .003), -Box(p, P(0, -.006, 0), .0195 + .006 * k, .0140, .0105 + .005 * k, .002)); })); return g;
    }
    static List<Part> Comp() { // heavy barrel: a ported steel sleeve
        List<Part> g = new List<Part>(); g.Add(Gun(3, P(-.030, -.028, -.028), P(.030, .028, .028), .0009, delegate (V p) { double r = Math.Sqrt(p.y * p.y + p.z * p.z), th = Math.Atan2(p.z, p.y), d = Math.Max(CylR(p, -.026, .026, 0, .0238, .002), -Cyl(p, -1, 1, 0, .0150)); double u = ((th / (Math.PI / 3)) % 1 + 1) % 1 - .5; return Math.Max(d, .0040 - Math.Sqrt(Math.Pow(u * Math.PI / 3 * r, 2) + Math.Pow(Math.Max(0, Math.Abs(p.x) - .011), 2)) + (r < .017 ? 1 : 0) * 0); })); return g;
    }
    static List<Part> Shoe() { // competition trigger
        List<Part> g = new List<Part>(); g.Add(Gun(9, P(-.008, -.015, -.007), P(.010, .015, .007), .0006, delegate (V p) { return Math.Max(Box(p, P(0, 0, 0), .0052, .0125, .0048, .0015), -CylZ(p, .0205, 0, -1, 1, .0172)); })); return g;
    }

    // The bull mask, moulded rubber, around a head whose joint is at the origin. Faces +X.
    static List<Part> Bull() {
        List<Part> g = new List<Part>(); V c = P(.020, .105, 0);
        Func<V, double> snout = delegate (V p) { V a = Mir(p); double d = Ell(p, P(.150, .030, 0), .074, .060, .066); d = U(d, Ell(a, P(.185, .026, .030), .036, .036, .034), .03); return d; };
        g.Add(Gun(1, P(-.160, -.120, -.150), P(.170, .290, .150), .0030, delegate (V p) { // hide
            V a = Mir(p); double d = Ell(p, c, .128, .150, .108); d = U(d, Ell(p, P(-.035, .000, 0), .090, .115, .088), .05); d = U(d, Ell(p, P(.105, .060, 0), .085, .074, .072), .05);
            d = U(d, Ell(p, P(.082, .004, 0), .092, .074, .078), .04); // jaw
            d = U(d, Cap(a, P(.134, .128, .026), P(.082, .172, .094), .021, .015), .014); // brow, drawn down over the eyes
            d = U(d, Ell(p, P(.055, .238, 0), .058, .034, .050), .03); // poll
            double tuft = 9; for (int i = 0; i < 7; i++) { double q = i - 3; tuft = Math.Min(tuft, Cap(p, P(.060 + .006 * Math.Abs(q), .250, q * .014), P(.128 - .010 * Math.Abs(q), .206 - .006 * (i % 2), q * .018), .013, .004)); } d = U(d, tuft, .008);
            d = Math.Max(d, -Ell(a, P(.130, .106, .062), .030, .015, .021)); // eye sockets
            d = Math.Max(d, -(snout(p) + .004)); double lip = Math.Abs(p.y + .108) - .006; d += .0016 * Math.Sin(p.y * 260 + 3 * Math.Sin(p.z * 60)) * Smooth(-.02, -.09, p.y); // folds in the neck
            return Math.Max(d, -.112 - p.y); }));
        g.Add(Gun(2, P(.060, -.040, -.090), P(.245, .110, .090), .0024, delegate (V p) { // pale muzzle
            V a = Mir(p); double d = snout(p); d = Math.Max(d, -Ell(a, P(.222, .040, .030), .020, .011, .013)); d = Math.Max(d, -Cap(P(p.x, p.y, 0), P(.10, -.012, 0), P(.24, -.004, 0), .0035, .0035)); return d; }));
        g.Add(Gun(3, P(-.030, .150, -.330), P(.120, .420, .330), .0026, delegate (V p) { // horns: out, forward, up
            V a = Mir(p); double d = 9; V q0 = P(.030, .205, .080); double r0 = .0275; for (int i = 1; i <= 14; i++) { double t = i / 14.0; V q1 = P(.030 + .060 * Math.Sin(t * 1.9), .205 - .010 * Math.Sin(t * 3.1) + .175 * t * t * t, .080 + .205 * Math.Sin(t * 1.45)); double r1 = .0275 * (1 - t) + .0035 * t; d = U(d, Cap(a, q0, q1, r0, r1), .004); q0 = q1; r0 = r1; }
            return d + .0006 * Math.Sin(a.z * 420) * Smooth(.18, .10, a.z); }));
        g.Add(Gun(4, P(-.060, .090, -.230), P(.060, .215, .230), .0024, delegate (V p) { // ears, hanging under the horns
            V a = Mir(p), q = RotZ(P(a.z, a.y, a.x), P(.100, .165, 0), -.42); double d = Ell(q, P(.155, .165, -.004), .062, .027, .014); return Math.Max(d, -Ell(q, P(.160, .165, .012), .046, .016, .012)); }));
        g.Add(Gun(8, P(.200, -.045, -.032), P(.252, .030, .032), .0010, delegate (V p) { double y = p.y + .004, r = Math.Sqrt(y * y + p.z * p.z) - .0215; return Math.Sqrt(r * r + (p.x - .230) * (p.x - .230)) - .0036; })); // ring
        g.Add(Gun(0, P(.080, .090, -.095), P(.150, .145, .095), .0014, delegate (V p) { return Ell(Mir(p), P(.110, .106, .060), .024, .016, .021); })); // glassy eyes
        return g;
    }
    static Part Dots(V rear, V front) { // painted sight dots
        return Gun(5, P(rear.x - .003, rear.y - .003, -rear.z - .003), P(front.x + .003, front.y + .003, rear.z + .003), .0009, delegate (V p) { return Math.Min((Mir(p) - rear).Len(), (p - front).Len()) - .0016; });
    }

    static List<Part> Smg() {
        List<Part> g = new List<Part>();
        g.Add(Gun(0, new V(-.14, .01, -.04), new V(.36, .13, .04), .0031, delegate (V p) {
            double d = Box(p, new V(.06, .062, 0), .15, .026, .018, .008); d = Math.Min(d, Cyl(p, .2, .33, .068, .009)); d = Math.Min(d, Cyl(p, .05, .27, .092, .008));
            d = Math.Min(d, Cyl(p, .3, .325, .068, .014)); d = Math.Min(d, Math.Max(Box(p, new V(.285, .1, 0), .008, .02, .012, .008), -Box(p, new V(.285, .102, 0), .02, .012, .008, .006)));
            return Math.Min(d, Box(p, new V(-.03, .098, 0), .014, .012, .01, .003));
        }));
        g.Add(Gun(1, new V(-.38, -.16, -.04), new V(.32, .11, .04), .0036, delegate (V p) {
            V q = RotZ(p, new V(0, .03, 0), -.3); double d = Box(q, new V(0, -.03, 0), .022, .055, .014, .009);
            d = Math.Min(d, Box(p, new V(.215, .058, 0), .065, .024, .023, .01));
            V m = RotZ(p, new V(.1, .03, 0), .16); d = Math.Min(d, Box(m, new V(.1, -.05, 0), .018, .095, .011, .004));
            d = Math.Min(d, Box(p, new V(.0, .03, 0), .08, .012, .015, .004));
            d = Math.Min(d, Cap(p, new V(-.09, .07, 0), new V(-.3, .055, 0), .011, .011)); d = Math.Min(d, Box(p, new V(-.32, .03, 0), .012, .058, .014, .007));
            return Math.Min(d, Math.Max(Box(p, new V(.05, .012, 0), .03, .02, .006, .012), -Box(p, new V(.05, .013, 0), .024, .015, .02, .01)));
        }));
        return g;
    }
    static List<Part> Shotgun() {
        List<Part> g = new List<Part>();
        g.Add(Gun(0, new V(-.12, .02, -.04), new V(.66, .11, .04), .0037, delegate (V p) {
            double d = Box(p, new V(.03, .058, 0), .115, .029, .0185, .01); d = Math.Min(d, Cyl(p, .1, .62, .074, .0125)); d = Math.Min(d, Cyl(p, .1, .55, .045, .0135));
            d = Math.Max(d, -Cyl(p, .58, .7, .074, .0088)); d = Math.Max(d, -Box(p, new V(.05, .066, .018), .036, .01, .008, .003));
            d = Math.Min(d, (p - new V(.612, .09, 0)).Len() - .0045); return Math.Min(d, Box(p, new V(.5, .06, 0), .01, .03, .016, .004));
        }));
        g.Add(Gun(2, new V(-.46, -.1, -.05), new V(.46, .09, .05), .0042, delegate (V p) {
            double d = U(Cap(p, new V(-.07, .045, 0), new V(-.15, .005, 0), .021, .019), Cap(new V(p.x, p.y, p.z * 1.5), new V(-.17, .0, 0), new V(-.4, -.025, 0), .026, .052), .05);
            d = Math.Max(d, -.42 - p.x); double pump = Box(p, new V(.34, .045, 0), .08, .024, .024, .014); pump += .0016 * Math.Sin(p.x * 420); return Math.Min(d, pump);
        }));
        g.Add(Gun(1, new V(-.04, -.03, -.02), new V(.09, .05, .02), .0026, delegate (V p) { return Math.Min(Math.Max(Box(p, new V(.02, .012, 0), .034, .022, .006, .012), -Box(p, new V(.02, .013, 0), .028, .017, .02, .01)), Cap(p, new V(.015, .028, 0), new V(.018, .006, 0), .0035, .003)); }));
        return g;
    }

    // -------------------------------------------------- surface nets + output
    class Mesh { public List<V> P = new List<V>(), N = new List<V>(); public List<int> T = new List<int>(); public double[] W; } // W: 0.5 flat, above on outer edges, below in creases

    static Mesh Net(Part q) {
        double c = q.Cell * 1.35; int nx = (int)((q.Hi.x - q.Lo.x) / c) + 2, ny = (int)((q.Hi.y - q.Lo.y) / c) + 2, nz = (int)((q.Hi.z - q.Lo.z) / c) + 2;
        float[] g = new float[nx * ny * nz]; Func<int, int, int, int> id = delegate (int x, int y, int z) { return (z * ny + y) * nx + x; };
        Parallel.For(0, nz, delegate (int z) { for (int y = 0; y < ny; y++) for (int x = 0; x < nx; x++) {
            bool rim = x == 0 || y == 0 || z == 0 || x == nx - 1 || y == ny - 1 || z == nz - 1;
            double v = q.F(new V(q.Lo.x + x * c, q.Lo.y + y * c, q.Lo.z + z * c)); g[id(x, y, z)] = (float)(rim ? Math.Max(v, c * .2) : v); } });
        int[] map = new int[g.Length]; for (int i = 0; i < map.Length; i++) map[i] = -1; Mesh m = new Mesh();
        int[,] E = { { 0, 1 }, { 2, 3 }, { 4, 5 }, { 6, 7 }, { 0, 2 }, { 1, 3 }, { 4, 6 }, { 5, 7 }, { 0, 4 }, { 1, 5 }, { 2, 6 }, { 3, 7 } };
        double[] k = new double[8];
        for (int z = 0; z < nz - 1; z++) for (int y = 0; y < ny - 1; y++) for (int x = 0; x < nx - 1; x++) {
            int neg = 0; for (int i = 0; i < 8; i++) { k[i] = g[id(x + (i & 1), y + ((i >> 1) & 1), z + (i >> 2))]; if (k[i] < 0) neg++; }
            if (neg == 0 || neg == 8) continue; V s = new V(); int n = 0;
            for (int e = 0; e < 12; e++) { int a = E[e, 0], b = E[e, 1]; if ((k[a] < 0) == (k[b] < 0)) continue; double t = k[a] / (k[a] - k[b]);
                s = s + new V(Mix(a & 1, b & 1, t), Mix((a >> 1) & 1, (b >> 1) & 1, t), Mix(a >> 2, b >> 2, t)); n++; }
            s = s * (1.0 / n); map[id(x, y, z)] = m.P.Count; m.P.Add(new V(q.Lo.x + (x + s.x) * c, q.Lo.y + (y + s.y) * c, q.Lo.z + (z + s.z) * c));
        }
        V[] nn = new V[m.P.Count]; double h = c * .6;
        Parallel.For(0, m.P.Count, delegate (int i) { V p = m.P[i]; V v = new V(q.F(p + new V(h, 0, 0)) - q.F(p - new V(h, 0, 0)), q.F(p + new V(0, h, 0)) - q.F(p - new V(0, h, 0)), q.F(p + new V(0, 0, h)) - q.F(p - new V(0, 0, h))); double l = v.Len(); nn[i] = l < 1e-9 ? new V(0, 1, 0) : v * (1 / l); });
        m.N.AddRange(nn); m.W = new double[m.P.Count];
        Parallel.For(0, m.P.Count, delegate (int i) { V p = m.P[i], n = nn[i], t = n.Cross(Math.Abs(n.y) < .8 ? new V(0, 1, 0) : new V(1, 0, 0)); t = t * (1 / t.Len()); V u = n.Cross(t); double e = .0016, s = q.F(p + t * e) + q.F(p - t * e) + q.F(p + u * e) + q.F(p - u * e); m.W[i] = Cl(.5 + s / e * .5, 0, 1); });        for (int z = 1; z < nz - 1; z++) for (int y = 1; y < ny - 1; y++) for (int x = 1; x < nx - 1; x++) {
            bool a = g[id(x, y, z)] < 0;
            if (a != (g[id(x + 1, y, z)] < 0)) Quad(m, map[id(x, y - 1, z - 1)], map[id(x, y, z - 1)], map[id(x, y, z)], map[id(x, y - 1, z)], a);
            if (a != (g[id(x, y + 1, z)] < 0)) Quad(m, map[id(x - 1, y, z - 1)], map[id(x - 1, y, z)], map[id(x, y, z)], map[id(x, y, z - 1)], a);
            if (a != (g[id(x, y, z + 1)] < 0)) Quad(m, map[id(x - 1, y - 1, z)], map[id(x, y - 1, z)], map[id(x, y, z)], map[id(x - 1, y, z)], a);
        }
        return m;
    }
    // Godot wants clockwise front faces, so an outward (counter-clockwise) quad is written reversed.
    static void Quad(Mesh m, int a, int b, int c, int d, bool outward) {
        if (a < 0 || b < 0 || c < 0 || d < 0) return;
        int[] t = outward ? new int[] { a, c, b, a, d, c } : new int[] { a, b, c, a, c, d }; m.T.AddRange(t);
    }

    static void Save(string path, List<Part> parts) {
        Mesh[] ms = new Mesh[parts.Count]; for (int i = 0; i < ms.Length; i++) ms[i] = Net(parts[i]);
        int tris = 0;
        using (BinaryWriter w = new BinaryWriter(File.Create(path))) {
            w.Write(ms.Length); w.Write(0);
            for (int s = 0; s < ms.Length; s++) {
                Mesh m = ms[s]; tris += m.T.Count / 3; w.Write(parts[s].Mat); w.Write(m.P.Count); w.Write(m.T.Count);
                foreach (V p in m.P) { w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); }
                foreach (V p in m.N) { w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); }
                foreach (V p in m.P) { w.Write((float)p.z); w.Write((float)p.y); }
                for (int i = 0; i < m.P.Count; i++) { w.Write((float)m.P[i].x); w.Write((float)m.W[i]); }
                foreach (int t in m.T) w.Write(t);
            }
        }
        Console.WriteLine(Path.GetFileName(path) + ": " + tris + " triangles");
    }

    // The same gun with far fewer triangles, for when the camera is overhead.
    static List<Part> Light(List<Part> g) { foreach (Part p in g) p.Cell *= p.Cell < .0007 ? 3.6 : 2.9; return g; }

    public static void Guns(string dir) {
        Save(Path.Combine(dir, "gun_bat.bin"), Bat()); Save(Path.Combine(dir, "gun_bat_far.bin"), Light(Bat())); Save(Path.Combine(dir, "mask_bull_far.bin"), Light(Bull())); Save(Path.Combine(dir, "att_nails.bin"), Nails()); Save(Path.Combine(dir, "mask_bull.bin"), Bull());
        Save(Path.Combine(dir, "att_sight.bin"), Sight()); Save(Path.Combine(dir, "att_laser.bin"), Laser()); Save(Path.Combine(dir, "att_mag.bin"), LongMag()); Save(Path.Combine(dir, "att_well.bin"), Well()); Save(Path.Combine(dir, "att_barrel.bin"), Comp()); Save(Path.Combine(dir, "att_trigger.bin"), Shoe());
        Save(Path.Combine(dir, "gun_beretta_far.bin"), Light(Beretta())); Save(Path.Combine(dir, "gun_1911_far.bin"), Light(Colt())); Save(Path.Combine(dir, "gun_tec9_far.bin"), Light(Tec()));
        Save(Path.Combine(dir, "gun_beretta.bin"), Beretta()); Save(Path.Combine(dir, "gun_1911.bin"), Colt()); Save(Path.Combine(dir, "gun_tec9.bin"), Tec()); Save(Path.Combine(dir, "gun_guard.bin"), Pistol(false));
        Save(Path.Combine(dir, "gun_elite.bin"), Smg()); Save(Path.Combine(dir, "gun_heavy.bin"), Shotgun());
    }
}
