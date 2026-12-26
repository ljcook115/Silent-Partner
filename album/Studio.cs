// The album's mixing desk: automation, channel strips, reverbs, echo, mastering and measurements.
// Compiled by make_album.ps1 together with tools/Synth.cs and tools/Meter.cs (C# 5, so no newer syntax).
using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Threading.Tasks;

public struct Note {
    public double At, Len, Pitch, Vel;   // beats, beats, MIDI note, 0 to 1
    public Note(double at, double len, double pitch, double vel) { At = at; Len = len; Pitch = pitch; Vel = vel; }
}

public class Buf { public double[] L, R; public Buf(int n) { L = new double[n]; R = new double[n]; } }

// Automation written as "bar value, bar value". Straight lines between points; two points on one bar make a jump.
public class Env {
    readonly double[] b, v; bool log;
    // For cutoffs: moves evenly by ear instead of evenly in Hz.
    public static Env Sweep(string s) { Env e = new Env(s); e.log = true; for (int i = 0; i < e.v.Length; i++) e.v[i] = Math.Log(e.v[i]); return e; }
    public Env(string s) {
        string[] p = s.Split(','); b = new double[p.Length]; v = new double[p.Length];
        for (int i = 0; i < p.Length; i++) { string[] t = p[i].Trim().Split(' '); b[i] = double.Parse(t[0], CultureInfo.InvariantCulture); v[i] = double.Parse(t[1], CultureInfo.InvariantCulture); }
    }
    public double At(double bar) { double x = Read(bar); return log ? Math.Exp(x) : x; }
    double Read(double bar) {
        if (bar < b[0]) return v[0];
        int i = 0; while (i < b.Length - 1 && b[i + 1] <= bar) i++;
        return i == b.Length - 1 ? v[i] : v[i] + (v[i + 1] - v[i]) * (bar - b[i]) / (b[i + 1] - b[i]);
    }
}

// Same filter as Filt in Synth.cs, but the cutoff is only worked out when it changes.
public class Svf {
    double a, b, g, k, h; public double Lp, Bp, Hp;
    public Svf() { Set(1000, .7); }
    public Svf(double fc, double q) { Set(fc, q); }
    public void Set(double fc, double q) { g = Math.Tan(Math.PI * Math.Max(10, Math.Min(fc, 19000)) / Song.SR); k = 1 / q; h = 1 / (1 + g * (g + k)); }
    public void Run(double x) { double v3 = x - b, v1 = h * (a + g * v3), v2 = b + g * v1; a = 2 * v1 - a; b = 2 * v2 - b; Lp = v2; Bp = v1; Hp = x - k * v1 - v2; }
}

// Tanh distortion without the harsh digital fold-back that plain Math.Tanh gives on bright sounds.
public class Sat {
    double x1, f1;
    static double F(double x) { double a = Math.Abs(x); return a + Math.Log(1 + Math.Exp(-2 * a)) - .6931471805599453; }
    public double Run(double x) { double f = F(x), d = x - x1, y = Math.Abs(d) < 1e-5 ? Math.Tanh((x + x1) * .5) : (f - f1) / d; x1 = x; f1 = f; return y; }
}

public class Strip {
    public string Eq = "H 30 0 0.7";
    public double Lufs = -24;            // loudness while it plays, before Gain
    public double Pan, Width = 1;        // -1 to 1; 0 mono, 1 as made, above 1 wider
    public double Hall, Room, Echo;      // sends
    public double Pump;                  // how far each kick pushes it down, 0 to 1
    public Env Gain;                     // dB over bars
    public bool Post;                    // skips the master filter, cuts and tape stop
}

public partial class Song {
    public const int SR = 44100;
    public static string Solo = "";
    public readonly double Bpm, Beat; public readonly int N, Bars, Per = 4;
    public double[] Pump;
    public double HallTime = 2.8, HallDamp = .35, EchoBeats = .75, EchoBack = .45;
    public Env MasterLow, MasterCut, Ride; // cutoff in Hz; hard mutes in dB; the loudness of each section in dB
    public double StopBar = -1, StopBeats = 0;
    public string MasterEq = "";
    readonly List<Action> jobs = new List<Action>();
    readonly Buf mix, hall, room, echo, post, postHall; readonly List<string> log = new List<string>();

