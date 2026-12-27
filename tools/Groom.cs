// Grows hair and beards strand by strand. Roots are scattered where the skin texture shows a scalp,
// each strand follows its style's flow, slides over the skull, ears, neck and collar, then clumps with its
// neighbours. Written as models/<name>.hair, in metres relative to the head joint. People with a choice of
// hairstyles keep beard and brows there, and each style in models/<name>@<style>.hair with its base layer beside it.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

public class Strand { public V[] P; public double[] Occ; public double Seed, Wide = 1; }

public static partial class Human {
    // ------------------------------------------------- distance to the skin
    class Field {
        V lo; double c = .008; int nx, ny, nz; float[] g;
        public Field(List<V> p, List<V> n, V a, V b) {
            lo = a; nx = (int)((b.x - a.x) / c) + 2; ny = (int)((b.y - a.y) / c) + 2; nz = (int)((b.z - a.z) / c) + 2; g = new float[nx * ny * nz]; V[] P = p.ToArray(), N = n.ToArray();
            Parallel.For(0, nz, delegate (int z) { for (int y = 0; y < ny; y++) for (int x = 0; x < nx; x++) { V q = new V(lo.x + x * c, lo.y + y * c, lo.z + z * c); double best = 1e9, ws = 0, ds = 0; for (int i = 0; i < P.Length; i++) { double dx = q.x - P[i].x, dy = q.y - P[i].y, dz = q.z - P[i].z, d = dx * dx + dy * dy + dz * dz; if (d < best) best = d; }
                double r = Math.Sqrt(best) + .006, r2 = r * r; for (int i = 0; i < P.Length; i++) { V e = q - P[i]; double d = e.Dot(e); if (d > r2) continue; double w = 1 / (d + 1e-6); ws += w; ds += w * e.Dot(N[i]); } double s = ds / ws; double far = Math.Sqrt(best); g[(z * ny + y) * nx + x] = (float)(far > .02 ? (s < 0 ? -far : far) : s); } });
        }
        public double At(V p) {
            double x = Cl((p.x - lo.x) / c, 0, nx - 1.001), y = Cl((p.y - lo.y) / c, 0, ny - 1.001), z = Cl((p.z - lo.z) / c, 0, nz - 1.001); int i = (int)x, j = (int)y, k = (int)z; x -= i; y -= j; z -= k; Func<int, int, int, double> q = delegate (int a, int b, int d) { return g[((k + d) * ny + j + b) * nx + i + a]; };
            return Mix(Mix(Mix(q(0, 0, 0), q(1, 0, 0), x), Mix(q(0, 1, 0), q(1, 1, 0), x), y), Mix(Mix(q(0, 0, 1), q(1, 0, 1), x), Mix(q(0, 1, 1), q(1, 1, 1), x), y), z);
        }
        public V Up(V p) { double h = .006; return Unit(new V(At(p + new V(h, 0, 0)) - At(p - new V(h, 0, 0)), At(p + new V(0, h, 0)) - At(p - new V(0, h, 0)), At(p + new V(0, 0, h)) - At(p - new V(0, 0, h)))); }
    }

    class Root3 { public V P, N; public double U, W; }
    class Head { public V C, Eye, Mouth, Joint, Rad; public double Top, Ear; public Field Skin; public Near Lug; public List<V[]> Tri = new List<V[]>(), Nor = new List<V[]>(); public List<double[]> UV = new List<double[]>(); }

    static float[] scalp; const int SM = 256;
    static double Scalp(double u, double v) { // 1 where the skin texture is painted as shaved scalp
        if (scalp == null) { scalp = new float[SM * SM]; using (Bitmap a = new Bitmap(Path.Combine(Src, "skins", "young_caucasian_male", "young_lightskinned_male_diffuse.png"))) using (Bitmap b = new Bitmap(SM, SM)) { using (Graphics g = Graphics.FromImage(b)) { g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBilinear; g.DrawImage(a, 0, 0, SM, SM); } for (int y = 0; y < SM; y++) for (int x = 0; x < SM; x++) { Color c = b.GetPixel(x, y); scalp[y * SM + x] = (float)Smooth(.735, .625, (c.R * .3 + c.G * .6 + c.B * .1) / 255.0); } } }
        double fx = Cl(u * SM - .5, 0, SM - 1.01), fy = Cl(v * SM - .5, 0, SM - 1.01); int i = (int)fx, j = (int)fy; fx -= i; fy -= j; return Mix(Mix(scalp[j * SM + i], scalp[j * SM + i + 1], fx), Mix(scalp[j * SM + SM + i], scalp[j * SM + SM + i + 1], fx), fy);
    }

    static Head Study(Rest r, V[] m, V[] bp, V[] bn, double[][] bw, List<Bit> bits) {
        Head h = new Head(); h.Joint = r.J[4]; Func<string, V> at = delegate (string n) { return r.M[Id[n]].At(Joint(m, Id[n])); };
        h.Eye = at("eye.R"); h.Mouth = (at("oris05") + at("oris01")) * .5; double x0 = 9, x1 = -9, z1 = -9; h.Top = 0; List<V> cp = new List<V>(), cn = new List<V>();
        for (int i = 0; i < 13380; i++) { if (bw[i][4] + bw[i][3] + bw[i][2] < .5 || bp[i].y < r.J[2].y + .08) continue; cp.Add(bp[i]); cn.Add(bn[i]); if (bw[i][4] < .9) continue; h.Top = Math.Max(h.Top, bp[i].y); if (bp[i].y > h.Eye.y + .035) { x0 = Math.Min(x0, bp[i].x); x1 = Math.Max(x1, bp[i].x); z1 = Math.Max(z1, bp[i].z); } }
        foreach (Bit b in bits) if (b.Mat == JACKET || b.Mat == SHIRT) for (int i = 0; i < b.P.Count; i += 2) if (b.P[i].y > r.J[2].y + .08 && b.P[i].y < h.Mouth.y - .02 && Math.Abs(b.P[i].z) < .24) { cp.Add(b.P[i]); cn.Add(b.N[i]); }
        h.Rad = new V((x1 - x0) * .5, 0, z1); h.C = new V((x0 + x1) * .5, h.Top - (x1 - x0) * .52, 0); h.Rad.y = h.Top - h.C.y; h.Ear = h.Eye.y - .012; h.Lug = Lugs(bp, bn);
        h.Skin = new Field(cp, cn, new V(h.C.x - .22, r.J[2].y + .06, -.24), new V(h.C.x + .22, h.Top + .12, .24));
        for (int f = 0; f < Body.F.Count; f++) { if (Body.G[f] != "body") continue; int[] v = Body.F[f]; bool ok = true; foreach (int q in v) ok = ok && bw[q][4] > .5; if (!ok) continue; for (int k = 1; k + 1 < v.Length; k++) { h.Tri.Add(new V[] { bp[v[0]], bp[v[k]], bp[v[k + 1]] }); h.Nor.Add(new V[] { bn[v[0]], bn[v[k]], bn[v[k + 1]] }); int[] t = Body.FT[f]; double[] a = Body.T[t[0]], b = Body.T[t[k]], c = Body.T[t[k + 1]]; h.UV.Add(new double[] { a[0], 1 - a[1], b[0], 1 - b[1], c[0], 1 - c[1] }); } }
        return h;
    }

