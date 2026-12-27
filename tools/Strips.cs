// Grows every haircut as strips: ribbons painted with a lock of hair each (see strips.py) give it its body, fine hairs
// lie over them, and a few lead hairs carry the movement. Written as models/hair/<name>@<cut>.strips with the tinted
// scalp beside it, and models/hair/<name>.beard for beard and brows. The older haircuts, hair by hair, are in Groom.cs.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

public static partial class Human {
    // take: fine hairs written. Tall: hair longer than this gets strips. Reach and Gap: how many hairs a strip stands for, and how far apart strips are.
    // Cap: how far the tinted scalp may rise to fill the hair from inside.
    class Cut2 { public int Nodes = 12, Roots = 12000, Take = 4000, Strips = 1500; public double Tall = .020, Reach = .0075, Gap = .0036, Cap = .010; public bool Live, Curly, Tied; }
    static Cut2 Kind(string cut, bool coily) {
        Cut2 c = new Cut2();
        switch (cut) {
            case "long": c.Nodes = 18; c.Take = 3000; c.Live = true; break;
            case "slick": c.Nodes = 12; c.Cap = .0005; break;
            case "curtain": c.Nodes = 16; c.Live = true; break;
            case "knot": c.Nodes = 14; c.Tied = true; c.Cap = .0005; break;
            case "pony": c.Nodes = 16; c.Live = true; c.Tied = true; c.Cap = .0005; break;
            case "side": c.Nodes = 12; c.Cap = .006; break;
            case "quiff": c.Take = 6000; break;
            case "tousle": c.Nodes = 12; break;
            case "mohawk": c.Take = coily ? 6000 : 7000; c.Curly = coily; if (coily) { c.Nodes = 14; c.Tall = .012; } break;
            case "mullet": c.Nodes = 14; c.Live = true; break;
            case "buzz": c.Nodes = 4; c.Roots = 15000; c.Take = 9000; break;
            case "coil": c.Nodes = 14; c.Roots = 10000; c.Take = 6000; c.Curly = true; c.Tall = .012; c.Gap = .0042; break;
            case "afro": c.Nodes = 14; c.Roots = 10000; c.Take = 5000; c.Curly = true; c.Tall = .012; c.Cap = .050; c.Gap = .0046; break;
            case "fade": c.Nodes = 12; c.Take = 7000; c.Curly = true; c.Tall = .010; c.Gap = .0040; break;
            case "locs": c.Nodes = 16; c.Live = true; break;
            case "pomp": c.Nodes = 14; c.Cap = .026; break;
            default: c.Nodes = 8; c.Take = 6000; c.Gap = .0034; break; // crop
        }
        return c;
    }

    static double Wob(V p, double f, double s) { return (Math.Sin(p.x * f + s) + Math.Sin(p.y * f * 1.3 + s * 2.1 + p.z * f * .7) + Math.Sin(p.z * f * 1.1 + s * 3.7 - p.x * f * .5)) / 3; }
    static double Long(Strand s) { double l = 0; for (int i = 1; i < s.P.Length; i++) l += (s.P[i] - s.P[i - 1]).Len(); return l; }