    public Song(double bpm, int bars, double tail) {
        Bpm = bpm; Bars = bars; Beat = SR * 60 / bpm; N = (int)(Beat * Per * bars + tail * SR);
        Pump = new double[N]; for (int i = 0; i < N; i++) Pump[i] = 1;
        mix = new Buf(N); hall = new Buf(N); room = new Buf(N); echo = new Buf(N); post = new Buf(N); postHall = new Buf(N);
    }
    public int At(double beat) { return (int)Math.Round(beat * Beat); }
    public double Bar(int i) { return i / (Beat * Per); }
    public static double Hz(double midi) { return 440 * Math.Pow(2, (midi - 69) / 12); }
    public static double Db(double db) { return Math.Pow(10, db / 20); }

    // Everything with Pump set ducks out of the way of these kicks and swells back.
    public void Duck(List<Note> kicks) {
        foreach (Note k in kicks) { int o = At(k.At); for (int i = 0; i < Beat && o + i < N; i++) { double x = i / Beat; Pump[o + i] = Math.Min(1, 1 - k.Vel * (1 - Math.Pow(Math.Min(1, x * 1.75), 1.6))); } }
        double slope = 1 / (.004 * SR); for (int i = N - 2; i >= 0; i--) Pump[i] = Math.Min(Pump[i], Pump[i + 1] + slope);
    }

    // ------------------------------------------------------------ channel strips
    public void Add(string name, Strip s, Func<Buf> make) {
        if (Solo != "" && Array.IndexOf(Solo.Split(','), name) < 0) return;
        jobs.Add(delegate {
            Buf b = make(); Meter.Eq(b.L, s.Eq); Meter.Eq(b.R, s.Eq);
            double was = Loud(b.L, b.R); if (was < -90) { lock (log) log.Add(name + ": silent"); return; }
            double g = Db(s.Lufs - was), auto = 1, want = 1, pl = Math.Min(1, 1 - s.Pan), pr = Math.Min(1, 1 + s.Pan), top = 0; const double knee = .6, lid = .95;
            for (int i = 0; i < N; i++) {
                if (s.Gain != null && i % 32 == 0) { double d = s.Gain.At(Bar(i)); want = d <= -59 ? 0 : Db(d); if (i == 0) auto = want; }
                auto += (want - auto) * .004;
                double u = g * auto * (1 - s.Pump * (1 - Pump[i])), m = (b.L[i] + b.R[i]) * .5 * u, w = (b.L[i] - b.R[i]) * .5 * u * s.Width;
                double l = (m + w) * pl, r = (m - w) * pr, al = Math.Abs(l), ar = Math.Abs(r); top = Math.Max(top, Math.Max(al, ar));
                if (al > knee) l = Math.Sign(l) * (knee + (lid - knee) * Math.Tanh((al - knee) / (lid - knee)));
                if (ar > knee) r = Math.Sign(r) * (knee + (lid - knee) * Math.Tanh((ar - knee) / (lid - knee)));
                b.L[i] = l; b.R[i] = r;
            }
            lock (log) {
                log.Add(string.Format("  {0,-10} raised {1,6:0.0} dB to {2,6:0.0} LUFS, peak {3,5:0.0} dB", name, s.Lufs - was, s.Lufs, 20 * Math.Log10(top + 1e-9)));
                Buf dry = s.Post ? post : mix, wet = s.Post ? postHall : hall;
                for (int i = 0; i < N; i++) {
                    double l = b.L[i], r = b.R[i]; dry.L[i] += l; dry.R[i] += r; wet.L[i] += l * s.Hall; wet.R[i] += r * s.Hall;
                    room.L[i] += l * s.Room; room.R[i] += r * s.Room; echo.L[i] += l * s.Echo; echo.R[i] += r * s.Echo;
                }
            }
        });
    }

