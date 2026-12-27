// Builds the game's characters from MakeHuman's CC0 body, clothes and skins (tools/human).
// Each person is a mix of body and face shapes, dressed in fitted clothes, posed onto the game's
// skeleton and written to models/. Run through tools/make_models.ps1. Uses V from Sculpt.cs.
// Characters face +X, up is +Y, their right hand is +Z. Units are metres.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Threading.Tasks;
using System.Web.Script.Serialization;

public struct Aff { // rotation/scale columns plus translation
    public V x, y, z, t;
    public static Aff Id() { Aff a; a.x = new V(1, 0, 0); a.y = new V(0, 1, 0); a.z = new V(0, 0, 1); a.t = new V(0, 0, 0); return a; }
    public V Dir(V p) { return x * p.x + y * p.y + z * p.z; }
    public V At(V p) { return Dir(p) + t; }
    public static Aff operator *(Aff a, Aff b) { Aff r; r.x = a.Dir(b.x); r.y = a.Dir(b.y); r.z = a.Dir(b.z); r.t = a.At(b.t); return r; }
    public static Aff Move(V d) { Aff a = Id(); a.t = d; return a; }
    public static Aff Turn(V axis, double ang) {
        axis = axis * (1 / axis.Len()); double c = Math.Cos(ang), s = Math.Sin(ang); Aff a = Id(); V[] e = { a.x, a.y, a.z }; V[] o = new V[3];
        for (int i = 0; i < 3; i++) o[i] = e[i] * c + axis.Cross(e[i]) * s + axis * (axis.Dot(e[i]) * (1 - c)); a.x = o[0]; a.y = o[1]; a.z = o[2]; return a;
    }
    public static Aff Arc(V from, V to) { V c = from.Cross(to); double s = c.Len(), d = from.Dot(to); return s < 1e-9 ? Id() : Turn(c, Math.Atan2(s, d)); }
    public static Aff Frame(V a, V b) { a = a * (1 / a.Len()); b = b - a * a.Dot(b); b = b * (1 / b.Len()); Aff r; r.x = a; r.y = b; r.z = a.Cross(b); r.t = new V(0, 0, 0); return r; }
    public Aff Flip() { Aff r; r.x = new V(x.x, y.x, z.x); r.y = new V(x.y, y.y, z.y); r.z = new V(x.z, y.z, z.z); r.t = new V(0, 0, 0); r.t = r.Dir(t) * -1; return r; } // inverse of a pure rotation
    public static Aff Stretch(V axis, double k) { Aff a = Id(); a.x = a.x + axis * (axis.x * (k - 1)); a.y = a.y + axis * (axis.y * (k - 1)); a.z = a.z + axis * (axis.z * (k - 1)); return a; }
    public static Aff About(V p, Aff r, V q) { return Move(q) * r * Move(p * -1); }
}

public class Obj { public List<V> P = new List<V>(); public List<double[]> T = new List<double[]>(); public List<int[]> F = new List<int[]>(), FT = new List<int[]>(); public List<string> G = new List<string>(); public int[] Comp; }
public class Cloth { public Obj O; public string Tex = ""; public int[][] I; public double[][] W; public V[] Off; public double[][] Scale = new double[3][]; public HashSet<int> Del = new HashSet<int>(); }
public class Bit { public List<V> P = new List<V>(), N = new List<V>(), R = new List<V>(); public List<double[]> UV = new List<double[]>(), W = new List<double[]>(); public List<int> T = new List<int>(); public int Mat; public double Mean = .2; public string Tex = ""; public List<float[]> Paint; }

public class Person {
    public string Name; public double Height = 1.8, Age = 30, Muscle = .7, Weight = .5, Tall = .5, Ideal = .6; public bool Woman;
    public double Cauc = 1, Afr = 0, Asian = 0; public Dictionary<string, double> Face = new Dictionary<string, double>();
    public List<string[]> Wear = new List<string[]>(); // clothes name, then "component:slot" picks
    public string Brow = "eyebrow001"; public string Extra = ""; public double Slim = .14; public string Style = "crop"; public string Beard = ""; public bool Fine; // smoother mesh, for people seen up close
    public string[] Styles; // hairstyles to choose from: written to their own files, the first is the usual one
}

public static partial class Human {
    public const int SKIN = 0, CAP = 1, SHIRT = 2, TIE = 3, JACKET = 4, TROUSER = 5, SHOE = 6, GEAR = 7, METAL = 8, EYE = 9, BROW = 10, LENS = 11, FRAME = 12, PLATE = 13, LASH = 14, BUTTON = 15;
    // Bones 0-16 match Figure's enum. Then helpers: forearm twist, toes, collarbones, six tie links, six jacket panels of two, and where each fist closes.
    // HALF bones sit in elbows, knees, shoulders and hips and take half of each bend, so limbs keep their thickness.
    // FING is thumb to little finger, three joints each, right hand then left.
    public const int TWIST = 17, TOE = 19, CLAV = 21, TIEB = 23, TAIL = 29, GRIP = 41, HALF = 43, FING = 51, BONES = 81;
    public static string Src;
    static Obj Body; static Dictionary<string, int[]> Cube = new Dictionary<string, int[]>();
    static List<string> Names = new List<string>(); static Dictionary<string, int> Id = new Dictionary<string, int>(); static int[] Dad; static object[] HeadAt;
    static List<KeyValuePair<int, double>>[] Skin; static double[][] Mine; // per rig bone: share of each game bone
    static Dictionary<string, Cloth> closet = new Dictionary<string, Cloth>();

