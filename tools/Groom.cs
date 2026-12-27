// Grows beards and eyebrows hair by hair, shades the skin under a beard, and holds what Strips.cs uses to grow haircuts:
// where the head's skin is, how a hair is steered over it, how hair shades itself, and the tinted scalp underneath.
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

    static Func<V, V, double, double> beardArea;
    static V Mixv(V a, V b, double t) { return a + (b - a) * t; }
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
    const int Kids = 8; // how many hairs one of these stands for
    static float[] mass; static V massLo; const double MC = .005; const int MN = 96;
    static void Shade(List<Strand> a, Head h) {
        double c = MC; int n = MN; V lo = h.C - new V(n * c / 2, n * c * .62, n * c / 2); float[] g = new float[n * n * n]; Func<V, int> at = delegate (V p) { int x = (int)((p.x - lo.x) / c), y = (int)((p.y - lo.y) / c), z = (int)((p.z - lo.z) / c); return x < 0 || y < 0 || z < 0 || x >= n || y >= n || z >= n ? -1 : (z * n + y) * n + x; };
        foreach (Strand s in a) for (int i = 1; i < s.P.Length; i++) { double l = (s.P[i] - s.P[i - 1]).Len(); for (int q = 0; q < 4; q++) { int k = at(s.P[i - 1] + (s.P[i] - s.P[i - 1]) * ((q + .5) / 4)); if (k >= 0) g[k] += (float)(l / 4); } }
        mass = g; massLo = lo;
        Parallel.ForEach(a, delegate (Strand s) { s.Occ = new double[s.P.Length]; for (int i = 0; i < s.P.Length; i++) { V u = Unit(s.P[i] - h.C + new V(0, .02, 0)); double sum = 0; for (int q = 1; q < 8; q++) { int k = at(s.P[i] + u * (q * .0042)); if (k >= 0) sum += g[k]; } s.Occ[i] = Math.Exp(-sum * 1.15); } });
    }

    // The tinted scalp: a shell raised to just under where the hair above it becomes opaque, and never by more than `most`.
    static Bit Under(Bit skin, double most) {
        Bit b = new Bit(); b.Mat = CAP; b.Paint = new List<float[]>(); Dictionary<int, int> map = new Dictionary<int, int>();
        for (int i = 0; i < skin.T.Count; i += 3) { bool ok = true; for (int q = 0; q < 3; q++) ok = ok && skin.Paint[skin.T[i + q]][0] > .10; if (!ok) continue;
            for (int q = 0; q < 3; q++) { int v = skin.T[i + q], n; if (!map.TryGetValue(v, out n)) { map[v] = n = b.P.Count; V p = skin.P[v], u = skin.N[v]; double depth = 0, at = 0; for (double d = .060; d > 0; d -= .001) { V s = p + u * d; int x = (int)((s.x - massLo.x) / MC), y = (int)((s.y - massLo.y) / MC), z = (int)((s.z - massLo.z) / MC); if (x < 0 || y < 0 || z < 0 || x >= MN || y >= MN || z >= MN) continue; depth += mass[(z * MN + y) * MN + x] / (MC * MC * MC) * Kids * .00040 * .001; if (depth > 2.2) { at = d; break; } }
                double edge = Smooth(.08, .70, skin.Paint[v][0]); at = Math.Min(most, Math.Max(0, at - .0015)) * edge; b.P.Add(p + u * (at + .0004)); b.N.Add(u); b.R.Add(skin.R[v]); b.UV.Add(skin.UV[v]); b.W.Add((double[])skin.W[v].Clone()); b.Paint.Add(skin.Paint[v]); } b.T.Add(n); } }
        // Vertices split at texture seams move together, or the shell would tear open along them.
        Dictionary<string, int> spot = new Dictionary<string, int>(); int[] same = new int[b.P.Count]; for (int i = 0; i < same.Length; i++) { string key = b.R[i].x.ToString("0.00000") + b.R[i].y.ToString("0.00000") + b.R[i].z.ToString("0.00000"); int f; if (!spot.TryGetValue(key, out f)) spot[key] = f = i; same[i] = f; b.P[i] = b.P[f]; b.N[i] = b.N[f]; }
        for (int pass = 0; pass < 3; pass++) { V[] s = new V[b.P.Count]; int[] c = new int[b.P.Count]; for (int i = 0; i < b.T.Count; i += 3) for (int q = 0; q < 3; q++) { int v = same[b.T[i + q]]; s[v] = s[v] + b.P[b.T[i + (q + 1) % 3]] + b.P[b.T[i + (q + 2) % 3]]; c[v] += 2; } for (int i = 0; i < c.Length; i++) if (c[i] > 0 && b.Paint[i][0] > .5) b.P[i] = b.P[i] * .6 + s[i] * (.4 / c[i]); for (int i = 0; i < c.Length; i++) b.P[i] = b.P[same[i]]; }
        return b;
    }

    // Paints on the skin where the beard grows, for its shader. The whiskers themselves are written by Strips.cs.
    static void Groom(Person k, Rest r, V[] m, V[] bp, V[] bn, double[][] bw, List<Bit> bits) {
        Head h = Study(r, m, bp, bn, bw, bits); BeardLine(k, h); Bit skin = bits.First(delegate (Bit b) { return b.Mat == SKIN; });
        skin.Paint = new List<float[]>(); for (int i = 0; i < skin.P.Count; i++) skin.Paint.Add(new float[] { 0, skin.W[i][4] > .5 ? (float)beardArea(skin.P[i], skin.N[i], 1) : 0 });
    }
}