    // ------------------------------------------------------------------ effects
    // Eight delay lines feeding each other, slowly wandering so the tail never rings.
    public static Buf Reverb(double[] inL, double[] inR, double seconds, double damp, double size, double pre) {
        int n = inL.Length; Buf o = new Buf(n); int[] len = { 1117, 1327, 1559, 1801, 2053, 2311, 2591, 2887 }; double[][] d = new double[8][]; double[] g = new double[8], lp = new double[8], tap = new double[8]; int[] w = new int[8];
        for (int j = 0; j < 8; j++) { len[j] = (int)(len[j] * size); d[j] = new double[len[j] + 40]; g[j] = Math.Pow(10, -3.0 * len[j] / (seconds * SR)); }
        int[] ap = { 142, 107, 379, 277 }; double[][] al = new double[4][], ar = new double[4][]; int[] ai = new int[4]; for (int a = 0; a < 4; a++) { al[a] = new double[ap[a]]; ar[a] = new double[ap[a] + 13]; } int[] bi = new int[4];
        int pd = (int)(pre * SR);
        for (int i = 0; i < n; i++) {
            double l = i >= pd ? inL[i - pd] : 0, r = i >= pd ? inR[i - pd] : 0;
            for (int a = 0; a < 4; a++) {
                double[] q = al[a]; double z = q[ai[a]], v = l - z * .65; q[ai[a]] = v; l = z + v * .65; if (++ai[a] >= q.Length) ai[a] = 0;
                q = ar[a]; z = q[bi[a]]; v = r - z * .65; q[bi[a]] = v; r = z + v * .65; if (++bi[a] >= q.Length) bi[a] = 0;
            }
            double sum = 0;
            for (int j = 0; j < 8; j++) {
                double back = len[j] - 12 + 10 * Math.Sin(2 * Math.PI * (.11 + j * .047) * i / SR + j); int bk = (int)back; double fr = back - bk; int m = d[j].Length, p = w[j] - bk; if (p < 0) p += m; int p1 = p - 1; if (p1 < 0) p1 += m;
                double x = d[j][p] * (1 - fr) + d[j][p1] * fr; lp[j] += (x - lp[j]) * (1 - damp); tap[j] = lp[j] * g[j]; sum += tap[j];
            }
            for (int j = 0; j < 8; j++) { d[j][w[j]] = (j % 2 == 0 ? l : r) * .35 + tap[j] - sum * .25; if (++w[j] >= d[j].Length) w[j] = 0; }
            o.L[i] = tap[0] - tap[2] + tap[4] - tap[6] + (tap[1] - tap[5]) * .3; o.R[i] = tap[1] - tap[3] + tap[5] - tap[7] + (tap[2] - tap[6]) * .3;
        }
        return o;
    }
    Buf PingPong(Buf x, double beats, double back) {
        Buf o = new Buf(N); int d = At(beats); Svf l1 = new Svf(3200, .7), l2 = new Svf(3200, .7), h1 = new Svf(320, .7), h2 = new Svf(320, .7);
        for (int i = d; i < N; i++) { l1.Run(o.R[i - d] * back + (x.L[i - d] + x.R[i - d]) * .5); h1.Run(l1.Lp); l2.Run(o.L[i - d] * back * 1.0); h2.Run(l2.Lp); o.L[i] = h1.Hp; o.R[i] = h2.Hp; }
        return o;
    }
    // Three wandering copies per side: the string-machine shimmer.
    public static void Ensemble(Buf b, double depth, double wet) {
        double[][] ch = { b.L, b.R };
        for (int c = 0; c < 2; c++) {
            double[] x = ch[c], y = new double[x.Length];
            for (int i = 0; i < x.Length; i++) {
                double s = 0; for (int j = 0; j < 3; j++) {
                    double ph = j * 2.094 + c * 1.1, back = 350 + depth * SR * (Math.Sin(2 * Math.PI * .57 * i / SR + ph) + .18 * Math.Sin(2 * Math.PI * 5.3 * i / SR + ph)); int k = (int)back; double f = back - k;
                    if (i - k - 1 >= 0) s += x[i - k] * (1 - f) + x[i - k - 1] * f;
                }
                y[i] = x[i] * (1 - wet) + s * wet * .6;
            }
            Array.Copy(y, x, x.Length);
        }
    }

