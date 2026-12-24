// Grows hair and beards strand by strand. Roots are scattered where the skin texture shows a scalp,
// each strand follows its style's flow, slides over the skull, ears, neck and collar, then clumps with its
// neighbours. Written as models/<name>.hair, in metres relative to the head joint.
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
    class Head { public V C, Eye, Mouth, Joint, Rad; public double Top, Ear; public Field Skin; public List<V[]> Tri = new List<V[]>(), Nor = new List<V[]>(); public List<double[]> UV = new List<double[]>(); }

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
        h.Rad = new V((x1 - x0) * .5, 0, z1); h.C = new V((x0 + x1) * .5, h.Top - (x1 - x0) * .52, 0); h.Rad.y = h.Top - h.C.y; h.Ear = h.Eye.y - .012;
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
            if (st == "bald") d *= Math.Max(Smooth(.062, .040, y) * Smooth(.95, 1.25, az), .02); return d;
        }; scalpArea = area;
        // Counts are guide hairs. The game draws several strands round each one (see Kids).
        int count; double clump; int per;
        switch (st) { case "long": count = 8600; nodes = 14; clump = .50; per = 60; break; case "spiky": count = 7600; nodes = 7; clump = .62; per = 46; break; case "coil": count = 7600; nodes = 13; clump = .10; per = 16; break; case "slick": count = 7000; nodes = 10; clump = .35; per = 60; break;
            case "pony": count = 7600; nodes = 14; clump = .25; per = 60; break; case "side": count = 7600; nodes = 8; clump = .42; per = 60; break; case "pomp": count = 8600; nodes = 12; clump = .42; per = 60; break; case "tousle": count = 8600; nodes = 10; clump = .55; per = 48; break; case "bald": count = 3000; nodes = 4; clump = .2; per = 14; break; default: count = 8000; nodes = 5; clump = .38; per = 24; break; }
        List<Root3> roots = Scatter(h, count, rnd, area); int nn = nodes; V tie = new V(h.C.x - h.Rad.x - .012, h.Eye.y + .055, 0); Strand[] o = new Strand[roots.Count];
        double[] rs = new double[roots.Count * 6]; for (int i = 0; i < rs.Length; i++) rs[i] = rnd.NextDouble();
        Parallel.For(0, roots.Count, delegate (int i) {
            Root3 q = roots[i]; double r0 = rs[i * 6], r1 = rs[i * 6 + 1], r2 = rs[i * 6 + 2] * 2 - 1, r3 = rs[i * 6 + 3] * 2 - 1, r4 = rs[i * 6 + 4] * 2 - 1, r5 = rs[i * 6 + 5]; double sd = q.P.z >= 0 ? 1 : -1, az = Math.Atan2(Math.Abs(q.P.z), q.P.x - h.C.x), y = q.P.y - h.Eye.y; V jit = new V(r2, r3, r4); Strand s = new Strand(); s.Seed = r5; V[] p;
            if (st == "long") {
                // Swept back off the forehead from a loose parting, tucked behind the ears, falling to the collar.
                double part = q.P.z - .018, front = Smooth(2.1, .9, az), ps = (part >= 0 ? 1 : -1) * front; double len = Mix(.205, .285, r0) * Mix(1, .68, Smooth(1.5, 3.0, az)); bool lock_ = az > .55 && az < 1.15 && r1 < .22;
                p = Grow(h, q.P, q.N * Mix(.7, 1.25, front) + new V(-.6, .35, ps * .30) + jit * .16, len, nn, .002 + Mix(.010, .034, Smooth(.030, .090, y)) * Math.Pow(r1, .6), 44, delegate (V a, double t) { double fall = Smooth(.05, .50, t * .55 + (h.Top - a.y) * 2.6 - .12); V back = new V(-1, -.12, ps * .40 * Smooth(.09, 0, Math.Abs(part))); if (lock_) back = new V(-.35, -.6, sd * .35); V down = new V(lock_ ? .06 : Mix(.42, -.10, Smooth(h.Eye.y - .06, h.Eye.y + .05, a.y)) * (az > 1.3 ? 1 : .3), -1, sd * (a.y < h.Eye.y ? -.55 * Smooth(.050, .085, Math.Abs(a.z)) : Mix(.06, -.10, front))); V tuck = new V(0, 0, -sd * 1.3 * Smooth(h.Rad.z + .010, h.Rad.z + .034, Math.Abs(a.z))); return back * (1 - fall) + down * fall + tuck + jit * .10; });
            } else if (st == "spiky") {
                double top = Smooth(.045, .100, y); double len = Mix(.024, .066, Math.Pow(top, .8)) * Mix(.68, 1.15, r0); V up = q.N * Mix(.80, 1.0, top) + new V(.35 * top * Smooth(1.6, .4, az) - .35 * (1 - top), .55 * top - .75 * (1 - top), 0) + jit * .30; p = Grow(h, q.P, up, len, nn, .001 + .006 * r1, 22, delegate (V a, double t) { return up + new V(.22, .10 * top - .45 * t, 0) + jit * (.5 * t); });
            } else if (st == "coil") {
                double len = Mix(.018, .043, Smooth(-.02, .09, y)) * Mix(.70, 1.12, r0); V a1 = Unit(q.N.Cross(new V(.3, .2, .9))), a2 = q.N.Cross(a1); double turns = Mix(2.0, 4.0, r1), rad = Mix(.0020, .0040, r5), ph = r0 * 20; p = new V[nn]; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), an = ph + t * turns * 6.2832; p[j] = q.P + (q.N + jit * .22) * (len * t) + (a1 * Math.Cos(an) + a2 * Math.Sin(an)) * (rad * Smooth(0, .15, t)); }
            } else if (st == "slick") {
                p = Grow(h, q.P, q.N * .35 + new V(-1, .1, 0), Mix(.085, .130, r0) * Mix(1, .60, Smooth(1.6, 2.8, az)), nn, .002 + Mix(.009, .027, Smooth(.02, .09, y)) * Math.Pow(r1, .6), 55, delegate (V a, double t) { return new V(-1, -.25 - .9 * Smooth(1.3, 2.6, Math.Atan2(Math.Abs(a.z), a.x - h.C.x)), sd * -.12) + jit * .04; });
            } else if (st == "pony") {
                double tail = Mix(.20, .29, r0); V goal = tie + jit * .008; double way = (goal - q.P).Len() * 1.18; int bend = Math.Max(3, (int)Math.Round(nn * .42)); V[] a = Grow(h, q.P, q.N * .3 + Unit(goal - q.P), way, bend, .002 + .020 * Math.Pow(r1, .6), 60, delegate (V b, double t) { return Unit(goal - b) + h.Skin.Up(b) * .25 * (1 - t); }); p = new V[nn]; for (int j = 0; j < bend; j++) { double t = j / (bend - 1.0); p[j] = a[j] + (goal - a[bend - 1]) * (t * t); } V dir = new V(-1, .25, 0); V pos = goal; double ds = tail / (nn - bend); for (int j = bend; j < nn; j++) { double t = (j - bend + 1.0) / (nn - bend); dir = Unit(dir * .55 + new V(-.12, -1, 0) + jit * .10); pos = pos + dir * ds; p[j] = pos + new V(jit.x, 0, jit.z) * (.016 * Math.Sin(Math.PI * Math.Min(1, t * .9 + .05))); }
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
        List<Strand> all = o.ToList(); Clump(all, Math.Max(8, per / 5), clump * .55, 0, rnd); Clump(all, per, clump, st == "long" ? .0042 : st == "tousle" ? .0050 : st == "pony" || st == "pomp" ? .003 : 0, rnd); if (st != "coil") Collide(all, h); return all;
    }

    static void Clump(List<Strand> a, int per, double amount, double wave, Random rnd) {
        if (a.Count == 0) return; int m = Math.Max(1, a.Count / per); int[] lead = new int[m]; for (int i = 0; i < m; i++) lead[i] = rnd.Next(a.Count); double[] ph = new double[m], fr = new double[m]; for (int i = 0; i < m; i++) { ph[i] = rnd.NextDouble() * 6.28; fr[i] = 1.1 + rnd.NextDouble() * 1.1; }
        V[][] src = a.Select(delegate (Strand s) { return (V[])s.P.Clone(); }).ToArray(); double[] own = new double[a.Count]; for (int i = 0; i < own.Length; i++) own[i] = rnd.NextDouble();
        Parallel.For(0, a.Count, delegate (int i) { int best = 0; double bd = 1e9; for (int j = 0; j < m; j++) { double d = (src[lead[j]][0] - src[i][0]).Len(); if (d < bd) { bd = d; best = j; } } V[] l = src[lead[best]]; int n = src[i].Length; double k = own[i] < .05 ? 0 : amount * Mix(.65, 1.1, own[i]); { double ln = 0; for (int j = 1; j < n; j++) ln += (src[i][j] - src[i][j - 1]).Len(); k *= Smooth(.012, .062, ln); }
            for (int j = 1; j < n; j++) { double t = j / (n - 1.0); V p = src[i][j] + (l[j] - src[i][j]) * Math.Min(.97, k * Math.Pow(t, .8)); if (wave > 0) { V dir = Unit(l[Math.Min(n - 1, j + 1)] - l[j - 1]); V side = Unit(dir.Cross(new V(.3, .2, 1))); p = p + side * (Math.Sin(ph[best] + t * fr[best] * 6.28) * wave * Smooth(.15, .7, t) * 2); } a[i].P[j] = p; } a[i].Seed = own[i] * .5 + (best % 97) / 194.0; });
    }
    static void Collide(List<Strand> a, Head h) { Parallel.For(0, a.Count, delegate (int i) { for (int j = 1; j < a[i].P.Length; j++) { double q = h.Skin.At(a[i].P[j]); if (q < .0012) a[i].P[j] = a[i].P[j] + h.Skin.Up(a[i].P[j]) * (.0012 - q); } }); }

    static List<Strand> Beard(Person k, Head h, int seed) {
        Random rnd = new Random(seed + 77); string b = k.Beard; V mo = h.Mouth; List<Strand> o = new List<Strand>(); if (b == "") return o;
        Func<V, V, double, double> area = delegate (V p, V n, double m) {
            double az = Math.Abs(p.z), y = p.y - mo.y, fx = p.x - (mo.x - .055); if (p.x < h.C.x - .012 || y < -.082 || Math.Abs(p.z) > h.Rad.z + .003) return 0; if (Math.Pow(az / .027, 2) + Math.Pow((y - .001) / .0095, 2) < 1) return 0; // lips
            double chin = Smooth(.034, .024, az) * Smooth(-.006, -.014, y), lip = Smooth(.036, .026, az) * Smooth(.007, .011, y) * Smooth(.026, .018, y), patch = Smooth(.010, .005, az) * Smooth(-.006, -.010, y);
            double line = .006 + 1.05 * Math.Max(0, az - .034) + .55 * Math.Max(0, .045 - fx); double jaw = Smooth(line, line - .013, y) * Smooth(.024, .034, az), side = p.x < mo.x - .055 && y < .055 + (h.Eye.y - mo.y) * .35 ? 1 : 0; double full = Math.Max(Math.Max(chin, lip), Math.Max(jaw, side * jaw)) * Smooth(-.078, -.05, y);
            if (b == "goatee") return Math.Max(chin * .9, Math.Max(lip * .55, Math.Max(patch, full * .10))); if (b == "stubble") return full * .8; return full * (chin + lip > .5 ? 1 : .85);
        };
        beardArea = area; int want = b == "stubble" ? 5200 : b == "goatee" ? 4200 : 10500; List<Root3> roots = Scatter(h, want, rnd, area);
        foreach (Root3 r in roots) { double az = Math.Abs(r.P.z), y = r.P.y - mo.y, sd = r.P.z >= 0 ? 1 : -1; double low = Smooth(-.012, -.045, y) * Smooth(.05, .02, az); double len = b == "stubble" ? .0022 : b == "goatee" ? Mix(.0035, .0075, low) : Mix(.0075, .0200, low); len *= Mix(.6, 1.15, rnd.NextDouble()); V j = new V(rnd.NextDouble() - .5, rnd.NextDouble() - .5, rnd.NextDouble() - .5);
            V d = y > .006 && az < .036 ? r.N * .40 + new V(0, -.75, sd * .75 * Smooth(0, .01, az)) : r.N * .42 + new V(-.05, -1, 0); d = d + j * .55; Strand s = new Strand(); s.Seed = rnd.NextDouble(); V bend = d; s.P = Grow(h, r.P, d, len, 4, .0004, 40, delegate (V a, double t) { return bend + new V(0, -.2, 0) + j * t * .9; }); o.Add(s); }
        return o;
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
        Bit b = new Bit(); b.Mat = CAP; b.Paint = new List<float[]>(); Dictionary<int, int> map = new Dictionary<int, int>(); double most = k.Style == "long" || k.Style == "pony" ? .022 : k.Style == "pomp" ? .044 : .034;
        for (int i = 0; i < skin.T.Count; i += 3) { bool ok = true; for (int q = 0; q < 3; q++) ok = ok && skin.Paint[skin.T[i + q]][0] > .10; if (!ok) continue;
            for (int q = 0; q < 3; q++) { int v = skin.T[i + q], n; if (!map.TryGetValue(v, out n)) { map[v] = n = b.P.Count; V p = skin.P[v], u = skin.N[v]; double depth = 0, at = 0; for (double d = .060; d > 0; d -= .001) { V s = p + u * d; int x = (int)((s.x - massLo.x) / MC), y = (int)((s.y - massLo.y) / MC), z = (int)((s.z - massLo.z) / MC); if (x < 0 || y < 0 || z < 0 || x >= MN || y >= MN || z >= MN) continue; depth += mass[(z * MN + y) * MN + x] / (MC * MC * MC) * Kids * .00040 * .001; if (depth > 2.2) { at = d; break; } }
                double edge = Smooth(.08, .70, skin.Paint[v][0]); at = Math.Min(most, Math.Max(0, at - .0015)) * edge; b.P.Add(p + u * (at + .0004)); b.N.Add(u); b.R.Add(skin.R[v]); b.UV.Add(skin.UV[v]); b.W.Add((double[])skin.W[v].Clone()); b.Paint.Add(skin.Paint[v]); } b.T.Add(n); } }
        // Vertices split at texture seams move together, or the shell would tear open along them.
        Dictionary<string, int> spot = new Dictionary<string, int>(); int[] same = new int[b.P.Count]; for (int i = 0; i < same.Length; i++) { string key = b.R[i].x.ToString("0.00000") + b.R[i].y.ToString("0.00000") + b.R[i].z.ToString("0.00000"); int f; if (!spot.TryGetValue(key, out f)) spot[key] = f = i; same[i] = f; b.P[i] = b.P[f]; b.N[i] = b.N[f]; }
        for (int pass = 0; pass < 3; pass++) { V[] s = new V[b.P.Count]; int[] c = new int[b.P.Count]; for (int i = 0; i < b.T.Count; i += 3) for (int q = 0; q < 3; q++) { int v = same[b.T[i + q]]; s[v] = s[v] + b.P[b.T[i + (q + 1) % 3]] + b.P[b.T[i + (q + 2) % 3]]; c[v] += 2; } for (int i = 0; i < c.Length; i++) if (c[i] > 0 && b.Paint[i][0] > .5) b.P[i] = b.P[i] * .6 + s[i] * (.4 / c[i]); for (int i = 0; i < c.Length; i++) b.P[i] = b.P[same[i]]; }
        return b;
    }

    static void Groom(Person k, Rest r, V[] m, V[] bp, V[] bn, double[][] bw, List<Bit> bits, string dir) {
        Head h = Study(r, m, bp, bn, bw, bits); int seed = 0; foreach (char ch in k.Name) seed = seed * 31 + ch; seed &= 0xffff; int nodes = 0; List<Strand> hair = k.Style == "" ? new List<Strand>() : Hair(k, h, seed, out nodes); List<Strand> beard = Beard(k, h, seed); Brows(bits, h, beard, new Random(seed + 5)); Random mix = new Random(seed); hair = hair.OrderBy(delegate (Strand s) { return mix.Next(); }).ToList(); beard = beard.OrderBy(delegate (Strand s) { return mix.Next(); }).ToList();
        foreach (Bit b in bits) if (b.Mat == SKIN) { b.Paint = new List<float[]>(); for (int i = 0; i < b.P.Count; i++) { bool head = b.W[i][4] > .5; b.Paint.Add(new float[] { head && k.Style != "" ? (float)scalpArea(b.P[i] - new V(0, .007, 0), b.N[i], 1) : 0, head && k.Beard != "" ? (float)beardArea(b.P[i], b.N[i], 1) : 0 }); } }
        if (hair.Count > 0) { Shade(hair, h); Bit cap = Under(k, bits.First(delegate (Bit b) { return b.Mat == SKIN; })); if (cap.T.Count > 0) bits.Add(cap); } if (beard.Count > 0) Shade(beard, h);
        using (BinaryWriter w = new BinaryWriter(File.Create(Path.Combine(dir, k.Name + ".hair")))) {
            foreach (V v in new V[] { h.C - h.Joint, h.Rad, h.Mouth - new V(0, 0, 0), h.Eye }) { w.Write((float)v.x); w.Write((float)v.y); w.Write((float)v.z); }
            Pack(w, hair, nodes, h.Joint); Pack(w, beard, 4, h.Joint);
        }
        Console.WriteLine("  " + hair.Count + " hairs, " + beard.Count + " beard hairs");
    }
    static void Pack(BinaryWriter w, List<Strand> a, int nodes, V o) { w.Write(a.Count); w.Write(nodes); foreach (Strand s in a) for (int i = 0; i < s.P.Length; i++) { V p = s.P[i]; w.Write((float)(p.x - o.x)); w.Write((float)(p.y - o.y)); w.Write((float)(p.z - o.z)); w.Write((float)(i == 0 ? s.Seed : s.Occ[i])); } }
}
