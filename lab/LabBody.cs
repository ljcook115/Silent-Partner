// The partners' trial bodies: leaner arms, squarer shoulders and a finer mesh, ready for cloth.py to drape their clothes.
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;

public static partial class Human {
    public static void Lab(string src, string dir, string who) {
        Src = src; Load(); Person k = Cast().First(delegate (Person q) { return q.Name == who; });
        k.Muscle -= .09; if (!k.Woman && k.Extra != "coat") k.Weight -= .02; // leaner arms than the current models
        V[] m = Shape(k); List<V[]> fits = new List<V[]>(); List<Cloth> cs = new List<Cloth>(); HashSet<int> hide = new HashSet<int>();
        foreach (string[] w in k.Wear) { Cloth c = Wear(w[0]); cs.Add(c); fits.Add(Fit(c, m)); foreach (int d in c.Del) hide.Add(d); }
        double lo = 1e9, hi = -1e9; for (int i = 0; i < 13380; i++) { lo = Math.Min(lo, m[i].y); hi = Math.Max(hi, m[i].y); } double sc = k.Height / (hi - lo); Func<V, V> cv = delegate (V p) { return new V(p.z * sc, (p.y - lo) * sc, -p.x * sc); };
        for (int i = 0; i < m.Length; i++) m[i] = cv(m[i]); double low = 0; foreach (V[] f in fits) for (int i = 0; i < f.Length; i++) { f[i] = cv(f[i]); low = Math.Min(low, f[i].y); }
        Rest r = Pose(k, m, low); List<Bit> bits = new List<Bit>(); V[] bp; double[][] bw; Settle(r, null, m, out bp, out bw);
        List<int[]> bf = new List<int[]>(); for (int i = 0; i < Body.F.Count; i++) if (Body.G[i] == "body") bf.Add(Body.F[i]); V[] bn = Normals(bp, bf);
        Func<int, bool> bare = delegate (int f) { if (Body.G[f] != "body") return false; double hidden = 0, limb = 0; foreach (int v in Body.F[f]) { if (hide.Contains(v)) hidden++; double[] g = bw[v]; limb += g[0] + g[1] * .6 + g[11] + g[12] + g[13] + g[14] + g[15] + g[16] + g[TOE] + g[TOE + 1] + g[5] + g[8] + g[6] + g[9]; } int n = Body.F[f].Length; return hidden < n && limb / n < .5; };
        bits.Add(Cut(Body, bp, bn, bp, bw, SKIN, bare));
        for (int c = 0; c < cs.Count; c++) {
            V[] p; double[][] w; Settle(r, cs[c], fits[c], out p, out w); V[] n = Normals(p, cs[c].O.F);
            foreach (IGrouping<int, string[]> g in k.Wear[c].Skip(1).Select(delegate (string s) { return s.Split(':'); }).GroupBy(delegate (string[] s) { return int.Parse(s[1]); })) {
                HashSet<int> want = new HashSet<int>(); int from = 999; foreach (string[] s in g) { if (s[0].EndsWith("+")) from = int.Parse(s[0].TrimEnd('+')); else want.Add(int.Parse(s[0])); } int[] comp = cs[c].O.Comp;
                Bit bit = Cut(cs[c].O, p, n, p, w, g.Key, delegate (int f) { return want.Contains(comp[f]) || comp[f] >= from; }); bit.Mean = Bright(cs[c].Tex, bit); bit.Tex = cs[c].Tex; bits.Add(bit); }
        }
        Bit skin0 = bits[0]; foreach (Bit b in bits) if (b.Mat == SKIN || b.Mat == JACKET || b.Mat == TROUSER) { if (b.Mat != SKIN || k.Fine) Round(b); if (b.Mat != SKIN && b.T.Count < 60000) Round(b); } else if (b.Mat == SHIRT) for (int i = 0; i < b.P.Count; i++) b.P[i] = b.P[i] - b.N[i] * (.007 * Smooth(.0, .14, r.J[3].y - b.P[i].y));
        k.Slim += .08; Slim(k, r, bits);
        // Tailored shoulders: a squarer line where the padding sits, instead of cloth following the muscle.
        double pad = k.Wear[0] == FIELD ? .009 : .016; foreach (Bit b in bits) if (b.Mat == JACKET) for (int i = 0; i < b.P.Count; i++) for (int s = 0; s < 2; s++) { double z = s == 0 ? 1 : -1; V v = b.P[i] - r.J[5 + s * 3]; if (b.P[i].z * z < .02) continue; double along = (v.z * z - v.y) * .7071, up = (v.z * z + v.y) * .7071; double g = Math.Exp(-Math.Pow((along + .012) / .050, 2)) * Smooth(.0, .055, up); b.P[i] = b.P[i] + new V(0, pad * g, z * pad * .35 * g); } Finish(k, r, bits, bp, bw);
        Head h = Study(r, m, bp, bn, bw, bits); int seed = 0; foreach (char ch in k.Name) seed = seed * 31 + ch; seed &= 0xffff;
        // Where hair and beard grow is painted on the skin for its shader. The hair itself is grown by tools/Strips.cs.
        Hairline(h); Whiskers(k, h, seed); skin0.Paint = new List<float[]>();
        for (int i = 0; i < skin0.P.Count; i++) { bool head = skin0.W[i][4] > .5; skin0.Paint.Add(new float[] { head ? (float)scalpArea(skin0.P[i], skin0.N[i], 1) : 0, head ? (float)beardArea(skin0.P[i], skin0.N[i], 1) : 0 }); }
        Save(Path.Combine(dir, who + ".raw"), bits.Where(delegate (Bit b) { return b.Mat != CAP; }).ToList(), r, k);
        using (BinaryWriter w = new BinaryWriter(File.Create(Path.Combine(dir, who + ".skin")))) { w.Write(bp.Length); foreach (V p in bp) { w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); } w.Write(bf.Sum(delegate (int[] f) { return f.Length - 2; })); foreach (int[] f in bf) for (int q = 1; q + 1 < f.Length; q++) { w.Write(f[0]); w.Write(f[q]); w.Write(f[q + 1]); } }
    }
}