    static List<Root3> Scatter(Head h, int want, Random rnd, Func<V, V, double, double> density) {
        double[] cum = new double[h.Tri.Count]; double s = 0; for (int i = 0; i < cum.Length; i++) { V[] t = h.Tri[i]; s += (t[1] - t[0]).Cross(t[2] - t[0]).Len(); cum[i] = s; } List<Root3> o = new List<Root3>(); int tries = 0;
        while (o.Count < want && tries++ < want * 400) { double q = rnd.NextDouble() * s; int i = Array.BinarySearch(cum, q); if (i < 0) i = ~i; if (i >= cum.Length) continue; double a = Math.Sqrt(rnd.NextDouble()), b = rnd.NextDouble(); double w0 = 1 - a, w1 = a * (1 - b), w2 = a * b; V[] t = h.Tri[i], n = h.Nor[i]; double[] u = h.UV[i];
            V p = t[0] * w0 + t[1] * w1 + t[2] * w2, nn = Unit(n[0] * w0 + n[1] * w1 + n[2] * w2); double m = Scalp(u[0] * w0 + u[2] * w1 + u[4] * w2, u[1] * w0 + u[3] * w1 + u[5] * w2); double d = density(p, nn, m); if (rnd.NextDouble() < d) { Root3 r = new Root3(); r.P = p; r.N = nn; r.U = m; r.W = d; o.Add(r); } }
        return o;
    }

    // `steer` gives the wanted direction at a point; the strand turns toward it at rate `turn` per metre.
    static V[] Grow(Head h, V p, V d, double len, int n, double off, double turn, Func<V, double, V> steer) {
        V[] o = new V[n]; o[0] = p; int sub = 5; double ds = len / ((n - 1) * sub); d = Unit(d);
        for (int i = 1; i < n; i++) { for (int s = 0; s < sub; s++) { double t = ((i - 1) * sub + s) / (double)((n - 1) * sub); V w = steer(p, t); d = Unit(d + (Unit(w) - d) * Math.Min(1, turn * ds)); p = p + d * ds; double lift = off * Smooth(0, .12, t) + .0008, q = h.Skin.At(p); if (q < lift) { V u = h.Skin.Up(p); p = p + u * (lift - q); double into = d.Dot(u); if (into < 0) d = Unit(d - u * into); } } o[i] = p; } return o;
    }