    // ------------------------------------------------------------ mixdown and master
    public double SkipBars;              // leave this much off the front of the finished file
    public void Render(string path, double lufs) {
        if (Solo != "") path = path.Replace(".wav", "_" + Solo.Replace(',', '_') + ".wav");
        Mixdown(); Master(lufs); Write(path); Report(path);
    }
    // One layer of game music. The song is written out twice over and the second time kept, so echoes and tails wrap round.
    // The last moment is blended into what came just before the start, which hides the seam in anything that never repeats exactly.
    // Tone and level come from Stem in tools/Synth.cs, the same for every track.
    public void Loop(string path, int from, int len, bool mono) {
        quiet = true; Mixdown(); int k = (int)(.03 * SR);
        foreach (double[] x in new double[][] { mix.L, mix.R }) for (int i = 0; i < k; i++) { double t = (i + 1.0) / k; x[from + len - k + i] = x[from + len - k + i] * (1 - t) + x[from - k + i] * t; }
        if (mono) for (int i = 0; i < N; i++) mix.L[i] = (mix.L[i] + mix.R[i]) * .5;
        Synth.Stem(path, mix.L, mono ? null : mix.R, from, len);
    }
    bool quiet;
    void Mixdown() {
        Parallel.ForEach(jobs, new ParallelOptions { MaxDegreeOfParallelism = 6 }, delegate (Action a) { a(); });
        log.Sort(); foreach (string s in log) if (!quiet || s.EndsWith("silent")) Console.WriteLine(s);
        Buf e = PingPong(echo, EchoBeats, EchoBack); for (int i = 0; i < N; i++) { hall.L[i] += e.L[i] * .3; hall.R[i] += e.R[i] * .3; }
        Buf h = null, ph = null, rm = null;
        Parallel.Invoke(delegate { h = Reverb(hall.L, hall.R, HallTime, HallDamp, 1.35, .024); }, delegate { ph = Reverb(postHall.L, postHall.R, HallTime * 1.3, HallDamp, 1.35, .024); }, delegate { rm = Reverb(room.L, room.R, .75, .3, .55, .006); });
        foreach (Buf b in new Buf[] { h, ph, rm }) { Meter.Eq(b.L, "H 220 0 0.7; h 7000 -3 0.7"); Meter.Eq(b.R, "H 220 0 0.7; h 7000 -3 0.7"); }
        for (int i = 0; i < N; i++) { double p = .35 + .65 * Pump[i]; mix.L[i] += h.L[i] * p + rm.L[i] + e.L[i] * p; mix.R[i] += h.R[i] * p + rm.R[i] + e.R[i] * p; }
        if (MasterLow != null) foreach (double[] x in new double[][] { mix.L, mix.R }) {
            Svf a = new Svf(), b = new Svf(); double fc = 0;
            for (int i = 0; i < N; i++) { if (i % 32 == 0) { fc = MasterLow.At(Bar(i)); a.Set(fc, .8); b.Set(fc, .6); } a.Run(x[i]); b.Run(a.Lp); double t = Math.Min(1, Math.Max(0, (fc - 14000) / 4000)); x[i] = b.Lp * (1 - t) + x[i] * t; }
        }
        if (MasterCut != null) { double g = 1, w = 1; for (int i = 0; i < N; i++) { if (i % 32 == 0) { double d = MasterCut.At(Bar(i)); w = d <= -59 ? 0 : Db(d); } g += (w - g) * (w > g ? .05 : .004); mix.L[i] *= g; mix.R[i] *= g; } }
        if (Ride != null) for (int i = 0; i < N; i++) { double g = Db(Ride.At(Bar(i))); mix.L[i] *= g; mix.R[i] *= g; }
        if (StopBar >= 0) TapeStop();
        for (int i = 0; i < N; i++) { mix.L[i] += post.L[i] + ph.L[i]; mix.R[i] += post.R[i] + ph.R[i]; }
        string eq = "H 27 0 0.7" + (MasterEq == "" ? "" : "; " + MasterEq); Meter.Eq(mix.L, eq); Meter.Eq(mix.R, eq);
    }
    // The whole mix slows to a halt like a tape being stopped by hand.
    void TapeStop() {
        int o = At(StopBar * Per), len = At(StopBeats);
        foreach (double[] x in new double[][] { mix.L, mix.R }) {
            double[] s = new double[len + 8]; Array.Copy(x, o, s, 0, Math.Min(s.Length, N - o)); double p = 0;
            for (int i = o; i < N; i++) { double t = (i - o) / (double)len; if (t >= 1) { x[i] = 0; continue; } int k = (int)p; double f = p - k; x[i] = (s[k] * (1 - f) + s[k + 1] * f) * Math.Min(1, (1 - t) * 6); p += Math.Pow(1 - t, 1.4); }
        }
    }
    void Master(double lufs) {
        double[] L = (double[])mix.L.Clone(), R = (double[])mix.R.Clone(); double g = Db(lufs - Loud(L, R));
        for (int pass = 0; pass < 5; pass++) {
            Array.Copy(L, mix.L, N); Array.Copy(R, mix.R, N); Glue(g); Limit(Db(-1.7)); g *= Db(lufs - Loud(mix.L, mix.R));
        }
        for (int i = 0; i < SR * .5; i++) { double f = i / (SR * .5); mix.L[N - 1 - i] *= f; mix.R[N - 1 - i] *= f; }
    }
    // Gentle bus compressor that ignores the sub, then rounded peaks.
    void Glue(double gain) {
        Svf hp = new Svf(120, .7); Sat a = new Sat(), b = new Sat(); double env = 0, at = 1 - Math.Exp(-1 / (.02 * SR)), rel = 1 - Math.Exp(-1 / (.18 * SR));
        for (int i = 0; i < N; i++) {
            double l = mix.L[i] * gain, r = mix.R[i] * gain; hp.Run((l + r) * .5); double e = hp.Hp * hp.Hp; env += (e - env) * (e > env ? at : rel);
            double db = 10 * Math.Log10(env + 1e-12), over = db + 17, cut = over > 0 ? Db(-over * .33) : 1;
            l *= cut; r *= cut; mix.L[i] = a.Run(l * .8) / .8; mix.R[i] = b.Run(r * .8) / .8;
        }
    }
    void Limit(double lid) {
        int look = (int)(.003 * SR); double[] g = new double[N], m = new double[N]; double[][] ch = { mix.L, mix.R };
        for (int i = 0; i < N; i++) {
            double p = 0; foreach (double[] x in ch) { p = Math.Max(p, Math.Abs(x[i])); if (i > 0 && i < N - 2) p = Math.Max(p, Math.Abs((-x[i - 1] + 9 * x[i] + 9 * x[i + 1] - x[i + 2]) / 16)); }
            g[i] = p > lid ? lid / p : 1;
        }
        LinkedList<int> q = new LinkedList<int>(); int add = 0;
        for (int i = 0; i < N; i++) { for (; add < N && add <= i + look; add++) { while (q.Count > 0 && g[q.Last.Value] >= g[add]) q.RemoveLast(); q.AddLast(add); } while (q.First.Value < i) q.RemoveFirst(); m[i] = g[q.First.Value]; }
        double rel = 1 - Math.Exp(-1 / (.09 * SR)), cur = 1; for (int i = 0; i < N; i++) { cur = m[i] < cur ? m[i] : cur + (m[i] - cur) * rel; m[i] = cur; }
        double sum = look + 1; for (int i = 0; i < N; i++) { sum += m[i] - (i > look ? m[i - look - 1] : 1); double k = sum / (look + 1); mix.L[i] *= k; mix.R[i] *= k; }
    }
    void Write(string path) {
        Directory.CreateDirectory(Path.GetDirectoryName(path)); Random d = new Random(5);
        using (BinaryWriter w = new BinaryWriter(new BufferedStream(File.Create(path), 1 << 20))) {
            int skip = At(SkipBars * Per), bytes = (N - skip) * 4; w.Write(new char[] { 'R', 'I', 'F', 'F' }); w.Write(36 + bytes); w.Write(new char[] { 'W', 'A', 'V', 'E', 'f', 'm', 't', ' ' });
            w.Write(16); w.Write((short)1); w.Write((short)2); w.Write(SR); w.Write(SR * 4); w.Write((short)4); w.Write((short)16); w.Write(new char[] { 'd', 'a', 't', 'a' }); w.Write(bytes);
            for (int i = skip; i < N; i++) foreach (double v in new double[] { mix.L[i], mix.R[i] }) w.Write((short)Math.Max(-32767, Math.Min(32767, Math.Round(v * 32767 + d.NextDouble() - d.NextDouble()))));
        }
    }