    static double Num(string s) { return double.Parse(s, CultureInfo.InvariantCulture); }
    static double Cl(double v, double a, double b) { return v < a ? a : v > b ? b : v; }
    static double Mix(double a, double b, double t) { return a + (b - a) * t; }
    static double Smooth(double a, double b, double x) { x = Cl((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
    static V Unit(V v) { double l = v.Len(); return l < 1e-12 ? new V(0, 1, 0) : v * (1 / l); }

    // ---------------------------------------------------------------- files
    static Obj Read(string path) {
        Obj o = new Obj(); string g = "";
        foreach (string line in File.ReadLines(path)) {
            string[] a = line.Split(new char[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries); if (a.Length < 2) continue;
            if (a[0] == "v") o.P.Add(new V(Num(a[1]), Num(a[2]), Num(a[3]))); else if (a[0] == "vt") o.T.Add(new double[] { Num(a[1]), Num(a[2]) }); else if (a[0] == "g") g = a[1];
            else if (a[0] == "f") {
                int n = a.Length - 1; int[] f = new int[n], t = new int[n];
                for (int i = 0; i < n; i++) { string[] q = a[i + 1].Split('/'); f[i] = int.Parse(q[0]) - 1; t[i] = q.Length > 1 && q[1] != "" ? int.Parse(q[1]) - 1 : -1; }
                o.F.Add(f); o.FT.Add(t); o.G.Add(g);
            }
        }
        int[] r = new int[o.P.Count]; for (int i = 0; i < r.Length; i++) r[i] = i;
        foreach (int[] f in o.F) for (int i = 1; i < f.Length; i++) r[Root(r, f[i])] = Root(r, f[0]);
        Dictionary<int, int> size = new Dictionary<int, int>(); foreach (int[] f in o.F) { int c = Root(r, f[0]); int s; size.TryGetValue(c, out s); size[c] = s + 1; }
        List<int> order = size.OrderByDescending(delegate (KeyValuePair<int, int> k) { return k.Value; }).Select(delegate (KeyValuePair<int, int> k) { return k.Key; }).ToList();
        Dictionary<int, int> rank = new Dictionary<int, int>(); for (int i = 0; i < order.Count; i++) rank[order[i]] = i;
        o.Comp = new int[o.F.Count]; for (int i = 0; i < o.Comp.Length; i++) o.Comp[i] = rank[Root(r, o.F[i][0])]; return o;
    }
    static int Root(int[] r, int i) { while (r[i] != i) { r[i] = r[r[i]]; i = r[i]; } return i; }

    static void AddTarget(V[] p, string name, double w) {
        if (Math.Abs(w) < 1e-4) return; string path = Path.Combine(Src, "targets", name.Replace('/', Path.DirectorySeparatorChar) + ".target.gz");
        if (!File.Exists(path)) { Console.WriteLine("missing shape " + name); return; }
        using (StreamReader s = new StreamReader(new GZipStream(File.OpenRead(path), CompressionMode.Decompress))) {
            string l; while ((l = s.ReadLine()) != null) { if (l.Length == 0 || l[0] == '#') continue; string[] a = l.Split(new char[] { ' ' }, StringSplitOptions.RemoveEmptyEntries); if (a.Length < 4) continue; int i = int.Parse(a[0]); p[i] = p[i] + new V(Num(a[1]), Num(a[2]), Num(a[3])) * w; }
        }
    }

    static Cloth Wear(string name) {
        Cloth c; if (closet.TryGetValue(name, out c)) return c; c = new Cloth(); string dir = Path.Combine(Src, "clothes", name); if (!Directory.Exists(dir)) dir = Path.Combine(Src, "eyes", name);
        string obj = ""; bool verts = false, del = false; List<int[]> idx = new List<int[]>(); List<double[]> ws = new List<double[]>(); List<V> off = new List<V>();
        foreach (string line in File.ReadLines(Directory.GetFiles(dir, "*.mhclo")[0])) {
            string[] a = line.Split(new char[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries); if (a.Length == 0 || a[0][0] == '#') continue;
            if (a[0] == "obj_file") obj = line.Substring(line.IndexOf("obj_file") + 8).Trim();
            else if (a[0] == "x_scale") c.Scale[0] = new double[] { Num(a[1]), Num(a[2]), Num(a[3]) }; else if (a[0] == "y_scale") c.Scale[1] = new double[] { Num(a[1]), Num(a[2]), Num(a[3]) }; else if (a[0] == "z_scale") c.Scale[2] = new double[] { Num(a[1]), Num(a[2]), Num(a[3]) };
            else if (a[0] == "verts") { verts = true; del = false; } else if (a[0] == "delete_verts") { del = true; verts = false; }
            else if (del) { for (int i = 0; i < a.Length; i++) { int s; if (!int.TryParse(a[i], out s)) continue; int e = s; if (i + 2 < a.Length && a[i + 1] == "-") { e = int.Parse(a[i + 2]); i += 2; } for (int k = s; k <= e; k++) c.Del.Add(k); } }
            else if (verts) { int q; if (!int.TryParse(a[0], out q)) { verts = false; continue; }
                if (a.Length == 1) { idx.Add(new int[] { q, q, q }); ws.Add(new double[] { 1, 0, 0 }); off.Add(new V(0, 0, 0)); }
                else { idx.Add(new int[] { q, int.Parse(a[1]), int.Parse(a[2]) }); ws.Add(new double[] { Num(a[3]), Num(a[4]), Num(a[5]) }); off.Add(a.Length > 8 ? new V(Num(a[6]), Num(a[7]), Num(a[8])) : new V(0, 0, 0)); } }
        }
        foreach (string f in Directory.GetFiles(dir, "*.mhmat")) foreach (string line in File.ReadLines(f)) if (line.Trim().StartsWith("diffuseTexture")) c.Tex = Path.Combine(dir, Path.GetFileName(line.Trim().Substring(14).Trim()));
        c.O = Read(Path.Combine(dir, obj)); c.I = idx.ToArray(); c.W = ws.ToArray(); c.Off = off.ToArray(); closet[name] = c; return c;
    }
    static V[] Fit(Cloth c, V[] m) {
        double[] s = { 1, 1, 1 }; for (int k = 0; k < 3; k++) if (c.Scale[k] != null) { V a = m[(int)c.Scale[k][0]], b = m[(int)c.Scale[k][1]]; s[k] = Math.Abs(k == 0 ? a.x - b.x : k == 1 ? a.y - b.y : a.z - b.z) / c.Scale[k][2]; }
        V[] o = new V[c.I.Length]; for (int i = 0; i < o.Length; i++) o[i] = m[c.I[i][0]] * c.W[i][0] + m[c.I[i][1]] * c.W[i][1] + m[c.I[i][2]] * c.W[i][2] + new V(c.Off[i].x * s[0], c.Off[i].y * s[1], c.Off[i].z * s[2]); return o;
    }

    // ------------------------------------------------------------------ rig
    static void Load() {
        if (Body != null) return; Body = Read(Path.Combine(Src, "3dobjs", "base.obj"));
        Dictionary<string, HashSet<int>> cu = new Dictionary<string, HashSet<int>>(); for (int i = 0; i < Body.F.Count; i++) if (Body.G[i].StartsWith("joint-")) { HashSet<int> h; if (!cu.TryGetValue(Body.G[i], out h)) cu[Body.G[i]] = h = new HashSet<int>(); foreach (int v in Body.F[i]) h.Add(v); }
        foreach (KeyValuePair<string, HashSet<int>> k in cu) Cube[k.Key] = k.Value.ToArray();
        JavaScriptSerializer js = new JavaScriptSerializer(); js.MaxJsonLength = int.MaxValue;
        Dictionary<string, object> rig = (Dictionary<string, object>)js.DeserializeObject(File.ReadAllText(Path.Combine(Src, "rigs", "standard", "rig.default.json"))); if (rig.ContainsKey("bones")) rig = (Dictionary<string, object>)rig["bones"];
        foreach (string n in rig.Keys) { Id[n] = Names.Count; Names.Add(n); }
        Dad = new int[Names.Count]; HeadAt = new object[Names.Count]; foreach (string n in rig.Keys) { Dictionary<string, object> b = (Dictionary<string, object>)rig[n]; string p = b["parent"] as string; Dad[Id[n]] = string.IsNullOrEmpty(p) ? -1 : Id[p]; HeadAt[Id[n]] = b["head"]; }
        Dictionary<string, object> w = (Dictionary<string, object>)((Dictionary<string, object>)js.DeserializeObject(File.ReadAllText(Path.Combine(Src, "rigs", "standard", "weights.default.json"))))["weights"];
        Skin = new List<KeyValuePair<int, double>>[Body.P.Count]; for (int i = 0; i < Skin.Length; i++) Skin[i] = new List<KeyValuePair<int, double>>();
        foreach (string n in w.Keys) { if (!Id.ContainsKey(n)) continue; foreach (object e in (IEnumerable)w[n]) { object[] q = ((IEnumerable)e).Cast<object>().ToArray(); Skin[Convert.ToInt32(q[0])].Add(new KeyValuePair<int, double>(Id[n], Convert.ToDouble(q[1]))); } }
        Mine = new double[Names.Count][]; for (int i = 0; i < Mine.Length; i++) Mine[i] = Share(Names[i]);
    }
    static double[] Share(string n) {
        double[] s = new double[BONES]; bool r = n.EndsWith(".R"); int a = r ? 0 : 3, one = r ? 0 : 1;
        if (n.StartsWith("clavicle")) { s[CLAV + one] = .6; s[2] = .4; } else if (n.StartsWith("shoulder")) { s[CLAV + one] = .75; s[5 + a] = .25; }
        else if (n.StartsWith("upperarm")) s[5 + a] = 1; else if (n.StartsWith("lowerarm01")) { s[6 + a] = .8; s[TWIST + one] = .2; } else if (n.StartsWith("lowerarm02")) s[TWIST + one] = 1;
        else if (n.StartsWith("finger")) s[FING + one * 15 + (n[6] - '1') * 3 + (n[8] - '1')] = 1; else if (n.StartsWith("wrist") || n.StartsWith("metacarpal")) s[7 + a] = 1;
        else if (n.StartsWith("pelvis") || n == "root" || n == "spine05") s[0] = 1; else if (n == "spine04") { s[0] = .45; s[1] = .55; } else if (n == "spine03") { s[1] = .9; s[2] = .1; } else if (n == "spine02") { s[1] = .3; s[2] = .7; }
        else if (n == "spine01" || n.StartsWith("breast")) s[2] = 1; else if (n == "neck01") { s[2] = .3; s[3] = .7; } else if (n == "neck02") s[3] = 1; else if (n == "neck03") { s[3] = .7; s[4] = .3; }
        else if (n.StartsWith("upperleg")) s[11 + a] = 1; else if (n.StartsWith("lowerleg")) s[12 + a] = 1; else if (n.StartsWith("foot")) s[13 + a] = 1; else if (n.StartsWith("toe")) s[TOE + one] = 1; else s[4] = 1; return s;
    }
    static V Joint(V[] m, int b) {
        Dictionary<string, object> h = (Dictionary<string, object>)HeadAt[b]; string how = h.ContainsKey("strategy") ? (string)h["strategy"] : "CUBE"; V s = new V();
        if (how == "VERTEX") return m[Convert.ToInt32(h["vertex_index"])];
        if (how == "MEAN") { object[] q = ((IEnumerable)h["vertex_indices"]).Cast<object>().ToArray(); foreach (object o in q) s = s + m[Convert.ToInt32(o)]; return s * (1.0 / q.Length); }
        int[] c = Cube[(string)h["cube_name"]]; foreach (int i in c) s = s + m[i]; return s * (1.0 / c.Length);
    }

    // --------------------------------------------------------------- morphing
    static V[] Shape(Person k) {
        V[] p = Body.P.ToArray(); string sex = k.Woman ? "female" : "male"; double old = Cl((k.Age - 25) / 65.0, 0, 1);
        double[] mu = { Math.Max(0, 1 - k.Muscle * 2), 1 - Math.Abs(k.Muscle * 2 - 1), Math.Max(0, k.Muscle * 2 - 1) }, we = { Math.Max(0, 1 - k.Weight * 2), 1 - Math.Abs(k.Weight * 2 - 1), Math.Max(0, k.Weight * 2 - 1) };
        string[] mn = { "minmuscle", "averagemuscle", "maxmuscle" }, wn = { "minweight", "averageweight", "maxweight" }, an = { "young", "old" }; double[] ag = { 1 - old, old };
        for (int a = 0; a < 2; a++) {
            AddTarget(p, "macrodetails/caucasian-" + sex + "-" + an[a], ag[a] * k.Cauc); AddTarget(p, "macrodetails/african-" + sex + "-" + an[a], ag[a] * k.Afr); AddTarget(p, "macrodetails/asian-" + sex + "-" + an[a], ag[a] * k.Asian);
            for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) AddTarget(p, "macrodetails/universal-" + sex + "-" + an[a] + "-" + mn[i] + "-" + wn[j], ag[a] * mu[i] * we[j]);
        }
        for (int i = 1; i < 3; i++) for (int j = 0; j < 3; j++) { double w = mu[i] * we[j]; string s = sex + "-young-" + mn[i] + "-" + wn[j]; AddTarget(p, "macrodetails/height/" + s + "-maxheight", w * Math.Max(0, k.Tall * 2 - 1)); AddTarget(p, "macrodetails/proportions/" + s + "-idealproportions", w * k.Ideal); }
        foreach (KeyValuePair<string, double> f in k.Face) { if (f.Key.Contains("/l-")) AddTarget(p, f.Key.Replace("/l-", "/r-"), f.Value); AddTarget(p, f.Key, f.Value); } return p;
    }

    // -------------------------------------------------------------- the build
    public class Rest { public V[] J = new V[BONES]; public Aff[] M; public double Sole; public V Eye; public double Thigh, Shin, Upper, Fore; }

    static Rest Pose(Person k, V[] m, double lowest) {
        Rest r = new Rest(); V[] h = new V[Names.Count]; for (int i = 0; i < h.Length; i++) h[i] = Joint(m, i); Func<string, V> J = delegate (string n) { return h[Id[n]]; };
        V hipR = J("upperleg01.R"), knR = J("lowerleg01.R"), anR = J("foot.R"), shR = J("upperarm01.R"), elR = J("lowerarm01.R"), wrR = J("wrist.R"), hipL = J("upperleg01.L"), shL = J("upperarm01.L");
        r.Thigh = (knR - hipR).Len(); r.Shin = (anR - knR).Len(); r.Upper = (elR - shR).Len(); r.Fore = (wrR - elR).Len(); double ankle = anR.y - lowest;
        V hip = (hipR + hipL) * .5, sh = (shR + shL) * .5; double hy = ankle + r.Shin + r.Thigh; V lift = new V(-hip.x, hy - hip.y, -hip.z); // stands straight over its hips
        Func<V, V> up = delegate (V p) { return p + lift; }; V[] j = r.J;
        j[0] = new V(0, hy + .03, 0); j[1] = up(J("spine04")); j[2] = up(J("spine02")); j[3] = up(J("neck01")); j[4] = up(J("head")); for (int i = 1; i < 5; i++) j[i].z = 0;
        for (int s = 0; s < 2; s++) {
            string e = s == 0 ? ".R" : ".L"; double z = s == 0 ? 1 : -1; V d = new V(0, -.70711, z * .70711); V a = up(J("upperarm01" + e)); a.z *= k.Woman ? .95 : .885; a.y -= .004; /* arms hang closer in than the scan's spread pose */ j[5 + s * 3] = a; j[6 + s * 3] = a + d * r.Upper; j[7 + s * 3] = j[6 + s * 3] + d * r.Fore;
            V q = up(J("upperleg01" + e)); q.x = 0; q.y = hy; j[11 + s * 3] = q; j[12 + s * 3] = q - new V(0, r.Thigh, 0); j[13 + s * 3] = q - new V(0, r.Thigh + r.Shin, 0);
            j[TWIST + s] = j[6 + s * 3] + d * (r.Fore * .5); j[CLAV + s] = up(J("clavicle" + e)); j[TOE + s] = j[13 + s * 3] + (J("toe2-1" + e) - J("foot" + e));
        }
        r.M = new Aff[Names.Count]; bool[] done = new bool[Names.Count]; for (int i = 0; i < Names.Count; i++) Solve(r, h, i, done, lift, k);
        for (int s = 0; s < 2; s++) { V g = new V(); for (int f = 2; f < 6; f++) { int b = Id["finger" + f + "-2" + (s == 0 ? ".R" : ".L")]; g = g + r.M[Dad[b]].At(h[b]) * .25; } j[GRIP + s] = g;
            for (int f = 0; f < 5; f++) for (int q = 0; q < 3; q++) { int b = Id["finger" + (f + 1) + "-" + (q + 1) + (s == 0 ? ".R" : ".L")]; j[FING + s * 15 + f * 3 + q] = r.M[Dad[b]].At(h[b]); }
            j[HALF + s] = j[6 + s * 3]; j[HALF + 2 + s] = j[12 + s * 3]; j[HALF + 4 + s] = j[5 + s * 3]; j[HALF + 6 + s] = j[11 + s * 3]; } return r;
    }

    static void Solve(Rest r, V[] h, int b, bool[] done, V lift, Person k) {
        if (done[b]) return; done[b] = true; string n = Names[b]; Aff dad = Aff.Move(lift); if (Dad[b] >= 0) { Solve(r, h, Dad[b], done, lift, k); dad = r.M[Dad[b]]; }
        r.M[b] = dad; if (!n.EndsWith(".R") && !n.EndsWith(".L")) return; bool right = n.EndsWith(".R"); string e = right ? ".R" : ".L"; int s = right ? 0 : 3; double z = right ? 1 : -1; V u = new V(0, -.70711, z * .70711); V[] j = r.J;
        Func<string, V> J = delegate (string q) { return h[Id[q + e]]; }; Func<V, V, V, V, Aff> seg = delegate (V a0, V a1, V b0, V b1) { V d0 = Unit(a1 - a0), d1 = Unit(b1 - b0); return Aff.Move(b0) * Aff.Arc(d0, d1) * Aff.Stretch(d0, (b1 - b0).Len() / (a1 - a0).Len()) * Aff.Move(a0 * -1); };
        string c = n.Substring(0, n.Length - 2);
        if (c == "upperarm01") r.M[b] = seg(J("upperarm01"), J("lowerarm01"), j[5 + s], j[6 + s]);
        else if (c == "shoulder01") r.M[b] = Aff.Move((j[5 + s] - dad.At(J("upperarm01"))) * .6) * dad;
        else if (c == "lowerarm01" || c == "lowerarm02") { Aff f = seg(J("lowerarm01"), J("wrist"), j[6 + s], j[7 + s]); r.M[b] = Aff.About(j[6 + s], Aff.Turn(u, Twist(r, h, e, f, u) * (c == "lowerarm01" ? .15 : .62)), j[6 + s]) * f; }
        else if (c == "wrist") { Aff from = Aff.Frame(J("finger3-1") - J("wrist"), J("finger2-1") - J("finger5-1")), to = Aff.Frame(u, new V(1, 0, 0)); r.M[b] = Aff.Move(j[7 + s]) * to * from.Flip() * Aff.Move(J("wrist") * -1); }
        else if (c.StartsWith("finger")) {
            int f = c[6] - '0', q = c[8] - '0'; V p = dad.At(h[b]); double side = z; V ax = new V(side, 0, 0); double ang; V palm = new V(0, -.70711, -z * .70711);
            double[,] curl = { { 38, 62, 38 }, { 56, 78, 42 }, { 62, 80, 44 }, { 66, 78, 44 } }; // index to little finger, wrapped round a pistol grip
            if (f == 1) { // the thumb swings across, then lies forward along the frame
                if (q == 1) { r.M[b] = Aff.About(p, Aff.Turn(u, z * -.55) * Aff.Turn(palm, z * .16), p) * dad; return; } ax = palm; ang = (q == 2 ? .10 : .24) * -z; r.M[b] = Aff.About(p, Aff.Turn(ax, ang), p) * dad; return;
            }
            ang = curl[f - 2, q - 1] * Math.PI / 180; ax = Unit(new V(side, 0, 0) + u * ((f - 3.2) * -.05 * side)); r.M[b] = Aff.About(p, Aff.Turn(ax, ang), p) * dad;
        }
        else if (c == "upperleg01") r.M[b] = seg(J("upperleg01"), J("lowerleg01"), j[11 + s], j[12 + s]); else if (c == "lowerleg01") r.M[b] = seg(J("lowerleg01"), J("foot"), j[12 + s], j[13 + s]);
        else if (c == "foot") { V t = J("toe2-1") - J("foot"); double yaw = Math.Atan2(t.z, t.x); r.M[b] = Aff.About(J("foot"), Aff.Turn(new V(0, 1, 0), yaw), j[13 + s]); }
    }
    // How far the hand is rolled about the forearm compared with the arm itself.
    static double Twist(Rest r, V[] h, string e, Aff fore, V u) { V f = fore.Dir(h[Id["finger2-1" + e]] - h[Id["finger5-1" + e]]); f = Unit(f - u * f.Dot(u)); V x = new V(1, 0, 0); return Math.Atan2(f.Cross(x).Dot(u), f.Dot(x)); }

    static double[] Blend(Cloth c, int i) { // rig weights of a clothes vertex, or of a body vertex when c is null
        double[] w = new double[Names.Count]; if (c == null) { foreach (KeyValuePair<int, double> q in Skin[i]) w[q.Key] += q.Value; }
        else for (int n = 0; n < 3; n++) foreach (KeyValuePair<int, double> q in Skin[c.I[i][n]]) w[q.Key] += q.Value * Math.Max(0, c.W[i][n]);
        double s = w.Sum(); if (s > 0) for (int n = 0; n < w.Length; n++) w[n] /= s; else w[Id["head"]] = 1; return w;
    }

    // Skins every vertex of a mesh into the rest pose, and reduces its weights to the game's bones.
    static void Settle(Rest r, Cloth c, V[] src, out V[] pos, out double[][] wt) {
        V[] p = new V[src.Length]; double[][] ws = new double[src.Length][];
        Parallel.For(0, src.Length, delegate (int i) {
            double[] w = Blend(c, i); V q = new V(); double[] g = new double[BONES]; for (int b = 0; b < w.Length; b++) { if (w[b] <= 0) continue; q = q + r.M[b].At(src[i]) * w[b]; for (int n = 0; n < BONES; n++) g[n] += w[b] * Mine[b][n]; } p[i] = q; ws[i] = g; });
        pos = p; wt = ws;
    }

    static V[] Normals(V[] p, List<int[]> faces) {
        V[] n = new V[p.Length]; foreach (int[] f in faces) for (int i = 0; i < f.Length; i++) { V a = p[f[i]], b = p[f[(i + 1) % f.Length]], c = p[f[(i + f.Length - 1) % f.Length]]; V x = (b - a).Cross(c - a); double l = x.Len(); if (l < 1e-14) continue; double ang = Math.Atan2(l, (b - a).Dot(c - a)); n[f[i]] = n[f[i]] + x * (ang / l); }
        for (int i = 0; i < n.Length; i++) n[i] = Unit(n[i]); return n;
    }

    // Copies faces that pass `keep` into a surface, splitting vertices at texture seams.
    static Bit Cut(Obj o, V[] p, V[] n, V[] rest, double[][] w, int mat, Func<int, bool> keep) {
        Bit b = new Bit(); b.Mat = mat; Dictionary<long, int> map = new Dictionary<long, int>();
        for (int i = 0; i < o.F.Count; i++) { if (!keep(i)) continue; int[] f = o.F[i], t = o.FT[i]; int[] id = new int[f.Length];
            for (int k = 0; k < f.Length; k++) { long key = ((long)f[k] << 32) | (uint)(t[k] + 1); int v; if (!map.TryGetValue(key, out v)) { v = b.P.Count; map[key] = v; b.P.Add(p[f[k]]); b.N.Add(n[f[k]]); b.R.Add(rest[f[k]]); b.W.Add(w[f[k]]); b.UV.Add(t[k] >= 0 ? new double[] { o.T[t[k]][0], 1 - o.T[t[k]][1] } : new double[] { 0, 0 }); } id[k] = v; }
            for (int k = 1; k + 1 < f.Length; k++) { b.T.Add(id[0]); b.T.Add(id[k + 1]); b.T.Add(id[k]); } } return b;
    }

    static void Build(Person k, string dir) { Rest r; V[] m, bp, bn; double[][] bw; List<Bit> bits = Make(k, out r, out m, out bp, out bn, out bw); Groom(k, r, m, bp, bn, bw, bits, dir); Save(Path.Combine(dir, k.Name + ".bin"), bits, r, k); }
    // The body, dressed and posed: one surface for each material, skin first.
    static List<Bit> Make(Person k, out Rest r, out V[] m, out V[] bp, out V[] bn, out double[][] bw) {
        Load(); m = Shape(k); List<V[]> fits = new List<V[]>(); List<Cloth> cs = new List<Cloth>(); HashSet<int> hide = new HashSet<int>();
        foreach (string[] w in k.Wear) { Cloth c = Wear(w[0]); cs.Add(c); fits.Add(Fit(c, m)); foreach (int d in c.Del) hide.Add(d); }
        // Metres, facing +X. Height is measured barefoot.
        double lo = 1e9, hi = -1e9; for (int i = 0; i < 13380; i++) { lo = Math.Min(lo, m[i].y); hi = Math.Max(hi, m[i].y); } double sc = k.Height / (hi - lo); Func<V, V> cv = delegate (V p) { return new V(p.z * sc, (p.y - lo) * sc, -p.x * sc); };
        for (int i = 0; i < m.Length; i++) m[i] = cv(m[i]); double low = 0; foreach (V[] f in fits) for (int i = 0; i < f.Length; i++) { f[i] = cv(f[i]); low = Math.Min(low, f[i].y); }
        r = Pose(k, m, low); List<Bit> bits = new List<Bit>(); Settle(r, null, m, out bp, out bw);
        List<int[]> bf = new List<int[]>(); for (int i = 0; i < Body.F.Count; i++) if (Body.G[i] == "body") bf.Add(Body.F[i]); bn = Normals(bp, bf); double[][] bone = bw;
        // Under clothes only the head, neck, chest opening and hands survive.
        Func<int, bool> bare = delegate (int f) { if (Body.G[f] != "body") return false; double hidden = 0, limb = 0; foreach (int v in Body.F[f]) { if (hide.Contains(v)) hidden++; double[] g = bone[v]; limb += g[0] + g[1] * .6 + g[11] + g[12] + g[13] + g[14] + g[15] + g[16] + g[TOE] + g[TOE + 1] + g[5] + g[8] + g[6] * 1.0 + g[9] * 1.0; } int n = Body.F[f].Length; return hidden < n && limb / n < .5; };
        bits.Add(Cut(Body, bp, bn, bp, bw, SKIN, bare));
        for (int c = 0; c < cs.Count; c++) {
            V[] p; double[][] w; Settle(r, cs[c], fits[c], out p, out w); V[] n = Normals(p, cs[c].O.F);
            foreach (IGrouping<int, string[]> g in k.Wear[c].Skip(1).Select(delegate (string s) { return s.Split(':'); }).GroupBy(delegate (string[] s) { return int.Parse(s[1]); })) {
                HashSet<int> want = new HashSet<int>(); int from = 999; foreach (string[] s in g) { if (s[0].EndsWith("+")) from = int.Parse(s[0].TrimEnd('+')); else want.Add(int.Parse(s[0])); } int[] comp = cs[c].O.Comp;
                Bit bit = Cut(cs[c].O, p, n, p, w, g.Key, delegate (int f) { return want.Contains(comp[f]) || comp[f] >= from; }); bit.Mean = Bright(cs[c].Tex, bit); bit.Tex = cs[c].Tex; bits.Add(bit); }
        }
        if (k.Fine) foreach (Bit b in bits) if (b.Mat == SKIN || b.Mat == JACKET || b.Mat == TROUSER) { Round(b); if (b.Mat != SKIN && b.T.Count < 60000) Round(b); } else if (b.Mat == SHIRT) for (int i = 0; i < b.P.Count; i++) b.P[i] = b.P[i] - b.N[i] * (.007 * Smooth(.0, .14, r.J[3].y - b.P[i].y)); // tucked in, so the rounder jacket stays outside it
        Slim(k, r, bits); Finish(k, r, bits, bp, bw); return bits;
    }

    static Dictionary<string, System.Drawing.Bitmap> pics = new Dictionary<string, System.Drawing.Bitmap>();
    static double Bright(string path, Bit b) {
        if (!File.Exists(path)) return .2; System.Drawing.Bitmap m; if (!pics.TryGetValue(path, out m)) pics[path] = m = new System.Drawing.Bitmap(path); double s = 0; int n = 0; Func<int, double> lin = delegate (int c) { return Math.Pow(c / 255.0, 2.2); };
        for (int i = 0; i < b.UV.Count; i += 3) { System.Drawing.Color c = m.GetPixel((int)Cl(b.UV[i][0] * m.Width, 0, m.Width - 1), (int)Cl(b.UV[i][1] * m.Height, 0, m.Height - 1)); s += lin(c.R) * .3 + lin(c.G) * .6 + lin(c.B) * .1; n++; } return Math.Max(.002, s / Math.Max(1, n));
    }

    // Draws loose sleeves in toward the arm.
    static void Slim(Person k, Rest r, List<Bit> bits) {
        foreach (Bit b in bits) { if (b.Mat != JACKET) continue; for (int i = 0; i < b.P.Count; i++) { double[] w = b.W[i]; for (int s = 0; s < 2; s++) { double g = w[5 + s * 3] + w[6 + s * 3] + w[TWIST + s] + w[CLAV + s] * .35; if (g < .05) continue; V a = r.J[5 + s * 3], d = Unit(r.J[7 + s * 3] - a); double t = Math.Max(0, (b.P[i] - a).Dot(d)); V q = a + d * t; b.P[i] = q + (b.P[i] - q) * (1 - k.Slim * g); } } }
    }

    static void Finish(Person k, Rest r, List<Bit> bits, V[] bp, double[][] bw) {
        for (int i = 0; i < 6; i++) { r.J[TIEB + i] = new V(.1, r.J[3].y - .06 - i * .075, 0); double a = new double[] { .42, -.42, 1.57, -1.57, 2.72, -2.72 }[i]; r.J[TAIL + i * 2] = new V(Math.Cos(a) * .13, r.J[0].y + .02, Math.Sin(a) * .165); r.J[TAIL + i * 2 + 1] = r.J[TAIL + i * 2] - new V(0, .24, 0); }
        if (k.Extra == "tie") LongTie(r, bits); if (k.Extra == "coat") Coat(r, bits, bp, bw); if (k.Extra == "vest") Vest(r, bits);
        foreach (Bit b in bits) if (b.Mat == JACKET || b.Mat == BUTTON) Hem(b, r); foreach (Bit b in bits) Halve(b);
    }
    // Hands the skirt of a jacket or coat over to the six swinging panels.
    static void Hem(Bit b, Rest r) {
        double top = r.J[TAIL].y + .01; double[] az = { .42, 1.57, 2.72 };
        for (int i = 0; i < b.P.Count; i++) { V p = b.P[i]; double[] w = b.W[i]; if (w[7] + w[10] + w[GRIP] + w[GRIP + 1] + w[6] + w[9] + w[TWIST] + w[TWIST + 1] + w[5] + w[8] > .3) continue; double t = Smooth(top, top - .13, p.y); if (t <= 0) continue; for (int n = 0; n < BONES; n++) w[n] *= 1 - t;
            double a = Math.Atan2(Math.Abs(p.z) / .165, p.x / .13); int side = p.z >= 0 ? 0 : 1; double low = Smooth(r.J[TAIL + 1].y + .07, r.J[TAIL + 1].y - .07, p.y);
            for (int q = 0; q < 3; q++) { double s = q == 0 ? 1 - Smooth(az[0], az[1], a) : q == 1 ? Smooth(az[0], az[1], a) * (1 - Smooth(az[1], az[2], a)) : Smooth(az[1], az[2], a); int bone = TAIL + (q * 2 + side) * 2; w[bone] += t * s * (1 - low); w[bone + 1] += t * s * low; } }
    }

    // Where two bones share a vertex, the half-bend bone between them takes the shared part.
    static void Halve(Bit b) {
        int[,] pair = { { 5, 6, 0 }, { 8, 9, 1 }, { 11, 12, 2 }, { 14, 15, 3 }, { CLAV, 5, 4 }, { CLAV + 1, 8, 5 }, { 2, 5, 4 }, { 2, 8, 5 }, { 0, 11, 6 }, { 0, 14, 7 } };
        foreach (double[] w in b.W) for (int i = 0; i < pair.GetLength(0); i++) { double m = Math.Min(w[pair[i, 0]], w[pair[i, 1]]) * (i < 4 ? 1 : .8); w[pair[i, 0]] -= m; w[pair[i, 1]] -= m; w[HALF + pair[i, 2]] += m * 2; }
    }
    // Splits every triangle in four and rounds the new points out toward the curve the normals describe.
    static void Round(Bit b) {
        Dictionary<long, int> mid = new Dictionary<long, int>(); List<int> t = new List<int>(b.T.Count * 4);
        Func<int, int, int> half = delegate (int x, int y) { long key = x < y ? ((long)x << 32) | (uint)y : ((long)y << 32) | (uint)x; int v; if (mid.TryGetValue(key, out v)) return v; v = b.P.Count; mid[key] = v;
            V m = (b.P[x] + b.P[y]) * .5, a = m - b.N[x] * (m - b.P[x]).Dot(b.N[x]), c = m - b.N[y] * (m - b.P[y]).Dot(b.N[y]); double bend = b.N[x].Dot(b.N[y]); b.P.Add(m + ((a + c) * .5 - m) * (bend > .2 ? .8 : 0)); b.N.Add(Unit(b.N[x] + b.N[y])); b.R.Add((b.R[x] + b.R[y]) * .5);
            b.UV.Add(new double[] { (b.UV[x][0] + b.UV[y][0]) * .5, (b.UV[x][1] + b.UV[y][1]) * .5 }); double[] w = new double[BONES]; for (int i = 0; i < BONES; i++) w[i] = (b.W[x][i] + b.W[y][i]) * .5; b.W.Add(w); return v; };
        for (int i = 0; i < b.T.Count; i += 3) { int p = b.T[i], q = b.T[i + 1], r = b.T[i + 2], pq = half(p, q), qr = half(q, r), rp = half(r, p); t.AddRange(new int[] { p, pq, rp, pq, q, qr, rp, qr, r, pq, qr, rp }); } b.T = t;
    }

    static void Save(string path, List<Bit> bits, Rest r, Person k) {
        int tris = 0; bits = bits.Where(delegate (Bit b) { return b.T.Count > 0 && b.Mat != BROW; }).ToList(); // eyebrows are grown as hair
        using (BinaryWriter w = new BinaryWriter(File.Create(path))) {
            w.Write(-2); w.Write(bits.Count); w.Write(BONES); foreach (V j in r.J) { w.Write((float)j.x); w.Write((float)j.y); w.Write((float)j.z); }
            foreach (Bit b in bits) {
                tris += b.T.Count / 3; int n = b.P.Count; w.Write(b.Mat); w.Write((float)b.Mean); w.Write(n); w.Write(b.T.Count);
                foreach (V p in b.P) { w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); } foreach (V p in b.N) { w.Write((float)p.x); w.Write((float)p.y); w.Write((float)p.z); }
                V[] tx = new V[n], ty = new V[n]; for (int i = 0; i < b.T.Count; i += 3) { int a = b.T[i], c = b.T[i + 1], d = b.T[i + 2]; V e1 = b.P[c] - b.P[a], e2 = b.P[d] - b.P[a]; double u1 = b.UV[c][0] - b.UV[a][0], v1 = b.UV[c][1] - b.UV[a][1], u2 = b.UV[d][0] - b.UV[a][0], v2 = b.UV[d][1] - b.UV[a][1], det = u1 * v2 - u2 * v1; if (Math.Abs(det) < 1e-14) continue; V t = (e1 * v2 - e2 * v1) * (1 / det), q = (e2 * u1 - e1 * u2) * (1 / det); foreach (int o in new int[] { a, c, d }) { tx[o] = tx[o] + t; ty[o] = ty[o] + q; } }
                for (int i = 0; i < n; i++) { V N = b.N[i], t = tx[i] - N * N.Dot(tx[i]); t = t.Len() < 1e-9 ? Unit(N.Cross(new V(0, 1, .01))) : Unit(t); w.Write((float)t.x); w.Write((float)t.y); w.Write((float)t.z); w.Write(N.Cross(t).Dot(ty[i]) < 0 ? 1f : -1f); }
                foreach (double[] u in b.UV) { w.Write((float)u[0]); w.Write((float)u[1]); } foreach (V p in b.R) { w.Write((float)p.z); w.Write((float)p.y); }
                for (int i = 0; i < n; i++) { float[] q = b.Paint == null ? new float[] { 0, 0 } : b.Paint[i]; w.Write(q[0]); w.Write(q[1]); w.Write((float)(b.R[i].x + .5)); w.Write(1f); } // hair, beard, depth
                int[] bi = new int[n * 4]; float[] bw = new float[n * 4]; for (int i = 0; i < n; i++) { double[] g = (double[])b.W[i].Clone(); double sum = 0; for (int q = 0; q < 4; q++) { int best = 0; for (int x = 1; x < BONES; x++) if (g[x] > g[best]) best = x; bi[i * 4 + q] = best; bw[i * 4 + q] = (float)Math.Max(0, g[best]); sum += Math.Max(0, g[best]); g[best] = -1; } for (int q = 0; q < 4; q++) bw[i * 4 + q] = (float)(bw[i * 4 + q] / sum); }
                foreach (int i in bi) w.Write(i); foreach (float f in bw) w.Write(f); foreach (int t in b.T) w.Write(t);
            }
        }
        Console.WriteLine(k.Name + ": " + tris + " triangles, " + bits.Count + " parts, thigh " + r.Thigh.ToString("0.000") + " shin " + r.Shin.ToString("0.000") + " upper " + r.Upper.ToString("0.000") + " fore " + r.Fore.ToString("0.000") + " ankle " + r.J[13].y.ToString("0.000") + " hips " + r.J[0].y.ToString("0.000") + " spine " + r.J[1].y.ToString("0.000") + " chest " + r.J[2].y.ToString("0.000") + " neck " + r.J[3].x.ToString("0.000") + "," + r.J[3].y.ToString("0.000") + " head " + r.J[4].x.ToString("0.000") + "," + r.J[4].y.ToString("0.000") + " sh " + r.J[5].x.ToString("0.000") + "," + r.J[5].y.ToString("0.000") + "," + r.J[5].z.ToString("0.000") + " hipz " + r.J[11].z.ToString("0.000"));
    }
}