    static Func<V, V, double, double> scalpArea, beardArea;
    static List<Strand> Hair(Person k, Head h, int seed, out int nodes) {
        Random rnd = new Random(seed); string st = k.Style; Func<double> R = delegate { return rnd.NextDouble(); }; Func<double> S = delegate { return rnd.NextDouble() * 2 - 1; };
        // Hairline: the painted scalp, trimmed so nothing grows on the ears, face or low neck.
        // Hairline height above the eyes, going round from the brow to the nape.
        double[] la = { 0, .30, .62, .88, 1.08, 1.22, 1.40, 1.46, 1.98, 2.10, 2.50, 3.15 }, ly = { .057, .058, .061, .050, .034, .006, -.018, .031, .031, -.018, -.060, -.078 }; double high = st == "bald" ? .02 : st == "long" ? .003 : 0;
        Func<V, V, double, double> area = delegate (V p, V n, double m) {
            double az = Math.Atan2(Math.Abs(p.z), p.x - h.C.x), y = p.y - h.Eye.y; int i = 0; while (i < la.Length - 2 && az > la[i + 1]) i++; double line = Mix(ly[i], ly[i + 1], Cl((az - la[i]) / (la[i + 1] - la[i]), 0, 1)) + (az < 1 ? high : 0);
            line += .0035 * Math.Sin(p.z * 310) + .002 * Math.Sin(p.z * 720 + 1); if (y < .034 && az > 1.40 && az < 2.0 && Math.Abs(p.z) > h.Rad.z - .012) return 0; double d = Smooth(line - .001, line + .010, y) * Mix(.88, 1, Smooth(line, line + .02, y));
            if (st == "mohawk") d *= Math.Abs(p.z) < .030 ? 1 : .55;
            if (st == "bald") d *= Math.Max(Smooth(.062, .040, y) * Smooth(.95, 1.25, az), .02); return d;
        }; scalpArea = area;
        // Counts are guide hairs. The game draws several strands round each one (see Kids).
        int count; double clump; int per;
        switch (st) { case "long": count = 8600; nodes = 14; clump = .50; per = 60; break; case "spiky": count = 7600; nodes = 7; clump = .62; per = 46; break; case "coil": count = 7600; nodes = 13; clump = .10; per = 16; break; case "slick": count = 7000; nodes = 10; clump = .35; per = 60; break;
            case "pony": count = 7600; nodes = 14; clump = .25; per = 60; break; case "side": count = 7600; nodes = 8; clump = .42; per = 60; break; case "pomp": count = 8600; nodes = 12; clump = .42; per = 60; break; case "tousle": count = 8600; nodes = 10; clump = .55; per = 48; break; 
            case "quiff": count = 9000; nodes = 10; clump = .72; per = 84; break; case "curtain": count = 8600; nodes = 13; clump = .55; per = 70; break; case "mullet": count = 9000; nodes = 13; clump = .62; per = 64; break; case "mohawk": count = 8200; nodes = 9; clump = .60; per = 70; break;
            case "buzz": count = 9000; nodes = 4; clump = .10; per = 12; break; case "fade": count = 8800; nodes = 9; clump = .30; per = 18; break; case "afro": count = 9400; nodes = 14; clump = .12; per = 20; break; case "locs": count = 8200; nodes = 14; clump = .96; per = 74; break; case "knot": count = 8200; nodes = 16; clump = .30; per = 60; break;
            case "bald": count = 3000; nodes = 4; clump = .2; per = 14; break; default: count = 8000; nodes = 5; clump = .38; per = 24; break; }
        List<Root3> roots = Scatter(h, count, rnd, area); int nn = nodes; V tie = new V(h.C.x - h.Rad.x - .012, h.Eye.y + .055, 0); Strand[] o = new Strand[roots.Count];
        double[] rs = new double[roots.Count * 6]; for (int i = 0; i < rs.Length; i++) rs[i] = rnd.NextDouble();
        Parallel.For(0, roots.Count, delegate (int i) {
            Root3 q = roots[i]; double r0 = rs[i * 6], r1 = rs[i * 6 + 1], r2 = rs[i * 6 + 2] * 2 - 1, r3 = rs[i * 6 + 3] * 2 - 1, r4 = rs[i * 6 + 4] * 2 - 1, r5 = rs[i * 6 + 5]; double sd = q.P.z >= 0 ? 1 : -1, az = Math.Atan2(Math.Abs(q.P.z), q.P.x - h.C.x), y = q.P.y - h.Eye.y; V jit = new V(r2, r3, r4); Strand s = new Strand(); s.Seed = r5; V[] p;
            if (st == "long") {
                // Swept back off the forehead from a loose parting, tucked behind the ears, falling to the collar.
                double part = q.P.z - .018, front = Smooth(2.1, .9, az), ps = (part >= 0 ? 1 : -1) * front; double len = Mix(.205, .285, r0) * Mix(1, .68, Smooth(1.5, 3.0, az)); bool lock_ = az > .55 && az < 1.15 && r1 < .22;
                p = Grow(h, q.P, q.N * Mix(.7, 1.25, front) + new V(-.6, .35, ps * .30) + jit * .16, len, nn, .002 + Mix(.007, .026, Smooth(.030, .090, y)) * Math.Pow(r1, .6), 52, delegate (V a, double t) { double fall = Smooth(.05, .46, t * .95 + (h.Top - a.y) * 3.2 - .10); V back = new V(-1, -.12, ps * .40 * Smooth(.09, 0, Math.Abs(part))); if (lock_) back = new V(-.35, -.6, sd * .35); V down = new V(lock_ ? .06 : Mix(.42, -.10, Smooth(h.Eye.y - .06, h.Eye.y + .05, a.y)) * (az > 1.3 ? 1 : .3), -1, sd * (a.y < h.Eye.y ? -.55 * Smooth(.050, .085, Math.Abs(a.z)) : Mix(.06, -.10, front))); V tuck = new V(0, 0, -sd * 1.3 * Smooth(h.Rad.z + .010, h.Rad.z + .034, Math.Abs(a.z))); return back * (1 - fall) + down * fall + tuck + jit * .10; });
            } else if (st == "spiky") {
                double top = Smooth(.045, .100, y); double len = Mix(.024, .066, Math.Pow(top, .8)) * Mix(.68, 1.15, r0); V up = q.N * Mix(.80, 1.0, top) + new V(.35 * top * Smooth(1.6, .4, az) - .35 * (1 - top), .55 * top - .75 * (1 - top), 0) + jit * .30; p = Grow(h, q.P, up, len, nn, .001 + .006 * r1, 22, delegate (V a, double t) { return up + new V(.22, .10 * top - .45 * t, 0) + jit * (.5 * t); });
            } else if (st == "coil") {
                double len = Mix(.018, .043, Smooth(-.02, .09, y)) * Mix(.70, 1.12, r0); V a1 = Unit(q.N.Cross(new V(.3, .2, .9))), a2 = q.N.Cross(a1); double turns = Mix(2.0, 4.0, r1), rad = Mix(.0020, .0040, r5), ph = r0 * 20; p = new V[nn]; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), an = ph + t * turns * 6.2832; p[j] = q.P + (q.N + jit * .22) * (len * t) + (a1 * Math.Cos(an) + a2 * Math.Sin(an)) * (rad * Smooth(0, .15, t)); }
            } else if (st == "slick") {
                p = Grow(h, q.P, q.N * .35 + new V(-1, .1, 0), Mix(.085, .130, r0) * Mix(1, .60, Smooth(1.6, 2.8, az)), nn, .002 + Mix(.009, .027, Smooth(.02, .09, y)) * Math.Pow(r1, .6), 55, delegate (V a, double t) { return new V(-1, -.25 - .9 * Smooth(1.3, 2.6, Math.Atan2(Math.Abs(a.z), a.x - h.C.x)), sd * -.12) + jit * .04; });
            } else if (st == "pony") {
                double tail = Mix(.20, .29, r0); V goal = tie + jit * .008; double way = (goal - q.P).Len() * 1.18; int bend = Math.Max(3, (int)Math.Round(nn * .42)); V[] a = Grow(h, q.P, q.N * .3 + Unit(goal - q.P), way, bend, .002 + .020 * Math.Pow(r1, .6), 60, delegate (V b, double t) { return Unit(goal - b) + h.Skin.Up(b) * .25 * (1 - t); }); p = new V[nn]; for (int j = 0; j < bend; j++) { double t = j / (bend - 1.0); p[j] = a[j] + (goal - a[bend - 1]) * (t * t); } V dir = new V(-1, .25, 0); V pos = goal; double ds = tail / (nn - bend); for (int j = bend; j < nn; j++) { double t = (j - bend + 1.0) / (nn - bend); dir = Unit(dir * .55 + new V(-.12, -1, 0) + jit * .10); pos = pos + dir * ds; p[j] = pos + new V(jit.x, 0, jit.z) * (.016 * Math.Sin(Math.PI * Math.Min(1, t * .9 + .05))); }
            } else if (st == "quiff") {
                // Tight sides, and heavy locks on top thrown up off the brow and over to one side.
                double top = Smooth(.040, .088, y), fr = Smooth(2.4, .3, az); double len = Mix(.0065, Mix(.040, .088, fr), Math.Pow(top, 1.3)) * Mix(.78, 1.12, r0); double lean = Mix(-.55, .45, Smooth(-.05, .05, q.P.z + .012));
                p = Grow(h, q.P, q.N * Mix(.5, 1.0, top) + new V(.45 * top * fr - .45 * (1 - top), .75 * top - .7 * (1 - top), .15 * lean * top) + jit * .14, len, nn, .001 + .014 * Math.Pow(r1, .7) * top, 46, delegate (V a, double t) { double roll = Smooth(.25, .95, t); return new V(Mix(.42 * fr, -.95, roll) * top - .5 * (1 - top), Mix(.95, .12, roll) * top - .9 * (1 - top), (lean * .75 + .25) * roll * top) + jit * .10; });
            } else if (st == "curtain") {
                // Parted down the middle, falling in two curves past the cheekbones.
                double part = q.P.z + .004 + jit.x * .003, ps = part >= 0 ? 1 : -1, fr = Smooth(2.2, .7, az); double len = Mix(.095, .150, r0) * Mix(1, .72, Smooth(1.7, 3.0, az));
                p = Grow(h, q.P, q.N * Mix(.7, 1.15, fr) + new V(.10 * fr - .3, .30, ps * .55 * fr) + jit * .12, len, nn, .002 + Mix(.005, .016, Smooth(.030, .090, y)) * Math.Pow(r1, .6), 58, delegate (V a, double t) { double fall = Smooth(.10, .60, t + (h.Top - a.y) * 3.0 - .10); V over = new V(-.40 + .25 * fr, -.30, ps * .62 * Smooth(3.0, 1.6, az) * Smooth(.105, .070, Math.Abs(a.z))); V down = new V(Mix(-.22, .16, fr) * (1 - 1.5 * t), -1, -ps * .10 * t); return over * (1 - fall) + down * fall + jit * .07; });
            } else if (st == "mullet") {
                // Choppy on top, clipped over the ears, and long down the back of the neck.
                double top = Smooth(.030, .085, y), back = Smooth(1.95, 2.45, az), fr = Smooth(1.6, .5, az); double len = Mix(Mix(.014, .062, top), .165, back * Smooth(.085, .02, y)) * Mix(.75, 1.12, r0); V go = new V(Mix(-.7, .25, fr), .25, Math.Sin(q.P.x * 57 + q.P.z * 33) * .55);
                p = Grow(h, q.P, q.N * Mix(.6, 1.0, top) + go * .6 + jit * .2, len, nn, .002 + .020 * Math.Pow(r1, .6) * Math.Max(top, back * .5), 44, delegate (V a, double t) { return Mixv(go + new V(0, .5 - 1.7 * t, 0) + h.Skin.Up(a) * (.4 * (1 - t)), new V(Mix(.10, -.30, t), -1, sd * Mix(-.10, .10, t)), back) + jit * .14; });
            } else if (st == "mohawk") {
                double strip = Smooth(.034, .024, Math.Abs(q.P.z)) * Smooth(-.02, .02, y); double len = Mix(.0028, .086 * Mix(.72, 1, Smooth(3.0, 1.2, az)), strip) * Mix(.85, 1.08, r0); V up = Unit(new V(q.P.x - h.C.x, (q.P.y - h.C.y) * 1.25, 0));
                p = Grow(h, q.P, strip > .1 ? up + new V(0, 0, -q.P.z * 9) + jit * .08 : q.N + new V(-.5, -.5, 0), len, nn, .0008 + .003 * r1, 30, delegate (V a, double t) { return strip > .1 ? up + new V(-.42 * t, .12 * t, -a.z * 14) + jit * .07 : new V(-.6, -.6, 0) + q.N * .3; });
            } else if (st == "buzz") {
                double top = Smooth(.0, .09, y); V up = q.N * .9 + new V(-.25, -.35 * (1 - top), 0) + jit * .2; p = Grow(h, q.P, up, Mix(.0035, .0075, top) * Mix(.8, 1.15, r0), nn, .0005, 10, delegate (V a, double t) { return up; });
            } else if (st == "fade" || st == "afro") {
                // Tight coils: stacked on top over shaved sides, or grown out into a full round.
                bool big = st == "afro"; double rise = big ? Smooth(-.05, .07, y) : Smooth(.028, .080, y); double len = (big ? Mix(.050, .082, rise) : Mix(.0016, .038, rise * rise)) * Mix(.80, 1.08, r0); V a1 = Unit(q.N.Cross(new V(.3, .2, .9))), a2 = q.N.Cross(a1), goes = Unit(big ? q.N * .55 + Unit(q.P - h.C) * .6 : q.N * .6 + new V(.08, .7 * rise, 0)); double turns = big ? Mix(4, 7, r1) : Mix(1.5, 3.2, r1), rad = Mix(.0018, .0036, r5) * (big ? 1.1 : rise), ph = r0 * 20;
                p = new V[nn]; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), an = ph + t * turns * 6.2832; p[j] = q.P + (goes + jit * .16) * (len * t) + (a1 * Math.Cos(an) + a2 * Math.Sin(an)) * (rad * Smooth(0, .15, t)); }
            } else if (st == "locs") {
                // Ropes of hair hanging from a loose crown to the collar.
                double part = q.P.z + .010, ps = part >= 0 ? 1 : -1, fr = Smooth(1.9, .5, az); double len = Mix(.150, .215, .5 + .5 * Math.Sin(q.P.z * 90 + q.P.x * 70)) * Mix(1, .74, Smooth(1.6, 3.0, az));
                p = Grow(h, q.P, q.N * 1.0 + new V(-.45, .45, ps * .35 * fr), len, nn, .004 + Mix(.006, .020, Smooth(.02, .09, y)), 40, delegate (V a, double t) { double fall = Smooth(.12, .55, t * .8 + (h.Top - a.y) * 2.4 - .10); return new V(-.85, -.05, ps * .65 * fr) * (1 - fall) + new V(a.y < h.Eye.y ? .02 : -.12, -1, sd * Mix(.10, -.12, t)) * fall; });
            } else if (st == "knot") {
                // Drawn up tight to the crown and wound into a knot.
                V goal = new V(h.C.x - h.Rad.x * .80, h.Top + .002, 0) + jit * .006; double way = (goal - q.P).Len() * 1.14; int bend = nn / 2; V[] a = Grow(h, q.P, q.N * .3 + Unit(goal - q.P), way, bend, .002 + .010 * Math.Pow(r1, .7), 60, delegate (V b, double t) { return Unit(goal - b) + h.Skin.Up(b) * .25 * (1 - t); }); p = new V[nn]; for (int j = 0; j < bend; j++) { double t = j / (bend - 1.0); p[j] = a[j] + (goal - a[bend - 1]) * (t * t); }
                V ax = Unit(new V(-.75, .66, 0)), e1 = new V(0, 0, 1), e2 = ax.Cross(e1), mid = goal + ax * .020; double ph = Math.Atan2(q.P.z, q.P.x - h.C.x) + r4 * .5, big = Mix(.012, .027, Math.Pow(r1, .5)), tall = r3 * .013; for (int j = bend; j < nn; j++) { double t = (j - bend + 1.0) / (nn - bend), an = ph + t * 4.4, rr = Mix(.35, 1, Smooth(0, .3, t)) * big; p[j] = Mixv(p[bend - 1], mid + (e1 * Math.Cos(an) + e2 * Math.Sin(an)) * rr + ax * (tall * Smooth(0, .4, t)), Smooth(0, .22, t)); }
            } else if (st == "side") {
                double part = q.P.z + .034 + jit.x * .004, ps = part >= 0 ? 1 : -1; double top = Smooth(.03, .085, y), fr = Smooth(1.7, .6, az); double len = Mix(.026, ps > 0 ? .108 : .074, top) * Mix(.82, 1.1, r0);
                p = Grow(h, q.P, q.N * Mix(.55, 1.25, top * fr) + new V(.10 * fr - .25, .10 * top, ps * .55 * top * Smooth(2.5, 1.5, az)) + jit * .16, len, nn, .003 + .034 * Math.Pow(r1, .6) * top, 62, delegate (V a, double t) { double over = Smooth(.035, .075, Math.Abs(a.z)); return new V(-.55 + .35 * fr, -.12 - 1.1 * over - .5 * (1 - top), ps * .9 * top * (1 - over) * Smooth(2.5, 1.5, az)) + jit * .08; });
            } else if (st == "pomp") {
                // Piled up off the brow, rolled back over the crown, with the sides combed tight behind the ears.
                double top = Smooth(.025, .080, y), fr = Smooth(1.9, .5, az), pile = top * Mix(.45, 1, fr); double len = Mix(.050, .125, pile) * Mix(.85, 1.1, r0);
                p = Grow(h, q.P, q.N * .6 + new V(.55 * pile - .5 * (1 - pile), .9 * pile, 0) + jit * .10, len, nn, .002 + Mix(.007, .050, pile) * Math.Pow(r1, .6), 58, delegate (V a, double t) { double roll = Smooth(.10, .55, t); return new V(Mix(.25, -1.1, roll) * pile - (1 - pile), Mix(.9, -.30, roll) * pile - .45 * (1 - pile), sd * Mix(-.10, .10, pile)) + jit * .06; });
            } else if (st == "tousle") {
                // Unruly waves going their own way, tumbling over the brow and ears.
                double top = Smooth(.0, .085, y); double len = Mix(.034, .078, top) * Mix(.75, 1.15, r0); V go = new V(Math.Sin(q.P.z * 61 + 1.3) * .7 + .12, .1, Math.Sin(q.P.x * 53 + q.P.z * 17) * .7 + sd * .25);
                p = Grow(h, q.P, q.N * 1.1 + go * .5 + jit * .3, len, nn, .003 + Mix(.010, .034, top) * Math.Pow(r1, .6), 50, delegate (V a, double t) { return go + new V(0, .5 - 1.6 * t, 0) + h.Skin.Up(a) * (.5 * (1 - t)) + jit * .22; });
            } else {
                double top = Smooth(.02, .09, y); double len = (st == "bald" ? .013 : Mix(.019, .046, top)) * Mix(.75, 1.15, r0); V up = q.N * .75 + new V(st == "bald" ? -.5 : .35 * top - .1, .15 * top - .5 * (1 - top), 0) + jit * .16; p = Grow(h, q.P, up, len, nn, .0008 + .004 * r1 * top, 16, delegate (V a, double t) { return up + new V(.10 * top, -.4 * t, 0) + jit * (.6 * t); });
            }
            s.P = p; o[i] = s;
        });
        List<Strand> all = o.ToList(); Clump(all, Math.Max(8, per / 5), clump * .55, 0, rnd); if (st == "locs") { Rope(all, per, rnd); Collide(all, h); return all; } Clump(all, per, clump, st == "long" || st == "curtain" ? .0038 : st == "quiff" ? .0026 : st == "mullet" ? .0048 : st == "tousle" ? .0050 : st == "pony" || st == "pomp" ? .003 : 0, rnd); if (st != "coil" && st != "afro" && st != "fade") Collide(all, h); return all;
    }

    static void Clump(List<Strand> a, int per, double amount, double wave, Random rnd) {
        if (a.Count == 0) return; int m = Math.Max(1, a.Count / per); int[] lead = new int[m]; for (int i = 0; i < m; i++) lead[i] = rnd.Next(a.Count); double[] ph = new double[m], fr = new double[m]; for (int i = 0; i < m; i++) { ph[i] = rnd.NextDouble() * 6.28; fr[i] = 1.1 + rnd.NextDouble() * 1.1; }
        V[][] src = a.Select(delegate (Strand s) { return (V[])s.P.Clone(); }).ToArray(); double[] own = new double[a.Count]; for (int i = 0; i < own.Length; i++) own[i] = rnd.NextDouble();
        Parallel.For(0, a.Count, delegate (int i) { int best = 0; double bd = 1e9; for (int j = 0; j < m; j++) { double d = (src[lead[j]][0] - src[i][0]).Len(); if (d < bd) { bd = d; best = j; } } V[] l = src[lead[best]]; int n = src[i].Length; double k = own[i] < .05 ? 0 : amount * Mix(.65, 1.1, own[i]); { double ln = 0; for (int j = 1; j < n; j++) ln += (src[i][j] - src[i][j - 1]).Len(); k *= Smooth(.012, .062, ln); }
            for (int j = 1; j < n; j++) { double t = j / (n - 1.0); V p = src[i][j] + (l[j] - src[i][j]) * Math.Min(.97, k * Math.Pow(t, .8)); if (wave > 0) { V dir = Unit(l[Math.Min(n - 1, j + 1)] - l[j - 1]); V side = Unit(dir.Cross(new V(.3, .2, 1))); p = p + side * (Math.Sin(ph[best] + t * fr[best] * 6.28) * wave * Smooth(.15, .7, t) * 2); } a[i].P[j] = p; } a[i].Seed = own[i] * .5 + (best % 97) / 194.0; });
    }
    static V Mixv(V a, V b, double t) { return a + (b - a) * t; }
    // Gathers strands into locs: each keeps its own place on the surface of a rope that follows the lead hair.
    static void Rope(List<Strand> a, int per, Random rnd) {
        int m = Math.Max(1, a.Count / per); List<int> lead = new List<int>(); int[] order = Enumerable.Range(0, a.Count).OrderBy(delegate (int i) { return rnd.Next(); }).ToArray(); double gap = .0165; while (lead.Count < m && gap > .004) { foreach (int i in order) { if (lead.Count >= m) break; bool far = true; foreach (int j in lead) if ((a[j].P[0] - a[i].P[0]).Len() < gap) { far = false; break; } if (far) lead.Add(i); } gap *= .85; }
        V[][] src = lead.Select(delegate (int i) { return (V[])a[i].P.Clone(); }).ToArray(); double[] own = new double[a.Count]; for (int i = 0; i < own.Length; i++) own[i] = rnd.NextDouble();
        Parallel.For(0, a.Count, delegate (int i) { int best = 0; double bd = 1e9; for (int j = 0; j < src.Length; j++) { double d = (src[j][0] - a[i].P[0]).Len(); if (d < bd) { bd = d; best = j; } } V[] l = src[best]; int n = l.Length; double an = own[i] * 6.2832, girth = Mix(.0034, .0050, (best * 37 % 11) / 10.0) * Mix(.75, 1, own[(i * 7 + 3) % own.Length]);
            for (int j = 1; j < n; j++) { double t = j / (n - 1.0); V dir = Unit(l[Math.Min(n - 1, j + 1)] - l[j - 1]), s1 = Unit(dir.Cross(new V(.3, .2, 1))), s2 = dir.Cross(s1); double tw = an + t * 9 + best, lump = 1 + .16 * Math.Sin(t * 34 + best * 2.1); a[i].P[j] = Mixv(a[i].P[0], l[j] + (s1 * Math.Cos(tw) + s2 * Math.Sin(tw)) * (girth * lump * Mix(1, .72, t)), Smooth(0, .10, t)); } a[i].Seed = own[i] * .35 + (best % 13) / 20.0; });
    }
    static void Collide(List<Strand> a, Head h) { Parallel.For(0, a.Count, delegate (int i) { for (int j = 1; j < a[i].P.Length; j++) { double q = h.Skin.At(a[i].P[j]); if (q < .0012) a[i].P[j] = a[i].P[j] + h.Skin.Up(a[i].P[j]) * (.0012 - q); } }); }

    static double Wob(V p, double f, double s) { return (Math.Sin(p.x * f + s) + Math.Sin(p.y * f * 1.3 + s * 2.1 + p.z * f * .7) + Math.Sin(p.z * f * 1.1 + s * 3.7 - p.x * f * .5)) / 3; }

    // Finds the nearest place on a surface, given as points strewn closely over it.
    class Near {
        const double C = .004; Dictionary<long, List<int>> grid = new Dictionary<long, List<int>>(); public List<V> P = new List<V>(), N = new List<V>();
        static long Key(int x, int y, int z) { return ((x + 4096L) << 40) + ((y + 4096L) << 20) + z + 4096L; }
        public void Add(V[] t, V[] n) {
            int m = Math.Max(1, Math.Min(12, (int)Math.Ceiling(Math.Max((t[1] - t[0]).Len(), Math.Max((t[2] - t[1]).Len(), (t[0] - t[2]).Len())) / .0009)));
            for (int i = 0; i <= m; i++) for (int j = 0; i + j <= m; j++) { double a = i / (double)m, b = j / (double)m; V p = t[0] * (1 - a - b) + t[1] * a + t[2] * b; long k = Key((int)Math.Floor(p.x / C), (int)Math.Floor(p.y / C), (int)Math.Floor(p.z / C)); List<int> l; if (!grid.TryGetValue(k, out l)) grid[k] = l = new List<int>(); l.Add(P.Count); P.Add(p); N.Add(Unit(n[0] * (1 - a - b) + n[1] * a + n[2] * b)); }
        }
        // How far away it is, or `reach` if there is nothing nearer. `at` is which point.
        public double From(V p, double reach, out int at) {
            at = -1; double best = reach * reach; int r = (int)Math.Ceiling(reach / C), x0 = (int)Math.Floor(p.x / C), y0 = (int)Math.Floor(p.y / C), z0 = (int)Math.Floor(p.z / C); List<int> l;
            for (int x = x0 - r; x <= x0 + r; x++) for (int y = y0 - r; y <= y0 + r; y++) for (int z = z0 - r; z <= z0 + r; z++) if (grid.TryGetValue(Key(x, y, z), out l)) foreach (int i in l) { V e = P[i] - p; double d = e.Dot(e); if (d < best) { best = d; at = i; } }
            return Math.Sqrt(best);
        }
    }

    // The ears: what the body's own "move the ear" shape carries along whole, less the flat cheek in front of the tragus.
    static Near Lugs(V[] bp, V[] bn) {
        V[] far = new V[Body.P.Count]; foreach (string s in new string[] { "l", "r" }) AddTarget(far, "ears/" + s + "-ear-trans-up", 5); Near o = new Near();
        for (int f = 0; f < Body.F.Count; f++) { if (Body.G[f] != "body") continue; int[] v = Body.F[f]; double z = 0; bool ok = true; foreach (int q in v) { ok = ok && far[q].Len() > .995; z += Body.P[q].z / v.Length; } if (!ok || z > .645) continue; for (int q = 1; q + 1 < v.Length; q++) o.Add(new V[] { bp[v[0]], bp[v[q]], bp[v[q + 1]] }, new V[] { bn[v[0]], bn[v[q]], bn[v[q + 1]] }); }
        return o;
    }

    // A full beard seen from the side, in metres forward of the ear and above the mouth on a middling face: down in front of
    // the ear, along the cheek to the corner of the mouth, under the chin, and back up the neck to the ear lobe.
    static readonly double[] SideX = { .0190, .0188, .0196, .0230, .0310, .0440, .0590, .0750, .1400, .1400, .0460, .0260, .0060, -.0090, -.0170, -.0215, -.0200, -.0080, -.0050, -.0050 };
    static readonly double[] SideY = { .0860, .0600, .0460, .0350, .0250, .0165, .0105, .0070, .0070, -.0800, -.0610, -.0510, -.0380, -.0200, -.0030, .0120, .0300, .0380, .0480, .0860 };
    // How far inside that outline a place is. Negative outside.
    static double Inside(double x, double y) {
        double best = 1e9; bool on = false; int n = SideX.Length; for (int i = 0, j = n - 1; i < n; j = i++) { double ax = SideX[j], ay = SideY[j], bx = SideX[i] - ax, by = SideY[i] - ay, t = Cl(((x - ax) * bx + (y - ay) * by) / (bx * bx + by * by), 0, 1), dx = x - ax - bx * t, dy = y - ay - by * t; best = Math.Min(best, dx * dx + dy * dy); if ((SideY[i] > y) != (ay > y) && x < ax + (y - ay) / by * bx) on = !on; }
        return Math.Sqrt(best) * (on ? 1 : -1);
    }
    // 1 at the edge of the lips, less on them.
    static double Lips(V p, V mo) { double y = p.y - mo.y - .0005; return Math.Sqrt(p.z * p.z / (.0285 * .0285) + y * y / (.0108 * .0108)); }

    // Sets where the beard grows: never on the ears or lips, thinning out at its edges. The skin is shaded from this too.
    static void BeardLine(Person k, Head h) {
        string b = k.Beard; V mo = h.Mouth; if (b == "") { beardArea = delegate (V p, V n, double m) { return 0; }; return; }
        double front = h.Lug.P.Max(delegate (V p) { return p.x; }), sx = .097 / (mo.x - front), sy = .077 / (h.Eye.y - mo.y);
        beardArea = delegate (V p, V n, double m) {
            double az = Math.Abs(p.z), y = (p.y - mo.y) * sy, x = (p.x - front) * sx, w = .0016 * Wob(p, 170, 4) + .0009 * Wob(p, 460, 6); if (x < -.026 || y < -.09 || y > .09) return 0; double lip = Lips(p, mo); if (lip < 1) return 0;
            // Round the mouth: a moustache under the nose, down past the corners of the mouth, and a small patch under the lip.
            double top = .0215 - .30 * Math.Max(0, az - .015), tash = Smooth(top + .002, top - .0025, y + w * .6) * Smooth(-.016, -.010, y) * (n.y < -.45 && y > .010 ? 0 : 1) * (1 - .35 * Smooth(.0028, .0008, az) * Smooth(.011, .015, y)), clear = Smooth(1.0, 1.14, lip), bare = 1 - .60 * Math.Exp(-Math.Pow((az - .0160) / .0060, 2) - Math.Pow((y + .0135) / .0042, 2)); double d;
            if (b == "goatee") {
                double wide = .0375 - .16 * Math.Max(0, -.012 - y) - 7 * Math.Pow(Math.Max(0, -.026 - y), 2), under = Smooth(.050, .064, x); d = Smooth(wide + .0015, wide - .0045, az + w) * Math.Max(tash, Smooth(-.010, -.014, y)) * under;
            } else {
                double soft = b == "stubble" ? .006 : .002, full = b == "stubble" ? .0135 : Mix(.0080, .0045, Smooth(.022, .040, y)), into = Inside(x, y) + w * 1.6; d = Smooth(-soft, full, into) * Smooth(.026, .036, az); d = Math.Max(d, Smooth(.046, .036, az) * Math.Max(tash, Smooth(-.010, -.014, y) * Smooth(-soft, full, into)));
                d *= Mix(.45, 1, Smooth(.086, .066, y)); // starts thinly, under the end of the haircut
            }
            if (d <= 0) return 0; if (az > .045 && y > -.02) { int at; d *= Smooth(.0027, .0048, h.Lug.From(p, .0050, out at)); } return d * clear * bare * (b == "stubble" ? .92 : 1);
        };
    }

    // Beards lie along the skin the way they are combed: down the cheeks, forward under the jaw, out and down from the middle
    // of the lip. Short on the cheeks and sideburns, and longest at the chin.
    static List<Strand> Beard(Person k, Head h, int seed) {
        BeardLine(k, h); List<Strand> o = new List<Strand>(); if (k.Beard == "" || k.Beard == "stubble") return o; bool full = k.Beard == "full"; Random rnd = new Random(seed + 77); V mo = h.Mouth;
        Near skin = new Near(); for (int i = 0; i < h.Tri.Count; i++) if (h.Tri[i][0].y < h.Eye.y + .02 && h.Tri[i][0].y > mo.y - .13) skin.Add(h.Tri[i], h.Nor[i]);
        foreach (Root3 r in Scatter(h, full ? 8300 : 3000, rnd, delegate (V p, V n, double m) { return beardArea(p, n, m) * (n.y < -.55 ? .58 : p.y > mo.y + .004 && Math.Abs(p.z) < .034 ? 1 : .80); })) { // fewest where the jaw hides them, most on the lip, which is small
            double az = Math.Abs(r.P.z), y = r.P.y - mo.y, sd = r.P.z >= 0 ? 1 : -1, low = Smooth(-.012, -.042, y) * Smooth(.050, .018, az), burn = Smooth(.024, .052, y), below = Smooth(-.35, -.75, r.N.y) * Smooth(-.012, -.028, y); bool lip = az < .044 && y > -.004;
            double len = lip ? Mix(.0072, .0085, Smooth(.012, .034, az)) : Mix(Mix(.0122, .0062, burn), .0225, low); len = Mix(len, .0125, below * .8) * (full ? 1 : .48) * Mix(.72, 1.15, rnd.NextDouble()) * Mix(.48, 1, r.W);
            V j = new V(rnd.NextDouble() - .5, rnd.NextDouble() - .5, rnd.NextDouble() - .5), go = lip ? Mixv(new V(0, -.62, sd * Mix(.25, 1.05, Smooth(.001, .012, az))), new V(0, -1, sd * .10), Smooth(.022, .036, az)) : Mixv(new V(-.14 + .22 * low, -1, -.14 * sd * low), new V(.75, -.75, 0), below); go = go + j * .42;
            double lift = Mix(.0007, .0020 + .0030 * low, rnd.NextDouble()) * (full ? 1 : .7), loose = Mix(.0010, .0130, low); o.Add(new Strand { P = Lie(skin, r.P, r.N, go, len, 4, lift, loose), Seed = rnd.NextDouble() }); }
        return o;
    }
    // A hair laid along the skin from its root, rising to `lift` above it. It may stand `loose` further off where the skin turns away.
    static V[] Lie(Near skin, V p, V n, V go, double len, int nn, double lift, double loose) {
        V[] o = new V[nn]; o[0] = p; int sub = 3; double ds = len / ((nn - 1) * sub);
        for (int i = 1; i < nn; i++) { for (int s = 1; s <= sub; s++) { double t = ((i - 1) * sub + s) / (double)((nn - 1) * sub), low = lift * Smooth(0, .45, t) + .0002; p = p + Unit(go - n * (go.Dot(n) - .10)) * ds; int at; if (skin.From(p, .012, out at) >= .012) continue; n = skin.N[at]; double up = (p - skin.P[at]).Dot(n); p = p + n * (Cl(up, low, low + loose * t) - up); } o[i] = p; } return o;
    }
    // Cuts back any whisker that would lie over an ear or the lips, and leaves out the ones that still do.
    static List<Strand> Trim(List<Strand> a, Head h) {
        List<Strand> o = new List<Strand>(); foreach (Strand s in a) { bool ok = false; for (int cut = 0; cut < 5 && !ok; cut++) { ok = true; if (cut > 0) for (int i = 1; i < s.P.Length; i++) s.P[i] = s.P[0] + (s.P[i] - s.P[0]) * .72; for (int i = 0; i < s.P.Length && ok; i++) { int at; ok = (Math.Abs(s.P[i].z) < .045 || h.Lug.From(s.P[i], .0026, out at) >= .0026) && (s.P[i].x < h.Mouth.x - .03 || Lips(s.P[i], h.Mouth) > (i == 0 ? .99 : .94)); } } if (ok) o.Add(s); } return o;
    }

    // Eyebrows: hairs rooted where the eyebrow card is opaque, sweeping out toward the temple.
    static void Brows(List<Bit> bits, Head h, List<Strand> o, Random rnd) {
        Bit b = bits.FirstOrDefault(delegate (Bit q) { return q.Mat == BROW; }); if (b == null) return; double[] cum = new double[b.T.Count / 3]; double s = 0; for (int i = 0; i < cum.Length; i++) { V a = b.P[b.T[i * 3]]; s += (b.P[b.T[i * 3 + 1]] - a).Cross(b.P[b.T[i * 3 + 2]] - a).Len(); cum[i] = s; }
        double z0 = b.P.Min(delegate (V p) { return Math.Abs(p.z); }), z1 = b.P.Max(delegate (V p) { return Math.Abs(p.z); });
        using (Bitmap m = new Bitmap(b.Tex)) for (int got = 0, tries = 0; got < 760 && tries < 90000; tries++) {
            int i = Array.BinarySearch(cum, rnd.NextDouble() * s); if (i < 0) i = ~i; if (i >= cum.Length) continue; double u = Math.Sqrt(rnd.NextDouble()), v = rnd.NextDouble(); double[] w = { 1 - u, u * (1 - v), u * v }; V p = new V(), n = new V(); double x = 0, y = 0; for (int q = 0; q < 3; q++) { int k = b.T[i * 3 + q]; p = p + b.P[k] * w[q]; n = n + b.N[k] * w[q]; x += b.UV[k][0] * w[q]; y += b.UV[k][1] * w[q]; }
            if (m.GetPixel((int)Cl(x * m.Width, 0, m.Width - 1), (int)Cl(y * m.Height, 0, m.Height - 1)).A / 255.0 < .15 + rnd.NextDouble() * .85) continue; double sd = p.z > 0 ? 1 : -1, t = (Math.Abs(p.z) - z0) / (z1 - z0); V up = h.Skin.Up(p); double off = h.Skin.At(p); p = p - up * (off - .0002);
            V d = new V(-.35 * t, Mix(.62, -.28, Smooth(0, .45, t)), sd * Mix(.6, 1, Smooth(0, .3, t))) + up * .10 + new V(rnd.NextDouble() - .5, rnd.NextDouble() - .5, rnd.NextDouble() - .5) * .22; Strand r = new Strand(); r.Seed = rnd.NextDouble() * .6; V go = d; r.P = Grow(h, p, d, Mix(.0055, .0085, rnd.NextDouble()) * Mix(1, .75, t), 4, .0004, 40, delegate (V a, double tt) { return go + new V(-.2 * t, -.25 * tt, sd * .3); }); o.Add(r); got++; }
    }

    // How buried each point is under other hair, for soft self-shadowing.
    const int Kids = 8; // strands the game draws round each guide
    static float[] mass; static V massLo; const double MC = .005; const int MN = 96;
    static void Shade(List<Strand> a, Head h) {
        double c = MC; int n = MN; V lo = h.C - new V(n * c / 2, n * c * .62, n * c / 2); float[] g = new float[n * n * n]; Func<V, int> at = delegate (V p) { int x = (int)((p.x - lo.x) / c), y = (int)((p.y - lo.y) / c), z = (int)((p.z - lo.z) / c); return x < 0 || y < 0 || z < 0 || x >= n || y >= n || z >= n ? -1 : (z * n + y) * n + x; };
        foreach (Strand s in a) for (int i = 1; i < s.P.Length; i++) { double l = (s.P[i] - s.P[i - 1]).Len(); for (int q = 0; q < 4; q++) { int k = at(s.P[i - 1] + (s.P[i] - s.P[i - 1]) * ((q + .5) / 4)); if (k >= 0) g[k] += (float)(l / 4); } }
        mass = g; massLo = lo;
        Parallel.ForEach(a, delegate (Strand s) { s.Occ = new double[s.P.Length]; for (int i = 0; i < s.P.Length; i++) { V u = Unit(s.P[i] - h.C + new V(0, .02, 0)); double sum = 0; for (int q = 1; q < 8; q++) { int k = at(s.P[i] + u * (q * .0042)); if (k >= 0) sum += g[k]; } s.Occ[i] = Math.Exp(-sum * 1.15); } });
    }

    // The base layer: a shell of scalp raised to just under where the hair above it becomes opaque.
    static Bit Under(Person k, Bit skin) {
        Bit b = new Bit(); b.Mat = CAP; b.Paint = new List<float[]>(); Dictionary<int, int> map = new Dictionary<int, int>(); double most = k.Style == "long" || k.Style == "pony" ? .022 : k.Style == "pomp" ? .044 : k.Style == "afro" ? .062 : k.Style == "locs" ? .010 : k.Style == "curtain" ? .020 : .034;
        for (int i = 0; i < skin.T.Count; i += 3) { bool ok = true; for (int q = 0; q < 3; q++) ok = ok && skin.Paint[skin.T[i + q]][0] > .10; if (!ok) continue;
            for (int q = 0; q < 3; q++) { int v = skin.T[i + q], n; if (!map.TryGetValue(v, out n)) { map[v] = n = b.P.Count; V p = skin.P[v], u = skin.N[v]; double depth = 0, at = 0; for (double d = .060; d > 0; d -= .001) { V s = p + u * d; int x = (int)((s.x - massLo.x) / MC), y = (int)((s.y - massLo.y) / MC), z = (int)((s.z - massLo.z) / MC); if (x < 0 || y < 0 || z < 0 || x >= MN || y >= MN || z >= MN) continue; depth += mass[(z * MN + y) * MN + x] / (MC * MC * MC) * Kids * .00040 * .001; if (depth > 2.2) { at = d; break; } }
                double edge = Smooth(.08, .70, skin.Paint[v][0]); at = Math.Min(most, Math.Max(0, at - .0015)) * edge; b.P.Add(p + u * (at + .0004)); b.N.Add(u); b.R.Add(skin.R[v]); b.UV.Add(skin.UV[v]); b.W.Add((double[])skin.W[v].Clone()); b.Paint.Add(skin.Paint[v]); } b.T.Add(n); } }
        // Vertices split at texture seams move together, or the shell would tear open along them.
        Dictionary<string, int> spot = new Dictionary<string, int>(); int[] same = new int[b.P.Count]; for (int i = 0; i < same.Length; i++) { string key = b.R[i].x.ToString("0.00000") + b.R[i].y.ToString("0.00000") + b.R[i].z.ToString("0.00000"); int f; if (!spot.TryGetValue(key, out f)) spot[key] = f = i; same[i] = f; b.P[i] = b.P[f]; b.N[i] = b.N[f]; }
        for (int pass = 0; pass < 3; pass++) { V[] s = new V[b.P.Count]; int[] c = new int[b.P.Count]; for (int i = 0; i < b.T.Count; i += 3) for (int q = 0; q < 3; q++) { int v = same[b.T[i + q]]; s[v] = s[v] + b.P[b.T[i + (q + 1) % 3]] + b.P[b.T[i + (q + 2) % 3]]; c[v] += 2; } for (int i = 0; i < c.Length; i++) if (c[i] > 0 && b.Paint[i][0] > .5) b.P[i] = b.P[i] * .6 + s[i] * (.4 / c[i]); for (int i = 0; i < c.Length; i++) b.P[i] = b.P[same[i]]; }
        return b;
    }

    static void Groom(Person k, Rest r, V[] m, V[] bp, V[] bn, double[][] bw, List<Bit> bits, string dir) {
        Head h = Study(r, m, bp, bn, bw, bits); int seed = 0; foreach (char ch in k.Name) seed = seed * 31 + ch; seed &= 0xffff; int nodes = 0; if (k.Styles != null) k.Style = k.Styles[0]; List<Strand> hair = k.Style == "" ? new List<Strand>() : Hair(k, h, seed, out nodes); List<Strand> beard = Trim(Beard(k, h, seed), h); Brows(bits, h, beard, new Random(seed + 5));
        foreach (Bit b in bits) if (b.Mat == SKIN) { b.Paint = new List<float[]>(); for (int i = 0; i < b.P.Count; i++) { bool head = b.W[i][4] > .5; b.Paint.Add(new float[] { head && k.Style != "" ? (float)scalpArea(b.P[i] - new V(0, .007, 0), b.N[i], 1) : 0, head && k.Beard != "" ? (float)beardArea(b.P[i], b.N[i], 1) : 0 }); } }
        if (beard.Count > 0) Shade(beard, h); Bit skin = bits.First(delegate (Bit b) { return b.Mat == SKIN; });
        if (k.Styles == null) { if (hair.Count > 0) { Shade(hair, h); Bit cap = Under(k, skin); if (cap.T.Count > 0) bits.Add(cap); } Pack(Path.Combine(dir, k.Name + ".hair"), h, hair, nodes, beard, seed); }
        else {
            Pack(Path.Combine(dir, k.Name + ".hair"), h, new List<Strand>(), 0, beard, seed);
            foreach (string st in k.Styles) { k.Style = st; hair = Hair(k, h, seed, out nodes); Shade(hair, h); Bit cap = Under(k, skin); string file = Path.Combine(dir, k.Name + "@" + st); Save(file + ".bin", new List<Bit> { cap }, r, k); Pack(file + ".hair", h, hair, nodes, new List<Strand>(), seed); }
        }
    }
    static void Pack(string path, Head h, List<Strand> hair, int nodes, List<Strand> beard, int seed) {
        Random mix = new Random(seed); hair = hair.OrderBy(delegate (Strand s) { return mix.Next(); }).ToList(); beard = beard.OrderBy(delegate (Strand s) { return mix.Next(); }).ToList();
        using (BinaryWriter w = new BinaryWriter(File.Create(path))) {
            foreach (V v in new V[] { h.C - h.Joint, h.Rad, h.Mouth, h.Eye }) { w.Write((float)v.x); w.Write((float)v.y); w.Write((float)v.z); }
            Pack(w, hair, nodes, h.Joint); Pack(w, beard, 4, h.Joint);
        }
        Console.WriteLine("  " + Path.GetFileName(path) + ": " + hair.Count + " hairs, " + beard.Count + " beard hairs");
    }
    static void Pack(BinaryWriter w, List<Strand> a, int nodes, V o) { w.Write(a.Count); w.Write(nodes); foreach (Strand s in a) for (int i = 0; i < s.P.Length; i++) { V p = s.P[i]; w.Write((float)(p.x - o.x)); w.Write((float)(p.y - o.y)); w.Write((float)(p.z - o.z)); w.Write((float)(i == 0 ? s.Seed : s.Occ[i])); } }
}