    // ------------------------------------------------------------ measurements
    // Loudness as broadcasters measure it: 400 ms blocks, quiet ones left out.
    public static double Loud(double[] l, double[] r) { return Loud(l, r, 0, l.Length); }
    public static double Loud(double[] l, double[] r, int from, int to) {
        int hop = SR / 10, blocks = (to - from) / hop; if (blocks < 4) return -99; double[] e = new double[blocks];
        foreach (double[] x in new double[][] { l, r }) {
            Biquad a = Biquad.Make('h', 1681.97, 3.99984, .70718), b = Biquad.Make('H', 38.1355, 0, .50033);
            for (int i = from; i < from + blocks * hop; i++) { double y = b.Run(a.Run(x[i])); e[(i - from) / hop] += y * y / hop; }
        }
        double[] w = new double[blocks - 3]; for (int i = 0; i < w.Length; i++) w[i] = (e[i] + e[i + 1] + e[i + 2] + e[i + 3]) / 4;
        double gate = Math.Pow(10, (-70 + .691) / 10), s = 0; int c = 0; foreach (double v in w) if (v > gate) { s += v; c++; } if (c == 0) return -99;
        gate = s / c * .1; s = 0; c = 0; foreach (double v in w) if (v > gate) { s += v; c++; } return -.691 + 10 * Math.Log10(s / c);
    }
    static double[] Cut(double[] x, int a, int b) { double[] y = new double[b - a]; Array.Copy(x, a, y, 0, y.Length); return y; }
    void Report(string path) {
        Console.WriteLine("{0}  {1}:{2:00}  {3:0.0} LUFS  peak {4:0.0} dB", Path.GetFileName(path), N / SR / 60, N / SR % 60, Loud(mix.L, mix.R), 20 * Math.Log10(Meter.Peak(mix.L, mix.R)));
        Console.WriteLine("  bars      time    LUFS   crest  width |  <60  150  500   2k   6k  >6k");
        for (int b = 0; b < Bars; b += 8) {
            int o = At(b * Per), e = Math.Min(N, At((b + 8) * Per)); if (e - o < SR) continue; double[] l = Cut(mix.L, o, e), r = Cut(mix.R, o, e), m = new double[e - o]; double pk = 0, ms = 1e-12, ss = 1e-12;
            for (int i = 0; i < m.Length; i++) { m[i] = (l[i] + r[i]) * .5; double s = (l[i] - r[i]) * .5; ms += m[i] * m[i]; ss += s * s; pk = Math.Max(pk, Math.Max(Math.Abs(l[i]), Math.Abs(r[i]))); }
            double[] f = Meter.Bands(m); double rms = 10 * Math.Log10((ms + ss) / m.Length);
            Console.WriteLine("  {0,3}-{1,-3}  {2}:{3:00}  {4,6:0.0}  {5,5:0.0}  {6,5:0} | {7,4:0} {8,4:0} {9,4:0} {10,4:0} {11,4:0} {12,4:0}", b, Math.Min(Bars, b + 8), o / SR / 60, o / SR % 60, Loud(l, r), 20 * Math.Log10(pk + 1e-9) - rms, 10 * Math.Log10(ss / ms), f[0], f[1], f[2], f[3], f[4], f[5]);
        }
    }
}