    public static void Strips(string src, string dir, string who, string only) {
        Src = src; Person k = Cast().First(delegate (Person q) { return q.Name == who; }); Rest r; V[] m, bp, bn; double[][] bw; List<Bit> bits = Make(k, out r, out m, out bp, out bn, out bw);
        Head h = Study(r, m, bp, bn, bw, bits); int seed = 0; foreach (char ch in k.Name) seed = seed * 31 + ch; seed &= 0xffff; Hairline(h); Bit skin = bits[0]; if (!k.Fine) { Round(skin); for (int i = 0; i < skin.P.Count; i++) skin.P[i] = skin.R[i]; } // finer, but no rounder than the skin it lies on
        skin.Paint = new List<float[]>(); for (int i = 0; i < skin.P.Count; i++) skin.Paint.Add(new float[] { skin.W[i][4] > .5 ? (float)scalpArea(skin.P[i], skin.N[i], 1) : 0, 0 });
        string[] cuts = k.Styles ?? new string[] { k.Style };
        foreach (string cut in cuts) {
            if (cut == "" || only != "" && !only.Split(',').Contains(cut)) continue; Random rnd = new Random(seed + 11); bool coily = who == "player_coat"; Cut2 c = Kind(cut, coily); List<Strand> tail = new List<Strand>(), ropes = null; double[] knot = { 0, 0, 0, 0 };
            List<Strand> hair = cut == "locs" ? Locs(h, c, rnd, out ropes) : Grown(cut, k, h, c, rnd, tail, knot); List<Strand> all = hair.Concat(tail).Concat(ropes ?? tail).ToList(); Shade(all, h);
            string file = Path.Combine(dir, who + "@" + cut); k.Style = c.Cap > .04 ? "afro" : c.Cap > .02 ? "pomp" : "locs"; Bit cap = Under(k, skin); for (int i = 0; i < cap.P.Count; i++) { double up = (cap.P[i] - cap.R[i]).Dot(cap.N[i]); cap.P[i] = cap.P[i] + cap.N[i] * (Math.Max(0, Math.Min(up, c.Cap)) - up + .0015); } // never under the skin, nor above hair that lies flat
            Save(file + ".bin", new List<Bit> { cap }, r, k);
            Spread(ref hair, rnd); Spread(ref tail, rnd); List<Strand> tall = hair.Where(delegate (Strand s) { return Long(s) > c.Tall; }).ToList(), strips, lead = new List<Strand>();
            if (ropes != null) strips = lead = ropes;
            else { strips = Leads(tall, c.Reach, c.Gap, c.Strips); if (c.Tied) { List<Strand> hang = Some(tail, cut == "knot" ? 150 : 110, rnd); int both = strips.Count + hang.Count; strips = Mingle(strips, hang, both, hang.Count / (double)both); } if (c.Live) lead = c.Tied ? Some(tail, 30, rnd) : Leads(tall, .022, .0165, 150); }
            List<Strand> fine = Mingle(hair, tail, c.Take, c.Tied ? .22 : 0);
            using (BinaryWriter w = new BinaryWriter(File.Create(file + ".strips"))) { Front(w, h, knot); w.Write(c.Nodes); foreach (List<Strand> a in new List<Strand>[] { fine, strips, lead }) Lay(w, a, h.Joint); if (lead.Count > 0) { Follow(w, fine, lead); Follow(w, strips, lead); } }
            Console.WriteLine("  " + who + "@" + cut + ": " + fine.Count + " hairs, " + strips.Count + " strips, " + lead.Count + " leads");
        }
        if (only != "" && !only.Split(',').Contains("beard")) return; List<Strand> brows = new List<Strand>(), beard = Whiskers(k, h, seed); Brows(bits, h, brows, new Random(seed + 5)); Random mix = new Random(3);
        // Eyebrows come first, so they are drawn in full however many hairs are left out.
        beard = brows.Concat(beard.OrderBy(delegate (Strand s) { return mix.Next(); }).Take(k.Beard == "full" ? 8300 : 3000)).ToList(); if (beard.Count > 0) Shade(beard, h);
        using (BinaryWriter w = new BinaryWriter(File.Create(Path.Combine(dir, who + ".beard")))) { Front(w, h, new double[4]); w.Write(4); Lay(w, beard, h.Joint); w.Write(0); w.Write(0); } Console.WriteLine("  " + who + " beard and brows: " + beard.Count);
    }
    static void Front(BinaryWriter w, Head h, double[] knot) { foreach (V v in new V[] { h.C - h.Joint, h.Rad, h.Mouth, h.Eye }) { w.Write((float)v.x); w.Write((float)v.y); w.Write((float)v.z); } foreach (double d in knot) w.Write((float)d); }
    static void Lay(BinaryWriter w, List<Strand> a, V o) { w.Write(a.Count); foreach (Strand s in a) for (int i = 0; i < s.P.Length; i++) { V p = s.P[i] - o; w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); w.Write((float)(i == 0 ? s.Seed : s.Occ[i])); } }
    // Hair from the head and from a ponytail or bun, `share` of it the latter, mixed so that any number from the start is a fair sample.
    static List<Strand> Mingle(List<Strand> a, List<Strand> b, int take, double share) {
        List<Strand> o = new List<Strand>(); int i = 0, j = 0; while (o.Count < take && (i < a.Count || j < b.Count && share > 0)) { if (j < b.Count && j < share * (o.Count + 1)) o.Add(b[j++]); else if (i < a.Count) o.Add(a[i++]); else break; } return o; }
    static List<Strand> Some(List<Strand> a, int n, Random rnd) { return a.OrderBy(delegate (Strand s) { return rnd.Next(); }).Take(n).Select(delegate (Strand s) { return new Strand { P = s.P, Occ = s.Occ, Seed = s.Seed, Wide = s.Wide }; }).ToList(); }

    // Which three lead hairs each hair follows, and how closely. Hair drawn tight to a ponytail or bun stays put: only what hangs from it moves.
    static void Follow(BinaryWriter o, List<Strand> a, List<Strand> lead) {
        bool tied = lead[0].Wide > 1; float[] f = new float[a.Count * 8]; Parallel.For(0, a.Count, delegate (int i) { if (tied && a[i].Wide <= 1) return; int n = a[i].P.Length; int[] id = { 0, 0, 0 }; double[] d = { 1e9, 1e9, 1e9 };
            for (int j = 0; j < lead.Count; j++) { double q = (a[i].P[0] - lead[j].P[0]).Len() + (a[i].P[n / 2] - lead[j].P[n / 2]).Len() * .7 + (a[i].P[n - 1] - lead[j].P[n - 1]).Len() * .25; for (int k = 0; k < 3; k++) if (q < d[k]) { for (int m = 2; m > k; m--) { d[m] = d[m - 1]; id[m] = id[m - 1]; } d[k] = q; id[k] = j; break; } }
            double sum = 0; double[] w = new double[3]; for (int k = 0; k < 3; k++) { w[k] = 1 / (d[k] * d[k] + 2e-6); sum += w[k]; } for (int k = 0; k < 3; k++) { f[i * 8 + k] = id[k]; f[i * 8 + 4 + k] = (float)(w[k] / sum); } });
        foreach (float x in f) o.Write(x);
    }
    // Orders hairs so that the first however many are always spread evenly over the scalp.
    static void Spread(ref List<Strand> a, Random rnd) {
        List<Strand> left = a.OrderBy(delegate (Strand s) { return rnd.Next(); }).ToList(), o = new List<Strand>();
        for (double gap = .012; gap > .0015 && left.Count > 0; gap *= .72) { Dictionary<long, List<V>> grid = new Dictionary<long, List<V>>(); Func<V, int, int, int, long> key = delegate (V p, int x, int y, int z) { return (((long)(p.x / gap + 500) + x) << 40) | (((long)(p.y / gap + 2000) + y) << 20) | ((long)(p.z / gap + 500) + z); };
            foreach (Strand s in o) { long q = key(s.P[0], 0, 0, 0); if (!grid.ContainsKey(q)) grid[q] = new List<V>(); grid[q].Add(s.P[0]); } List<Strand> next = new List<Strand>();
            foreach (Strand s in left) { V p = s.P[0]; bool ok = true; for (int x = -1; x < 2 && ok; x++) for (int y = -1; y < 2 && ok; y++) for (int z = -1; z < 2 && ok; z++) { List<V> l; if (grid.TryGetValue(key(p, x, y, z), out l)) foreach (V v in l) if ((v - p).Len() < gap) { ok = false; break; } }
                if (ok) { o.Add(s); long q = key(p, 0, 0, 0); if (!grid.ContainsKey(q)) grid[q] = new List<V>(); grid[q].Add(p); } else next.Add(s); } left = next; }
        o.AddRange(left); a = o;
    }
    // Each the average of its neighbours at the root, spaced at least `gap` apart.
    static List<Strand> Leads(List<Strand> a, double reach, double gap, int most) {
        List<int> pick = new List<int>(); for (int i = 0; i < a.Count && pick.Count < most; i++) { bool ok = true; foreach (int j in pick) if ((a[j].P[0] - a[i].P[0]).Len() < gap) { ok = false; break; } if (ok) pick.Add(i); }
        Strand[] o = new Strand[pick.Count]; Parallel.For(0, o.Length, delegate (int q) { Strand s = a[pick[q]]; int n = s.P.Length; V[] p = new V[n]; double[] occ = new double[n]; double sum = 0;
            foreach (Strand t in a) { double d = (t.P[0] - s.P[0]).Len(); if (d > reach) continue; double off = (t.P[n / 2] - s.P[n / 2]).Len(), w = (1 - d / reach) * Math.Exp(-off * off / (reach * reach)); if (t == s) w = 1; sum += w; for (int i = 0; i < n; i++) { p[i] = p[i] + t.P[i] * w; occ[i] += t.Occ[i] * w; } }
            for (int i = 0; i < n; i++) { p[i] = p[i] * (1 / sum); occ[i] /= sum; } o[q] = new Strand { P = p, Occ = occ, Seed = s.Seed }; }); return o.ToList();
    }

    // Where hair grows: hairline height above the eyes, from the brow round to the nape, set back a little at the temples.
    static void Hairline(Head h) {
        double[] la = { 0, .30, .62, .88, 1.08, 1.22, 1.40, 1.46, 1.80, 1.92, 2.20, 3.15 }, ly = { .061, .062, .068, .057, .037, .006, -.020, .002, .002, -.022, -.056, -.080 };
        scalpArea = delegate (V p, V n, double m) {
            double az = Math.Atan2(Math.Abs(p.z), p.x - h.C.x), y = p.y - h.Eye.y; int i = 0; while (i < la.Length - 2 && az > la[i + 1]) i++; double line = Mix(ly[i], ly[i + 1], Cl((az - la[i]) / (la[i + 1] - la[i]), 0, 1));
            line += .0020 * Wob(p, 190, 1) + .0014 * Wob(p, 520, 2); if (y < .0125 && az > 1.44 && az < 1.95 && Math.Abs(p.z) > h.Rad.z + .0028) return 0; /* the ear itself */ return Math.Pow(Smooth(line - .003, line + .013, y), 1.35);
        };
    }
    // Keeps hair that has been combed down from drifting further than `off` from the skin.
    static V Hug(Head h, V a, double off) { return h.Skin.Up(a) * (-60 * Math.Max(0, Math.Min(.02, h.Skin.At(a)) - off)); }
    static V[] Spring(Root3 q, V goes, double len, double turns, double rad, double ph, int nn) {
        V a1 = Unit(q.N.Cross(new V(.3, .2, .9))), a2 = q.N.Cross(a1); V[] p = new V[nn]; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), an = ph + t * turns * 6.2832; p[j] = q.P + goes * (len * t) + (a1 * Math.Cos(an) + a2 * Math.Sin(an)) * (rad * Smooth(0, .18, t)); } return p; }

    static List<Strand> Grown(string cut, Person k, Head h, Cut2 c, Random rnd, List<Strand> tail, double[] knot) {
        int nn = c.Nodes; List<Root3> roots = Scatter(h, c.Roots, rnd, scalpArea); Strand[] o = new Strand[roots.Count]; double[] rs = new double[roots.Count * 6]; for (int i = 0; i < rs.Length; i++) rs[i] = rnd.NextDouble();
        V tie = cut == "knot" ? new V(h.C.x - h.Rad.x * .74, h.Top + .001, 0) : new V(h.C.x - h.Rad.x - .008, h.Eye.y + (k.Woman ? .070 : .058), 0);
        Parallel.For(0, roots.Count, delegate (int i) {
            Root3 q = roots[i]; double r0 = rs[i * 6], r1 = rs[i * 6 + 1], r2 = rs[i * 6 + 2] * 2 - 1, r3 = rs[i * 6 + 3] * 2 - 1, r4 = rs[i * 6 + 4] * 2 - 1, r5 = rs[i * 6 + 5]; double sd = q.P.z >= 0 ? 1 : -1, az = Math.Atan2(Math.Abs(q.P.z), q.P.x - h.C.x), y = q.P.y - h.Eye.y; V jit = new V(r2, r3, r4); V[] p; double edge = Smooth(0, .9, q.W);
            double burn = Smooth(.034, .012, y) * Smooth(1.50, 1.42, az) * Smooth(.80, .95, az);
            if (burn > .5 && !c.Curly && !k.Woman) { // sideburns, cut short and running down into the beard
                V dn = new V(-.12, -1, 0) + q.N * .35 + jit * .22; p = Grow(h, q.P, dn, Mix(.006, .011, r0) * Mix(.5, 1, edge) * (cut == "buzz" ? .55 : 1), nn, .0006, 20, delegate (V a, double t) { return dn; });
            } else if (cut == "long") {
                // Lifted off the brow, carried back over the crown and behind the ears, falling in loose waves to the collar.
                double front = Smooth(1.9, .5, az), top = Smooth(.045, .085, y); double len = Mix(.205, .275, r0) * Mix(1, .66, Smooth(1.7, 3.0, az)) * Mix(.35, 1, edge); double w1 = Wob(q.P, 75, 4), w2 = Wob(q.P, 120, 9); double layer = Math.Pow(r1, .7), off = .0015 + Mix(.007, Mix(.015, .024, front), top) * layer * (1 + .15 * w1);
                p = Grow(h, q.P, q.N * Mix(.5, 1.05, front * top) + new V(-.55, .55 * top, sd * .10) + jit * .10, len, nn, off, 44, delegate (V a, double t) {
                    double behind = Smooth(h.C.x - .005, h.C.x - .080, a.x), under = Smooth(h.Eye.y - .055, h.Eye.y - .10, a.y); V back = new V(-1, .06 * top - .20 * (1 - top), sd * .10 * w2 + (Cl((a.z + .012) / .045, -1, 1) * .16)); V down = new V(-.10 - .22 * under, -1, sd * (.10 * under - .10));
                    return back * (1 - behind) + down * behind + new V(0, .10 * w1, .16 * w2) + jit * .05; });
            } else if (cut == "slick") {
                // Combed straight back and pressed flat, the marks of the comb still in it.
                double top = Smooth(.030, .085, y), w1 = Wob(q.P, 85, 4), w2 = Wob(q.P, 210, 9); double len = Mix(.100, .140, r0) * Mix(1, .55, Smooth(1.7, 2.9, az)) * Mix(.35, 1, edge);
                p = Grow(h, q.P, q.N * .42 + new V(-1, .22 * top, 0) + jit * .06, len, nn, .0012 + Mix(.004, .0135, top) * Math.Pow(r1, .7) * (1 + .12 * w1), 52, delegate (V a, double t) { double round = Math.Atan2(Math.Abs(a.z), a.x - h.C.x); return new V(-1 + .72 * Smooth(h.C.x - .035, h.C.x - .085, a.x), -.18 - .95 * Smooth(1.35, 2.5, round), sd * -.12 * Smooth(1.8, 2.6, round) + .05 * w2) + jit * .03 + Hug(h, a, .003 + .010 * top * r1); });
            } else if (cut == "curtain") {
                // Parted down the middle, falling in two curves past the cheekbones.
                double part = q.P.z + .004 + jit.x * .002, ps = part >= 0 ? 1 : -1, fr = Smooth(2.2, .7, az), w1 = Wob(q.P, 80, 5), w2 = Wob(q.P, 130, 2); double len = Mix(.100, .150, r0) * Mix(1, .66, Smooth(1.7, 3.0, az)) * Mix(.45, 1, edge);
                p = Grow(h, q.P, q.N * Mix(.7, 1.20, fr) + new V(.10 * fr - .3, .32, ps * .55 * fr) + jit * .09, len, nn, .002 + Mix(.005, .017, Smooth(.030, .090, y)) * Math.Pow(r1, .7), 56, delegate (V a, double t) { double fall = Smooth(.10, .60, t + (h.Top - a.y) * 3.0 - .10); V over = new V(-.42 + .25 * fr, -.28, ps * .62 * Smooth(3.0, 1.6, az) * Smooth(.105, .070, Math.Abs(a.z))); V down = new V(Mix(-.24, .14, fr) * (1 - 1.5 * t) + .10 * w1, -1, -ps * (.02 + .16 * t) + .10 * w2); return over * (1 - fall) + down * fall + jit * .05; });
            } else if (c.Tied) {
                // Drawn back tight to one place, where the ponytail or the knot begins.
                V goal = tie + jit * (cut == "knot" ? .007 : .006); double way = (goal - q.P).Len() * 1.10; V[] a = Grow(h, q.P, q.N * .34 + Unit(goal - q.P), way, nn, .0014 + .0080 * Math.Pow(r1, .8) * Smooth(0, .5, edge), 60, delegate (V b, double t) { return Unit(goal - b) + h.Skin.Up(b) * .22 * (1 - t) + new V(0, .05 * Wob(q.P, 170, 6), 0); });
                p = new V[nn]; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0); p[j] = a[j] + (goal - a[nn - 1]) * (t * t); }
            } else if (cut == "side") {
                // Parted low on one side and combed over, tapering to the ears and neck.
                double part = q.P.z + .034 + jit.x * .0025, ps = part >= 0 ? 1 : -1, top = Smooth(Mix(.030, -.050, Smooth(1.9, 2.5, az)), .078, y), fr = Smooth(1.7, .6, az), w1 = Wob(q.P, 85, 3), w2 = Wob(q.P, 140, 8); double len = Mix(Mix(.007, .022, Smooth(-.07, .040, y)), ps > 0 ? .100 : .058, top) * Mix(1, .62, Smooth(1.5, 2.7, az)) * Mix(.82, 1.08, r0) * Mix(.45, 1, edge);
                p = Grow(h, q.P, q.N * Mix(.45, 1.20, top * fr) + new V(.12 * fr - .30, .14 * top - .35 * (1 - top), ps * .55 * top * Smooth(2.5, 1.5, az)) + jit * .10, len, nn, .0012 + .020 * Math.Pow(r1, .7) * top, 56, delegate (V a, double t) { double over = Smooth(.035, .078, Math.Abs(a.z)), behind = Smooth(h.C.x - .025, h.C.x - .080, a.x); return Mixv(new V(-.62 + .34 * fr + .10 * w1, -.10 - 1.0 * over - .6 * (1 - top), ps * .9 * top * (1 - over) * Smooth(2.5, 1.5, az) + .12 * w2), new V(-.22, -1, sd * -.10 + .15 * w2), behind) + jit * .05 + Hug(h, a, .004 + .016 * top * r1); });
            } else if (cut == "tousle") {
                // Unruly waves going their own way, tumbling over the brow and ears.
                double top = Smooth(.0, .080, y); double len = Mix(.018, .066, top) * Mix(.75, 1.12, r0) * Mix(.5, 1, edge); V go = new V(Wob(q.P, 62, 1) * 1.1 + .16 - .5 * (1 - top), .1 - .5 * (1 - top), Wob(q.P, 58, 6) * 1.1 + sd * .22), turn = new V(Wob(q.P, 95, 3), 0, Wob(q.P, 90, 8));
                p = Grow(h, q.P, q.N * Mix(.7, 1.15, top) + go * .5 + jit * .16, len, nn, .002 + Mix(.005, .026, top) * Math.Pow(r1, .7), 52, delegate (V a, double t) { return go + turn * (1.1 * t) + new V(0, .5 - 1.5 * t, 0) + h.Skin.Up(a) * (.5 * (1 - t)) + jit * .09; });
            } else if (cut == "mullet") {
                // Choppy on top, clipped over the ears, and long down the back of the neck.
                double top = Smooth(.030, .078, y), back = Smooth(1.95, 2.45, az), fr = Smooth(1.6, .5, az), w1 = Wob(q.P, 90, 3), w2 = Wob(q.P, 115, 7); double len = Mix(Mix(.009, .056, top), .165, back * Smooth(.085, .02, y)) * Mix(.78, 1.10, r0) * Mix(.45, 1, edge); V go = new V(Mix(-.7, .30, fr) + .3 * w1, .25, w2 * .9);
                p = Grow(h, q.P, q.N * Mix(.5, 1.0, top) + go * Mix(.9, .5, top) + new V(0, -.5 * (1 - top), 0) + jit * .12, len, nn, .0012 + .017 * Math.Pow(r1, .7) * Math.Max(top, back * .45), 44, delegate (V a, double t) { return Mixv(go + new V(0, .5 - 1.7 * t - .6 * (1 - top), 0) + h.Skin.Up(a) * (.4 * (1 - t) * top), new V(Mix(.10, -.30, t) + .10 * w1, -1, sd * Mix(-.10, .10, t) + .16 * w2), back) + jit * .06; });
            } else if (cut == "mohawk" && !c.Curly) {
                // Shaved close at the sides, with a tall ridge from the brow to the nape in broken, slightly swept-back pieces.
                double strip = Smooth(.040, .029, Math.Abs(q.P.z)) * Smooth(-.045, .0, y), tall = Mix(.040, .080, Smooth(3.0, 1.1, az) * Smooth(-.02, .07, y)), w1 = Wob(q.P, 95, 3); double len = Mix(Mix(.0022, .0060, Smooth(-.07, .05, y)), tall, strip) * Mix(.80, 1.06, r0) * Mix(.5, 1, edge);
                V up = Unit(new V(q.P.x - h.C.x + .012, (q.P.y - h.C.y) * 1.30, 0)), flat = new V(-.70, -.65, 0) + q.N * .22;
                p = Grow(h, q.P, strip > .15 ? up + q.N * .25 + jit * .09 : flat + jit * .10, len, nn, .0006 + .003 * r1 * strip, 34, delegate (V a, double t) { return strip > .15 ? up + new V(-.55 * t * t + .10 * w1, 0, -a.z * 11 + .16 * w1 * t) + jit * .07 : flat; });
            } else if (cut == "buzz") {
                double top = Smooth(.0, .09, y); V up = q.N * .60 + new V(-.45 + 1.05 * top, -.55 * (1 - top), 0) + jit * .16; p = Grow(h, q.P, up, Mix(.0030, .0056, top) * Mix(.8, 1.12, r0) * Mix(.6, 1, edge), nn, .0005, 10, delegate (V a, double t) { return up; });
            } else if (c.Curly) {
                // Springy curls: close all over, grown out into a full round, stacked over shaved sides, or down the middle only.
                bool big = cut == "afro", ridge = cut == "mohawk"; double rise = big ? Smooth(-.05, .07, y) : cut == "fade" ? Smooth(.026, .078, y) : ridge ? Smooth(.044, .032, Math.Abs(q.P.z)) * Smooth(-.05, .0, y) : Smooth(-.03, .085, y);
                double len = (big ? Mix(.044, .074, rise) : cut == "fade" ? Mix(.0015, .036, Math.Pow(rise, 1.7)) : ridge ? Mix(.0024, Mix(.034, .062, Smooth(3.0, 1.0, az)), rise) : Mix(.010, .034, rise)) * Mix(big ? .84 : .75, big ? 1.05 : 1.10, r0) * Mix(.4, 1, edge); V round = new V(Wob(q.P, 210, 3), Wob(q.P, 230, 5), Wob(q.P, 220, 7));
                V goes = Unit(big ? q.N * .55 + Unit(q.P - h.C) * .7 + round * .28 : ridge ? (rise > .2 ? Unit(new V(q.P.x - h.C.x, (q.P.y - h.C.y) * 1.25, -q.P.z * .4)) + round * .30 : q.N * .3 + new V(-.7, -.6, 0)) : q.N * .75 + new V(-.10, (cut == "fade" ? .55 : .30) * rise, 0) + round * (cut == "fade" ? .42 : .55));
                double lie = Smooth(.004, .010, len); p = Spring(q, Unit(Mixv(q.N * .4 + new V(-.6, -.55, 0), goes, lie)) + jit * .10, len, big ? Mix(3.0, 5.0, r1) : Mix(1.6, 3.0, r1), Mix(.0014, .0030, r5) * (big ? 1.25 : 1) * lie, Wob(q.P, 160, 2) * 6 + r0 * 1.4, nn);
            } else if (cut == "pomp") {
                // Piled up off the brow, rolled back over the crown, with the sides combed tight behind the ears.
                double top = Smooth(.025, .080, y), fr = Smooth(1.9, .5, az), pile = top * Mix(.45, 1, fr), w1 = Wob(q.P, 80, 4), w2 = Wob(q.P, 130, 2); double len = Mix(.042, .118, pile) * Mix(.86, 1.08, r0) * Mix(.4, 1, edge);
                p = Grow(h, q.P, q.N * .6 + new V(.50 * pile - .7 * (1 - pile), .9 * pile, 0) + jit * .08, len, nn, .0015 + Mix(.005, .036, pile) * Math.Pow(r1, .7), 56, delegate (V a, double t) { double roll = Smooth(.10, .55, t); return new V(Mix(.25, -1.1, roll) * pile - (1 - pile) + .08 * w1, Mix(.9, -.30, roll) * pile - .45 * (1 - pile), sd * Mix(-.10, .10, pile) + .10 * w2) + jit * .04; });
            } else if (cut == "quiff") {
                // Short tapered sides under a longer top, pushed up off the brow and over to one side.
                double top = Smooth(.036, .070, y), fr = Smooth(2.0, .2, az), w1 = Wob(q.P, 90, 3), w2 = Wob(q.P, 130, 8); double len = Mix(Mix(.0030, .0095, Smooth(-.07, .045, y)), Mix(.040, .072, fr), Math.Pow(top, 1.25)) * Mix(.74, 1.06, r0) * Mix(.45, 1, edge);
                V side = new V(-.75, -.62, 0); p = Grow(h, q.P, q.N * Mix(.45, .9, top) + Mixv(side, new V(.18 * fr, .55, .12), top) + jit * .12, len, nn, .0008 + .013 * Math.Pow(r1, .7) * top, Mix(30, 40, top), delegate (V a, double t) { double roll = Smooth(.12, .85, t); V up = Mixv(new V(.34 * fr - .1, 1, .10 + .25 * w1), new V(-1, .10 - .35 * (1 - fr), .42 + .45 * w2), roll); return Mixv(side + q.N * .15, up, top) + jit * .09; });
            } else {
                // A working haircut: clipped sides, and a short textured top brushed forward.
                double top = Smooth(.032, .070, y), fr = Smooth(2.4, .4, az), w1 = Wob(q.P, 100, 3), w2 = Wob(q.P, 120, 8); double len = Mix(Mix(.0032, .0105, Smooth(-.07, .045, y)), Mix(.026, .037, fr), Math.Pow(top, 1.2)) * Mix(.74, 1.08, r0) * Mix(.5, 1, edge); V side = new V(-.70, -.66, 0) + q.N * .16;
                p = Grow(h, q.P, q.N * Mix(.45, 1.0, top) + Mixv(side, new V(.30, .20, .10 * w1), top) + jit * .14, len, nn, .0008 + .010 * Math.Pow(r1, .7) * top, 42, delegate (V a, double t) { return Mixv(side, new V(.85 + .2 * w2, .55 - 1.15 * t, .55 * w1), top) + jit * .10; });
            }
            o[i] = new Strand { P = p, Seed = r5 };
        });
        List<Strand> all = o.ToList();
        if (c.Tied) { if (cut == "knot") Bun(tail, h, tie, nn, rnd, knot); else Tail(tail, h, tie, nn, rnd, k.Woman); Gather(all, 60, .22, 0, rnd); Collide(all, h); return all; }
        if (c.Curly) { Gather(all, 26, .80, 0, rnd, .002, .014); return all; } if (cut == "buzz") return all;
        Gather(all, 9, .34, 0, rnd);
        // Small locks, then large ones: how many hairs, how hard they are drawn together, how much they wave.
        double[] l = cut == "long" ? new double[] { .0016, 230, .36, .0052 } : cut == "mohawk" ? new double[] { .0010, 120, .55, .0018 } : cut == "slick" ? new double[] { 0, 90, .34, 0 } : cut == "curtain" ? new double[] { .0014, 210, .40, .0040 } : cut == "side" ? new double[] { .0008, 190, .38, .0022 } : cut == "tousle" ? new double[] { .0016, 130, .56, .0042 } : cut == "mullet" ? new double[] { .0014, 130, .52, .0040 } : cut == "pomp" ? new double[] { .0008, 220, .36, .0026 } : cut == "quiff" ? new double[] { .0010, 190, .42, .0018 } : new double[] { .0008, 90, .52, .0010 };
        Gather(all, 46, .40, l[0], rnd); Gather(all, (int)l[1], l[2], l[3], rnd); Collide(all, h); return all;
    }

    // A ponytail: separate locks leaving the tie together, each with its own weight and wave.
    static void Tail(List<Strand> o, Head h, V tie, int nn, Random rnd, bool full) {
        int locks = 11; double[] an = new double[locks], ph = new double[locks], ln = new double[locks], fr = new double[locks]; for (int i = 0; i < locks; i++) { an[i] = i * 2.4 + rnd.NextDouble() * .5; ph[i] = rnd.NextDouble() * 6.28; ln[i] = Mix(.80, 1, rnd.NextDouble()); fr[i] = 1 + rnd.NextDouble() * .7; }
        for (int s = 0; s < 2400; s++) { int g = rnd.Next(locks); double ra = Math.Sqrt((g + .5) / locks), a = rnd.NextDouble() * 6.2832, q = Math.Sqrt(rnd.NextDouble()), len = (full ? .275 : .235) * ln[g] * Mix(.72, 1.05, rnd.NextDouble()); bool wild = rnd.NextDouble() < .04; V dir = new V(-1, .30, 0), pos = tie; V[] p = new V[nn];
            for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), body = .0045 + (full ? .0135 : .0115) * Math.Sin(Math.PI * Math.Min(1, t * .80 + .06)), own = Mix(.0075, .0030, t) * (wild ? 2.6 : 1); if (j > 0) { dir = Unit(dir * .52 + new V(-.10, -1, 0)); pos = pos + dir * (len / (nn - 1)); } V side = new V(0, 0, 1), deep = Unit(side.Cross(dir));
                double w = Math.Sin(ph[g] + t * fr[g] * 6.28) * .0050 * Smooth(.15, .6, t); p[j] = pos + (side * Math.Cos(an[g]) + deep * Math.Sin(an[g])) * (ra * body) + (side * Math.Cos(a) + deep * Math.Sin(a)) * (q * own) + side * w; }
            o.Add(new Strand { P = p, Seed = rnd.NextDouble() * .6 + (g % 7) / 7.0 * .4, Wide = 2 }); }
    }
    // A knot: a few thick locks wound round each other at the crown, with some ends escaping.
    static void Bun(List<Strand> o, Head h, V tie, int nn, Random rnd, double[] knot) {
        V ax = Unit(new V(-.62, .78, 0)), e1 = new V(0, 0, 1), e2 = ax.Cross(e1), mid = tie + ax * .017; V k = mid - h.Joint; knot[0] = k.x; knot[1] = k.y; knot[2] = k.z; knot[3] = .040; int locks = 7;
        for (int s = 0; s < 2600; s++) { int g = rnd.Next(locks); double from = g * 6.2832 / locks * 3, a = rnd.NextDouble() * 6.2832, q = Math.Sqrt(rnd.NextDouble()), turn = Mix(3.6, 5.2, rnd.NextDouble()), slip = rnd.NextDouble() * .5; bool wild = rnd.NextDouble() < .035; double lift = ((g * 3 % locks) / (locks - 1.0) - .5) * .022; V[] p = new V[nn];
            for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0), an = from + slip + t * turn, tw = a + t * 5, big = Mix(.0205, .0135, Math.Abs(lift) / .011 * .7 + .3 * t) + q * .0075 * Math.Cos(tw), up = lift + q * .0075 * Math.Sin(tw) + .004 * Math.Sin(an * 2 + g); if (wild) { big += .020 * t * t; up += .016 * t * t * Math.Sin(a); }
                p[j] = Mixv(tie + ax * .004, mid + (e1 * Math.Cos(an) + e2 * Math.Sin(an)) * big + ax * up, Smooth(-.02, .14, t)); }
            o.Add(new Strand { P = p, Seed = rnd.NextDouble() * .5 + (g % 7) / 7.0 * .5, Wide = 2 }); }
    }

    // Ropes of hair hanging from a loose crown to the collar. Every hair keeps its place on the surface of its rope.
    static List<Strand> Locs(Head h, Cut2 c, Random rnd, out List<Strand> ropes) {
        int nn = c.Nodes; List<Root3> roots = Scatter(h, c.Roots, rnd, scalpArea); List<Root3> at = new List<Root3>(); double gap = .0135; while (at.Count < 150 && gap > .006) { foreach (Root3 q in roots) { if (at.Count >= 150) break; if (q.W > .45 && at.All(delegate (Root3 a) { return (a.P - q.P).Len() > gap; })) at.Add(q); } gap *= .92; }
        ropes = new List<Strand>(); foreach (Root3 q in at) { double r1 = rnd.NextDouble(), sd = q.P.z >= 0 ? 1 : -1, az = Math.Atan2(Math.Abs(q.P.z), q.P.x - h.C.x), y = q.P.y - h.Eye.y, part = q.P.z + .010, ps = part >= 0 ? 1 : -1, fr = Smooth(1.9, .5, az), w1 = Wob(q.P, 90, 3), w2 = Wob(q.P, 110, 7); double len = Mix(.125, .185, rnd.NextDouble()) * Mix(1, .74, Smooth(1.6, 3.0, az));
            V[] p = Grow(h, q.P, q.N * .8 + new V(-.25, .45, ps * .55 * fr), len, nn, .0052 + Mix(.002, .016, Smooth(.02, .09, y)) * r1, 44, delegate (V a, double t) { double fall = Smooth(.10, .50, t * .8 + (h.Top - a.y) * 3.0 - .08), away = a.z >= -.004 ? 1 : -1; return new V(-.55 - .30 * (1 - fr) + .12 * w1, -.12, away * Mix(.12, 1.0, fr) + .22 * w2) * (1 - fall) + new V((a.y < h.Eye.y ? .02 : Mix(-.14, -.42, fr)) + .10 * w1, -1, away * Mix(.14, -.10, t) + .12 * w2) * fall; }); ropes.Add(new Strand { P = p, Seed = r1 }); }
        List<Strand> rp = ropes; Strand[] o = new Strand[roots.Count]; double[] own = roots.Select(delegate (Root3 q) { return rnd.NextDouble(); }).ToArray();
        Parallel.For(0, roots.Count, delegate (int i) { int best = 0; double bd = 1e9; for (int j = 0; j < rp.Count; j++) { double d = (rp[j].P[0] - roots[i].P).Len(); if (d < bd) { bd = d; best = j; } } double u = own[i], v = own[(i * 7 + 3) % own.Length]; V[] p = Twine(rp[best].P, best, u * 6.2832, Girth(best) * Mix(.82, 1.08, v)); V root = roots[i].P; for (int j = 0; j < nn; j++) { double t = j / (nn - 1.0); p[j] = Mixv(root, p[j], Smooth(0, .10, t)); } o[i] = new Strand { P = p, Seed = u * .35 + (best % 13) / 20.0 }; });
        return o.ToList();
    }
    static double Girth(int rope) { return Mix(.0034, .0048, (rope * 37 % 11) / 10.0); }
    static V[] Twine(V[] l, int rope, double an, double girth) { int n = l.Length; V[] p = new V[n]; for (int j = 0; j < n; j++) { double t = j / (n - 1.0); V dir = Unit(l[Math.Min(n - 1, j + 1)] - l[Math.Max(0, j - 1)]), s1 = Unit(dir.Cross(new V(.3, .2, 1))), s2 = dir.Cross(s1); double tw = an + t * 7 + rope, lump = 1 + .16 * Math.Sin(t * 34 + rope * 2.1); p[j] = l[j] + (s1 * Math.Cos(tw) + s2 * Math.Sin(tw)) * (girth * lump * Mix(1, .72, t)); } return p; }
    // Draws hairs together into locks. Unlike Clump, short hair is neither gathered nor waved, so clipped sides stay neat.
    static void Gather(List<Strand> a, int per, double amount, double wave, Random rnd, double small = .012, double big = .070) {
        int m = Math.Max(1, a.Count / per); int[] lead = new int[m]; double[] ph = new double[m], fr = new double[m]; for (int i = 0; i < m; i++) { lead[i] = rnd.Next(a.Count); ph[i] = rnd.NextDouble() * 6.28; fr[i] = 1.0 + rnd.NextDouble() * .9; }
        V[][] src = a.Select(delegate (Strand s) { return (V[])s.P.Clone(); }).ToArray(); double[] own = new double[a.Count], len = a.Select(delegate (Strand s) { return Long(s); }).ToArray(); for (int i = 0; i < own.Length; i++) own[i] = rnd.NextDouble();
        Parallel.For(0, a.Count, delegate (int i) {
            int best = 0; double bd = 1e9; for (int j = 0; j < m; j++) { double d = (src[lead[j]][0] - src[i][0]).Len() + Math.Abs(len[lead[j]] - len[i]) * .25; if (d < bd) { bd = d; best = j; } }
            V[] l = src[lead[best]]; int n = src[i].Length; double grown = Smooth(small, big, len[i]), k = own[i] < .03 ? 0 : amount * Mix(.7, 1.15, own[i]) * grown;
            for (int j = 1; j < n; j++) { double t = j / (n - 1.0); V p = src[i][j] + (l[j] - src[i][j]) * Math.Min(.95, k * Math.Pow(t, .8)); if (wave > 0) { V dir = Unit(l[Math.Min(n - 1, j + 1)] - l[j - 1]), side = Unit(dir.Cross(new V(.3, .2, 1))); p = p + side * (Math.Sin(ph[best] + t * fr[best] * 6.28) * wave * 2 * grown * Smooth(.15, .7, t)); } a[i].P[j] = p; }
            a[i].Seed = a[i].Seed * .6 + (best % 97) / 97.0 * .4; });
    }

    // Beards with soft edges: short and sparse where they start, full along the jaw.
    static List<Strand> Whiskers(Person k, Head h, int seed) {
        Random rnd = new Random(seed); List<Strand> a = Beard(k, h, seed); Func<V, V, double, double> was = beardArea; V mo = h.Mouth; if (k.Beard == "") { beardArea = delegate (V p, V n, double m) { return 0; }; return a; }
        beardArea = delegate (V p, V n, double m) {
            double az = Math.Abs(p.z), y = p.y - mo.y; if (k.Beard == "goatee") return was(p, n, m); if (p.x < h.C.x - .016 || y < -.10) return 0; if (Math.Pow(az / .028, 2) + Math.Pow((y - .001) / .0105, 2) < 1) return 0;
            double back = Cl((mo.x - .018 - p.x) / .085, 0, 1), line = -.004 + .062 * Math.Pow(back, 1.7) + .0035 * Wob(p, 160, 4) + .002 * Wob(p, 420, 6), cheek = Smooth(line + .010, line - .014, y) * Smooth(.020, .032, az);
            double chin = Smooth(.036, .022, az) * Smooth(-.008, -.018, y), lip = Smooth(.038, .024, az) * Smooth(.0065, .012, y) * Smooth(.027, .017, y), patch = Smooth(.011, .005, az) * Smooth(-.007, -.011, y);
            return Math.Max(Math.Max(cheek, chin), Math.Max(lip * .9, patch)) * Smooth(-.092, -.052, y - .25 * Math.Max(0, .03 - az)); };
        if (k.Beard == "stubble") return a;
        if (k.Beard == "full") { a.Clear(); foreach (Root3 q in Scatter(h, 25000, rnd, beardArea)) { double az = Math.Abs(q.P.z), y = q.P.y - mo.y, sd = q.P.z >= 0 ? 1 : -1, low = Smooth(-.012, -.045, y) * Smooth(.05, .02, az), len = Mix(.0060, .0170, low) * Mix(.55, 1.15, rnd.NextDouble()) * Mix(.35, 1, q.W); V j = new V(rnd.NextDouble() - .5, rnd.NextDouble() - .5, rnd.NextDouble() - .5); V d = (y > .006 && az < .036 ? q.N * .32 + new V(0, -.75, sd * .85 * Smooth(0, .01, az)) : q.N * .34 + new V(-.10, -1, 0)) + j * .45; a.Add(new Strand { Seed = rnd.NextDouble(), P = Grow(h, q.P, d, len, 4, .0003, 40, delegate (V p, double t) { return d + new V(0, -.25, 0) + j * (t * .7); }) }); } return a; }
        List<Strand> o = new List<Strand>(); foreach (Strand s in a) { double d = beardArea(s.P[0], new V(0, 1, 0), 1), keep = Smooth(.02, k.Name == "player_red" ? .62 : .34, d); if (rnd.NextDouble() > .25 + .75 * keep) continue; double len = Mix(.28, .9, keep); for (int i = 1; i < s.P.Length; i++) s.P[i] = s.P[0] + (s.P[i] - s.P[0]) * len; o.Add(s); }
        Gather(o, 7, .5, 0, rnd); return o;
    }
}
