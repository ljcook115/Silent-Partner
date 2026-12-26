// Offline synthesiser for the whole soundtrack and every sound effect.
// Run through tools/make_audio.ps1. Music is rendered as six loopable stems per track,
// all the same length, so the game can fade layers in and out in perfect sync.
using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;

public class Track {
    public string Name; public double Bpm; public int Root;      // Root = MIDI note of the bass
    public int[] Bass, BassAlt, Arp, Acid; public int[][] Chords; public int[] Stab;
}

public class Filt { // state-variable filter
    double a, b;
    public double Lp, Bp, Hp;
    public void Run(double x, double fc, double q) {
        double g = Math.Tan(Math.PI * Math.Min(fc, 18000) / Synth.SR), k = 1 / q;
        double h = 1 / (1 + g * (g + k));
        double v3 = x - b, v1 = h * (a + g * v3), v2 = b + g * v1;
        a = 2 * v1 - a; b = 2 * v2 - b;
        Lp = v2; Bp = v1; Hp = x - k * v1 - v2;
    }
}

public class Saw {
    double p;
    public Saw(double start) { p = start; }
    public double Next(double f) {
        double dt = f / Synth.SR; p += dt; if (p >= 1) p -= 1;
        double v = 2 * p - 1, t;
        if (p < dt) { t = p / dt; v -= t + t - t * t - 1; }
        else if (p > 1 - dt) { t = (p - 1) / dt; v -= t * t + t + t + 1; }
        return v;
    }
}

public static class Synth {
    public const int SR = 44100;
    const int STEPS = 128; // 8 bars of 16ths
    static double Hz(double midi) { return 440 * Math.Pow(2, (midi - 69) / 12); }

    // ------------------------------------------------------------ helpers
    static double[] Reverb(double[] x, double size, double damp, int seed) {
        int[] combs = { 1557, 1617, 1491, 1422, 1277, 1356 }, alls = { 225, 556, 441 };
        double[] y = new double[x.Length];
        for (int c = 0; c < combs.Length; c++) {
            double[] buf = new double[combs[c] + seed * 23]; int i = 0; double lp = 0;
            for (int n = 0; n < x.Length; n++) {
                double o = buf[i]; lp = o * (1 - damp) + lp * damp;
                buf[i] = x[n] + lp * size; y[n] += o / combs.Length;
                if (++i >= buf.Length) i = 0;
            }
        }
        for (int a = 0; a < alls.Length; a++) {
            double[] buf = new double[alls[a] + seed * 11]; int i = 0;
            for (int n = 0; n < x.Length; n++) {
                double o = buf[i], v = y[n] + o * 0.5;
                buf[i] = v; y[n] = o - v * 0.5;
                if (++i >= buf.Length) i = 0;
            }
        }
        return y;
    }

    // Every sound is shaped by its equaliser bands, then set to a target loudness (LUFS) instead of a peak.
    // Peaks that would go over are rounded off, which also adds weight.
    static double[] Slice(double[] x, int from, int len) { double[] y = new double[len]; Array.Copy(x, from, y, 0, len); return y; }
    static void Level(string path, double[] l, double[] r, int from, int len, string eq, double lufs, bool music) {
        Meter.Eq(l, eq); if (r != null) Meter.Eq(r, eq); l = Slice(l, from, len); if (r != null) r = Slice(r, from, len);
        double[][] ch = { l, r == null ? l : r }; const double knee = .60, top = .93;
        for (int pass = 0; pass < 6; pass++) {
            double g = Math.Pow(10, Math.Min(18, lufs - Meter.Lufs(music, ch)) / 20);
            foreach (double[] x in r == null ? new double[][] { l } : ch) for (int i = 0; i < len; i++) { double v = x[i] * g, a = Math.Abs(v); x[i] = a <= knee ? v : Math.Sign(v) * (knee + (top - knee) * Math.Tanh((a - knee) / (top - knee))); }
        }
        Write(path, l, r, 0, len, Meter.Peak(ch));
    }
    static void Stem(string path, double[] l, double[] r, int from, int len) {
        string s = path.Substring(path.LastIndexOf('_') + 1).Replace(".wav", "");
        switch (s) {
            // The kick owns 50 Hz and the bass 80-150, so they stop fighting. Everything else stays out of the low end
            // and leaves a little room around 3 kHz, where shots and footsteps speak.
            case "kick": Level(path, l, r, from, len, "H 32 0 0.7; l 52 -3 0.7; p 105 2 1.0; p 320 -3 1.0; h 2500 4 0.7", -18, true); break;
            case "bass": Level(path, l, r, from, len, "H 40 0 0.7; p 52 -4 1.0; p 130 2.5 0.8; p 330 -2.5 1.0; h 1200 5 0.7", -20, true); break;
            case "tops": Level(path, l, r, from, len, "H 3000 0 0.7; p 8500 -2 1.0", -28, true); break;
            case "clap": Level(path, l, r, from, len, "H 170 0 0.7; p 450 -2 1.0; p 3000 -1.5 1.0; h 6000 1 0.7", -25, true); break;
            case "dark": Level(path, l, r, from, len, "H 110 0 0.7; p 300 -3 0.9; h 2500 4 0.7", -24, true); break;
            default: Level(path, l, r, from, len, "H 140 0 0.7; p 350 -2.5 0.9; p 3000 -2 1.2; h 5000 3 0.7", -23, true); break;
        }
    }

    static void Write(string path, double[] l, double[] r, int from, int len, double peak) {
        double m = 1e-9;
        for (int i = from; i < from + len; i++) { m = Math.Max(m, Math.Abs(l[i])); if (r != null) m = Math.Max(m, Math.Abs(r[i])); }
        double g = peak / m; int ch = r == null ? 1 : 2;
        using (BinaryWriter w = new BinaryWriter(File.Create(path))) {
            int bytes = len * ch * 2;
            w.Write(new char[] { 'R', 'I', 'F', 'F' }); w.Write(36 + bytes); w.Write(new char[] { 'W', 'A', 'V', 'E', 'f', 'm', 't', ' ' });
            w.Write(16); w.Write((short)1); w.Write((short)ch); w.Write(SR); w.Write(SR * ch * 2); w.Write((short)(ch * 2)); w.Write((short)16);
            w.Write(new char[] { 'd', 'a', 't', 'a' }); w.Write(bytes);
            for (int i = from; i < from + len; i++) { w.Write((short)(l[i] * g * 32767)); if (r != null) w.Write((short)(r[i] * g * 32767)); }
        }
    }

    // ------------------------------------------------------------- music
    // Everything is rendered twice through and the second pass kept, so tails wrap seamlessly.
    public static void Music(string dir, Track t) {
        double step = SR * 60.0 / t.Bpm / 4;
        int N = (int)Math.Round(step * STEPS), M = N * 2;
        Func<int, int> at = delegate (int s) { return (int)Math.Round(s * step); };
        double[] pump = new double[M];
        double beat = step * 4;
        for (int i = 0; i < M; i++) { double x = (i % beat) / beat; pump[i] = Math.Pow(Math.Min(1, x * 1.75), 1.6); }
        Directory.CreateDirectory(dir);
        string pre = Path.Combine(dir, t.Name + "_");
        Parallel.Invoke(
            delegate { // ---- kick + rumble
                double[] k = new double[M]; Random rnd = new Random(1);
                for (int s = 0; s < STEPS * 2; s++) {
                    int q = s % STEPS; bool hit = q % 4 == 0;
                    if (q == 124) hit = false; if (q == 122 || q == 126) hit = true;
                    if (!hit) continue;
                    double ph = 0; int o = at(s);
                    for (int i = 0; i < SR * 0.36 && o + i < M; i++) {
                        double tt = i / (double)SR;
                        ph += (47 + 170 * Math.Exp(-tt * 34) + 1100 * Math.Exp(-tt * 260)) / SR;
                        double amp = Math.Exp(-tt * 5.2) * Math.Min(1, (0.36 - tt) * 22);
                        k[o + i] += Math.Tanh(Math.Sin(ph * 2 * Math.PI) * 3.1 * amp) + (rnd.NextDouble() * 2 - 1) * 0.35 * Math.Exp(-tt * 420);
                    }
                }
                double[] send = new double[M]; for (int i = 0; i < M; i++) send[i] = k[i] * 0.5;
                double[] rv = Reverb(send, 0.86, 0.5, 1); Filt lp = new Filt(), hp = new Filt();
                double[] y = new double[M];
                for (int i = 0; i < M; i++) {
                    lp.Run(rv[i], 125, 0.9); hp.Run(lp.Lp, 34, 0.7);
                    y[i] = Math.Tanh(k[i] * 1.15 + Math.Tanh(hp.Hp * 3.2) * 0.42 * pump[i]);
                }
                Stem(pre + "kick.wav", y, null, N, N);
            },
            delegate { // ---- rolling bass
                double[] y = new double[M]; Saw a = new Saw(0), b = new Saw(.37), c = new Saw(.71); Filt f = new Filt(), hp = new Filt();
                double ph = 0, fr = Hz(t.Root); double env = 0, cut = 0, gate = 0;
                for (int s = 0; s < STEPS * 2; s++) {
                    int bar = (s / 16) % 8; int[] pat = bar % 4 == 3 ? t.BassAlt : t.Bass; int note = pat[s % 16];
                    int o = at(s), e = Math.Min(M, at(s + 1));
                    if (note > -90) { env = 1; cut = (s % 4 == 2 ? 1.0 : 0.62) * (0.75 + 0.25 * Math.Sin(s * Math.PI * 2 / 64)); }
                    double target = note > -90 ? Hz(t.Root + note) : fr;
                    for (int i = o; i < e; i++) {
                        double tt = (i - o) / (double)SR;
                        fr += (target - fr) * 0.006;
                        double want = note > -90 && tt < step / SR * 0.8 ? 1 : 0; gate += (want - gate) * 0.006;
                        env *= 0.99972;
                        ph += fr / SR;
                        double x = a.Next(fr) * 0.5 + b.Next(fr * 1.007) * 0.4 + c.Next(fr * 2 * 0.996) * 0.28;
                        f.Run(Math.Tanh(x * 1.6), 95 + 1500 * cut * env * env, 1.7);
                        double v = Math.Tanh((f.Lp * 1.5 + Math.Sin(ph * 2 * Math.PI) * 0.75) * 1.7) * gate;
                        hp.Run(v, 32, 0.7);
                        y[i] = hp.Hp * pump[i];
                    }
                }
                Stem(pre + "bass.wav", y, null, N, N);
            },
            delegate { // ---- hats + ride
                double[] l = new double[M], r = new double[M]; Random rnd = new Random(3);
                for (int s = 0; s < STEPS * 2; s++) {
                    int q = s % 16; bool open = q % 4 == 2;
                    double vol = open ? 0.9 : (q % 4 == 0 ? 0.2 : 0.34 + 0.14 * Math.Sin(s * 1.7)), dec = open ? 26 : 95;
                    Filt h = new Filt(), h2 = new Filt(); double pan = open ? 0 : ((s % 3) - 1) * 0.35; int o = at(s) + (q % 2 == 1 ? (int)(step * 0.05) : 0);
                    double[] ph = new double[4], fq = { 5231, 6873, 8017, 9431 };
                    for (int i = 0; i < SR * 0.2 && o + i < M; i++) {
                        double tt = i / (double)SR, met = 0;
                        for (int j = 0; j < 4; j++) { ph[j] += fq[j] / SR; met += (ph[j] % 1) < 0.5 ? 0.25 : -0.25; }
                        h.Run((rnd.NextDouble() * 2 - 1) * 0.75 + met * 0.6, 7600, 0.8); h2.Run(h.Hp, 6000, 0.7);
                        double v = h2.Hp * vol * Math.Exp(-tt * dec) * Math.Min(1, i / 20.0);
                        l[o + i] += v * (1 - pan); r[o + i] += v * (1 + pan);
                    }
                }
                Stem(pre + "tops.wav", l, r, N, N);
            },
            delegate { // ---- clap, tom, end-of-phrase snare roll
                double[] d = new double[M]; Random rnd = new Random(4);
                for (int s = 0; s < STEPS * 2; s++) {
                    int q = s % STEPS; double vol = q % 8 == 4 ? 1 : 0;
                    if (q >= 116) vol = Math.Max(vol, 0.18 + (q - 116) / 12.0 * 0.6);
                    if (vol > 0) {
                        Filt bp = new Filt(); int o = at(s);
                        for (int i = 0; i < SR * 0.22 && o + i < M; i++) {
                            double tt = i / (double)SR, e = 0;
                            for (int j = 0; j < 4; j++) { double u = tt - j * 0.011; if (u >= 0) e = Math.Max(e, Math.Exp(-u * (j == 3 ? 24 : 160))); }
                            bp.Run(rnd.NextDouble() * 2 - 1, 1500, 0.9); d[o + i] += Math.Tanh((bp.Bp * 1.6 + bp.Hp * 0.3) * 1.7) * e * vol;
                        }
                    }
                    if (q % 16 == 7 || q % 16 == 14 || q % 32 == 27) { // rubbery tom
                        double ph = 0; int o = at(s);
                        for (int i = 0; i < SR * 0.18 && o + i < M; i++) { double tt = i / (double)SR; ph += (110 + 90 * Math.Exp(-tt * 40) + (q % 16 == 14 ? 40 : 0)) / SR; d[o + i] += Math.Sin(ph * 2 * Math.PI) * Math.Exp(-tt * 22) * 0.5; }
                    }
                }
                double[] a = Reverb(d, 0.78, 0.35, 0), b = Reverb(d, 0.78, 0.35, 2); double[] l = new double[M], r = new double[M];
                for (int i = 0; i < M; i++) { l[i] = d[i] + a[i] * 0.5; r[i] = d[i] + b[i] * 0.5; }
                Stem(pre + "clap.wav", l, r, N, N);
            },
            delegate { // ---- stealth layer: dark plucks + drone
                double[] d = new double[M], pad = new double[M]; Filt f = new Filt(); Saw a = new Saw(0), b = new Saw(.5);
                double env = 0, fr = 200;
                for (int s = 0; s < STEPS * 2; s++) {
                    int n = t.Arp[s % t.Arp.Length]; int o = at(s), e = Math.Min(M, at(s + 1));
                    if (n > -90) { env = 1; fr = Hz(t.Root + 24 + n); }
                    double sweep = 380 + 520 * (0.5 - 0.5 * Math.Cos(s * Math.PI * 2 / STEPS));
                    for (int i = o; i < e; i++) { env *= 0.99968; f.Run((a.Next(fr) + b.Next(fr * 1.004)) * 0.4, 160 + sweep * 2.4 * env, 2.6); d[i] = f.Lp * env; }
                }
                Saw[] v = new Saw[6]; for (int j = 0; j < 6; j++) v[j] = new Saw(j * 0.17); int[] iv = { 12, 12, 19, 19, 24, 27 }; Filt pf = new Filt();
                for (int i = 0; i < M; i++) {
                    double x = 0; for (int j = 0; j < 6; j++) x += v[j].Next(Hz(t.Root + iv[j]) * (1 + (j % 2 == 0 ? 0.003 : -0.003)));
                    pf.Run(x / 6, 330 + 210 * Math.Sin(2 * Math.PI * 2 * i / N), 1.1); pad[i] = pf.Lp * 0.75 * (0.35 + 0.65 * pump[i]);
                }
                int dl = (int)(step * 3); double[] l = new double[M], r = new double[M], tapL = new double[M], tapR = new double[M];
                for (int i = 0; i < M; i++) { tapL[i] = d[i] + (i >= dl ? tapR[i - dl] * 0.52 : 0); tapR[i] = i >= dl ? tapL[i - dl] * 0.52 : 0; }
                double[] ra = Reverb(d, 0.88, 0.4, 0), rb = Reverb(d, 0.88, 0.4, 2);
                for (int i = 0; i < M; i++) { l[i] = tapL[i] + ra[i] * 0.45 + pad[i]; r[i] = tapR[i] + d[i] * 0.4 + rb[i] * 0.45 + pad[i]; }
                Stem(pre + "dark.wav", l, r, N, N);
            },
            delegate { // ---- combat layer: acid line + distorted chord stabs
                double[] ac = new double[M], st = new double[M]; Saw a = new Saw(0); Filt f = new Filt(), f2 = new Filt();
                double fr = 100, env = 0, gate = 0;
                for (int s = 0; s < STEPS * 2; s++) {
                    int n = t.Acid[s % t.Acid.Length]; int o = at(s), e = Math.Min(M, at(s + 1)); bool acc = s % 16 == 3 || s % 16 == 6 || s % 16 == 11 || s % 16 == 14;
                    if (n > -90) env = acc ? 1.35 : 0.8;
                    double tgt = n > -90 ? Hz(t.Root + 12 + n) : fr, open = 0.35 + 0.65 * (0.5 - 0.5 * Math.Cos((s % STEPS) * Math.PI * 2 / STEPS));
                    for (int i = o; i < e; i++) {
                        fr += (tgt - fr) * (acc ? 0.0009 : 0.01); env *= 0.99976; gate += ((n > -90 ? 1 : 0) - gate) * 0.004;
                        double x = a.Next(fr); double fc = 180 + 3400 * open * env * env;
                        f.Run(x, fc, 7.5); f2.Run(Math.Tanh(f.Lp * 1.3), fc * 1.5, 1.2);
                        ac[i] = Math.Tanh(f2.Lp * 3.4) * gate * (0.45 + 0.55 * pump[i]);
                    }
                }
                for (int s = 0; s < STEPS * 2; s++) {
                    if (Array.IndexOf(t.Stab, s % 16) < 0) continue;
                    int[] ch = t.Chords[(s / 32) % t.Chords.Length]; Saw[] v = new Saw[ch.Length * 3]; for (int j = 0; j < v.Length; j++) v[j] = new Saw((j * 0.377) % 1);
                    Filt g = new Filt(); int o = at(s);
                    for (int i = 0; i < SR * 0.26 && o + i < M; i++) {
                        double tt = i / (double)SR, x = 0; for (int j = 0; j < v.Length; j++) x += v[j].Next(Hz(t.Root + 24 + ch[j / 3]) * (1 + ((j % 3) - 1) * 0.008));
                        g.Run(Math.Tanh(x * 0.5), 500 + 5200 * Math.Exp(-tt * 13), 1.5); st[o + i] += Math.Tanh(g.Lp * 2.0) * Math.Exp(-tt * 8) * Math.Min(1, i / 60.0) * Math.Min(1, (0.26 - tt) * 40);
                    }
                }
                double[] mix = new double[M]; for (int i = 0; i < M; i++) mix[i] = st[i] + ac[i] * 0.15;
                double[] ra = Reverb(mix, 0.82, 0.3, 0), rb = Reverb(mix, 0.82, 0.3, 2), l = new double[M], r = new double[M]; int hs = (int)(SR * 0.011);
                for (int i = 0; i < M; i++) { l[i] = ac[i] * 0.62 + st[i] * 0.7 + ra[i] * 0.4; r[i] = ac[i] * 0.62 + (i >= hs ? st[i - hs] : 0) * 0.7 + rb[i] * 0.4; }
                Stem(pre + "lead.wav", l, r, N, N);
            });
    }

    // ----------------------------------------------------- sound effects
    delegate double Voice(double t, Random r);
    static void Fx(string dir, string name, double len, double lufs, double room, Voice v) { Fx(dir, name, len, lufs, room, "H 45 0 0.7", v); }
    static void Fx(string dir, string name, double len, double lufs, double room, string eq, Voice v) {
        int n = (int)(SR * (len + (room > 0 ? 0.7 : 0))); double[] x = new double[n]; Random r = new Random(name.GetHashCode());
        for (int i = 0; i < Math.Min(n, SR * len); i++) x[i] = v(i / (double)SR, r) * Math.Min(1, (len - i / (double)SR) * 200);
        if (room > 0) { double[] w = Reverb(x, 0.8, 0.45, 0); for (int i = 0; i < n; i++) x[i] += w[i] * room; for (int i = 0; i < 4000; i++) x[n - 1 - i] *= i / 4000.0; }
        Level(Path.Combine(dir, name + ".wav"), x, null, 0, n, eq, lufs, false);
    }
    static double E(double t, double at, double k) { return t < at ? 0 : Math.Exp(-(t - at) * k); }
    static double S(double f, double t) { return Math.Sin(2 * Math.PI * f * t); }
    static double Nz(Random r) { return r.NextDouble() * 2 - 1; }
    static Voice Noise(double fc, double q, int mode, double at, double k, double drive) {
        Filt f = new Filt(); return delegate (double t, Random r) { f.Run(Nz(r), fc, q); double y = mode == 0 ? f.Lp : mode == 1 ? f.Bp : f.Hp; return Math.Tanh(y * drive) * E(t, at, k); };
    }
    static Voice Mix(params Voice[] vs) { return delegate (double t, Random r) { double s = 0; foreach (Voice v in vs) s += v(t, r); return s; }; }
    static Voice Tone(double f, double at, double k, double vol) { return delegate (double t, Random r) { return t < at ? 0 : S(f, t - at) * E(t, at, k) * vol * Math.Min(1, (t - at) * 900); }; }
    static Voice Drop(double hi, double lo, double rate, double k, double vol) {
        double p = 0; return delegate (double t, Random r) { p += (lo + (hi - lo) * Math.Exp(-t * rate)) / SR; return Math.Tanh(Math.Sin(2 * Math.PI * p) * 2) * Math.Exp(-t * k) * vol; };
    }

    // One syllable of nobody in particular: a buzzing throat through three mouth resonances, with a puff of breath
    // in front. Strung together they sound like somebody talking in the next room.
    static Voice Talk(double f0, double[] f, double len, double grit, double puff) {
        Saw throat = new Saw(0); Filt a = new Filt(), b = new Filt(), c = new Filt(), d = new Filt();
        return delegate (double t, Random r) {
            double env = Math.Min(1, t / .014) * Math.Exp(-Math.Pow(Math.Max(0, t - len * .5) / (len * .26), 2)), glide = Smooth01(t / (len * .8));
            double x = throat.Next(f0 * (1 + .13 * Math.Exp(-t * 16) - .10 * t / len + .010 * Math.Sin(t * 170) + grit * .10 * Nz(r))) + Nz(r) * (.05 + grit * .35);
            a.Run(x, f[0] * (1 - .16 * glide), 6); b.Run(x, f[1] * (1 + .10 * glide), 9); c.Run(x, f[2], 10); d.Run(Nz(r), 3400, 1.2);
            return Math.Tanh((a.Bp + b.Bp * .60 + c.Bp * .30) * .8) * env + d.Bp * puff * Math.Exp(-t * 75);
        };
    }
    static double Smooth01(double x) { x = Math.Max(0, Math.Min(1, x)); return x * x * (3 - 2 * x); }
    // guard, low (heavies), cool (elites), posh (executives), wire (the voice on the lift phone)
    static void Voices(string dir) {
        double[][] mouth = { new double[] { 710, 1100, 2450 }, new double[] { 540, 860, 2400 }, new double[] { 520, 1780, 2500 }, new double[] { 320, 2150, 2900 }, new double[] { 340, 920, 2250 }, new double[] { 620, 1500, 2500 } };
        double[] len = { .15, .13, .12, .10, .13, .11 }, puff = { .5, .9, .3, 1.1, .6, .8 }, up = { 1, .94, 1.06, 1.10, .92, 1.02 };
        for (int i = 0; i < 6; i++) {
            Fx(dir, "say_guard_" + (i + 1), len[i] + .05, -25, .16, "H 150 0 0.7; p 2600 2 0.9", Talk(124 * up[i], mouth[i], len[i], .16, puff[i] * .5));
            Fx(dir, "say_low_" + (i + 1), len[i] * 1.35 + .05, -24, .16, "H 80 0 0.7; h 3500 -4 0.7", Talk(76 * up[i], new double[] { mouth[i][0] * .84, mouth[i][1] * .86, mouth[i][2] * .86 }, len[i] * 1.35, .30, puff[i] * .35));
            Fx(dir, "say_cool_" + (i + 1), len[i] * .85 + .05, -25, .10, "H 260 0 0.7; h 4200 -6 0.7; p 1500 3 0.8", Talk(142 * up[i], mouth[i], len[i] * .85, .10, puff[i] * .7));
            Fx(dir, "say_posh_" + (i + 1), len[i] * 1.1 + .05, -25, .16, "H 160 0 0.7; p 1100 3 0.8", Talk(158 * up[i], new double[] { mouth[i][0] * 1.06, mouth[i][1] * 1.08, mouth[i][2] }, len[i] * 1.1, .06, puff[i] * .5));
            Voice tape = Talk(104 * up[i], mouth[i], len[i] * 1.2, .05, puff[i] * .5); double drift = i;
            Fx(dir, "say_wire_" + (i + 1), len[i] * 1.2 + .05, -23, 0, "H 420 0 0.7; h 2900 -14 0.7; p 1300 4 0.8", delegate (double t, Random r) { return Math.Tanh(tape(t, r) * 2.2) * .7 + Nz(r) * .035 + (r.NextDouble() < .0016 ? Nz(r) : 0) + S(50, t + drift) * .02; });
        }
        Fx(dir, "tape_on", .30, -24, 0, "H 300 0 0.7", Mix(Noise(1800, 3, 1, 0, 90, 2.4), Noise(700, 2, 1, .09, 60, 2.2), Noise(3200, .8, 1, .10, 9, .25)));
        Fx(dir, "ring", .95, -22, .2, "H 350 0 0.7; h 5000 -4 0.7", delegate (double t, Random r) { double on = t < .36 || t > .46 && t < .82 ? 1 : 0; return (S(1180, t) + S(1480, t) * .8 + S(2960, t) * .3) * (.55 + .45 * Math.Sign(S(21, t))) * on * .4; });
        Fx(dir, "stamp", .22, -18, .15, Mix(Drop(190, 60, 60, 26, 1.0), Noise(1500, 1.2, 1, 0, 70, 1.6)));
    }

    // A silenced shot, in stereo: the hammer's tick, a hit of gas through the can, a chest thump, then the slide
    // working back and forward. Three takes per gun, so rapid fire never sounds copied.
    static void Shot(string dir, string gun, int take, double thumpHi, double thumpLo, double thumpFade, double gasHi, double gasLo, double gasFade, double[] clack, double[] modes, double metal, double lufs) {
        int n = (int)(SR * .62); double[] dry = new double[n], l = new double[n], r = new double[n]; Random rnd = new Random(gun.Length * 77 + gun[0] * 13 + take * 101);
        double vary = 1 + (take - 2) * .035, ph = 0, ph2 = 0; Filt gas = new Filt(), air = new Filt(), tick = new Filt(), body = new Filt();
        for (int i = 0; i < n; i++) {
            double t = i / (double)SR, w = rnd.NextDouble() * 2 - 1, att = Math.Min(1, t * 1400);
            double f = (thumpLo + (thumpHi - thumpLo) * Math.Exp(-t * 48)) * vary; ph += f / SR; ph2 += f * 2.01 / SR;
            double low = Math.Tanh((Math.Sin(2 * Math.PI * ph) + .35 * Math.Sin(2 * Math.PI * ph2)) * 2.2) * Math.Exp(-t * thumpFade) * Math.Min(1, t * 900);
            double cut = (gasLo + (gasHi - gasLo) * Math.Exp(-t * 55)) * vary; gas.Run(w, cut, 1.1); double hiss = Math.Tanh((gas.Lp * .8 + gas.Bp * .9) * 2.4) * Math.Exp(-t * gasFade) * att;
            air.Run(w, 5200, .8); double sigh = air.Bp * .42 * Math.Exp(-t * 26) * Math.Min(1, t * 60);
            tick.Run(w, 3400, 1.4); double tk = tick.Hp * 1.3 * Math.Exp(-t * 900);
            body.Run(w, 240, 1.0); double chest = Math.Tanh(body.Bp * 3) * Math.Exp(-t * thumpFade * 1.3) * .55;
            double m = 0; for (int c = 0; c < clack.Length; c++) { double u = t - clack[c] * vary; if (u < 0) continue; for (int k = 0; k < modes.Length; k++) m += Math.Sin(2 * Math.PI * modes[k] * (c % 2 == 0 ? 1 : 1.09) * vary * u + k * 1.7) * Math.Exp(-u * (85 + k * 45)) / (k + 1.6); m += w * .8 * Math.Exp(-u * 420); }
            dry[i] = Math.Tanh((low * 1.12 + hiss * 1.25 + chest + tk * .5) * 1.25) + sigh + m * metal;
        }
        double[] a = Reverb(dry, .62, .55, 0), b = Reverb(dry, .62, .55, 2); int dl = (int)(SR * .0113), dr = (int)(SR * .0171);
        for (int i = 0; i < n; i++) { double end = Math.Min(1, (n - i) / 3000.0); l[i] = (dry[i] + (i >= dl ? dry[i - dl] * .16 : 0) + a[i] * .34) * end; r[i] = (dry[i] + (i >= dr ? dry[i - dr] * .16 : 0) + b[i] * .34) * end; }
        Level(Path.Combine(dir, "shot_" + gun + "_" + take + ".wav"), l, r, 0, n, "H 42 0 0.7; p 95 3 0.9; p 340 -3.5 1.0; p 1500 1 0.9; p 3300 -2 1.3; h 8000 1.5 0.7", lufs, false);
    }

    public static void Effects(string dir) {
        Directory.CreateDirectory(dir);
        for (int take = 1; take <= 3; take++) {
            Shot(dir, "beretta", take, 205, 58, 21, 4400, 900, 34, new double[] { .040, .078 }, new double[] { 2150, 3350, 5100 }, .26, -12);
            Shot(dir, "1911", take, 170, 55, 16, 3000, 620, 25, new double[] { .050, .096 }, new double[] { 1480, 2560, 4050 }, .30, -11.5);
            Shot(dir, "tec9", take, 220, 64, 24, 5400, 1100, 38, new double[] { .022, .047, .072 }, new double[] { 1850, 2950, 4700, 6200 }, .34, -12);
        }
        Fx(dir, "smg", 0.26, -9, 0.4, "H 60 0 0.7; p 160 2 0.9; p 2600 2 0.9", Mix(Noise(5600, 0.8, 0, 0, 34, 4.2), Drop(340, 70, 60, 26, 1.0), Noise(3400, 1.0, 2, 0, 90, 1.4)));
        Fx(dir, "whoosh", 0.24, -27, 0, "H 200 0 0.7", delegate (double t, Random r) { double e = Math.Sin(Math.PI * Math.Min(1, t / .22)); return Nz(r) * e * e * (0.5 + 0.5 * S(23, t)); });
        { Filt bs = new Filt(); Fx(dir, "bat_swing", 0.34, -23, 0, "H 90 0 0.7; h 3000 -6 0.7", delegate (double t, Random r) { double e = Math.Exp(-Math.Pow((t - .15) / .065, 2)); bs.Run(Nz(r), 260 + 1500 * e, 1.6); return bs.Bp * e * 2; }); }
        Fx(dir, "punch", 0.2, -15, 0.08, "H 55 0 0.7; p 1800 3 0.9", Mix(Noise(1700, 0.9, 0, 0, 46, 3.2), Drop(210, 74, 60, 30, 1.1), Noise(3600, 1.4, 1, 0, 130, 1.4)));
        Fx(dir, "kick", 0.32, -12, 0.12, "H 42 0 0.7; p 1500 3 0.9", Mix(Noise(1300, 0.9, 0, 0, 30, 3.4), Drop(170, 48, 40, 17, 1.4), Noise(3000, 1.2, 1, 0, 110, 1.6), Noise(700, 0.8, 0, 0.05, 22, 1.4)));
        Fx(dir, "slam", 0.6, -11, 0.3, "H 36 0 0.7; p 260 -2 1.0", Mix(Drop(120, 38, 26, 9, 1.6), Noise(600, 0.8, 0, 0, 16, 3), Noise(2400, 1.0, 1, 0, 60, 1.6), Noise(420, 0.8, 0, 0.11, 20, 2)));
        Fx(dir, "bat_hit", 0.36, -11.5, 0.12, "H 50 0 0.7; p 900 2 0.9", Mix(Drop(240, 62, 55, 18, 1.2), Tone(430, 0, 38, 0.8), Tone(1190, 0, 60, 0.5), Tone(2050, 0, 90, 0.35), Noise(1500, 0.9, 0, 0, 34, 3)));
        Fx(dir, "clatter", 0.55, -23, 0.12, "H 300 0 0.7", Mix(Tone(1650, 0, 60, 0.6), Tone(2900, 0, 80, 0.5), Noise(2600, 2, 1, 0, 90, 2), Tone(1480, 0.11, 60, 0.5), Tone(3150, 0.11, 90, 0.4), Noise(2200, 2, 1, 0.11, 90, 1.6), Tone(1800, 0.21, 80, 0.3), Noise(3000, 2, 1, 0.21, 120, 1), Noise(2400, 2, 1, 0.28, 130, .6)));
        Fx(dir, "grab", 0.2, -24, 0, "H 200 0 0.7", Mix(Noise(1800, 2, 1, 0, 80, 2), Noise(2900, 3, 1, 0.07, 100, 2.2), Tone(1250, 0.07, 70, 0.2)));
        Fx(dir, "vest", 0.6, -11, 0.2, "H 45 0 0.7", Mix(Drop(260, 52, 42, 12, 1.4), Noise(1200, 0.9, 0, 0, 24, 3.2), Tone(2750, 0, 16, 0.25), Tone(4120, 0, 24, 0.15)));
        Fx(dir, "brass", 0.42, -31, 0.2, "H 1500 0 0.7", Mix(Tone(4700, 0, 30, .6), Tone(7350, 0, 38, .4), Tone(4900, .085, 36, .4), Tone(7600, .085, 44, .25), Tone(5050, .145, 44, .25), Tone(5200, .185, 50, .15)));
        Fx(dir, "gun", 0.4, -7.5, 0.55, "H 45 0 0.7; p 120 2 0.9; p 2500 2 0.9; h 7000 -1.5 0.7", Mix(Noise(5200, 0.7, 0, 0, 20, 4.5), Drop(300, 48, 40, 12, 1.2), Noise(3000, 0.8, 2, 0, 60, 1.5)));
        Fx(dir, "shotgun", 0.6, -6.5, 0.7, "H 40 0 0.7; p 90 2 0.9; p 400 -2 1.0; h 7000 -1 0.7", Mix(Noise(3400, 0.7, 0, 0, 11, 6), Drop(240, 38, 26, 7, 1.6), Noise(2600, 4, 1, 0.38, 70, 1.6), Noise(3400, 4, 1, 0.47, 70, 1.6)));
        Fx(dir, "step1", 0.09, -33, 0, "H 60 0 0.7; h 1500 6 0.7", Mix(Noise(900, 0.8, 0, 0, 70, 2), Drop(120, 60, 60, 60, 0.6)));
        Fx(dir, "step2", 0.09, -33, 0, "H 60 0 0.7; h 1500 6 0.7", Mix(Noise(720, 0.8, 0, 0, 62, 2), Drop(105, 55, 60, 60, 0.6)));
        Fx(dir, "step_heavy", 0.16, -27, 0.1, "H 45 0 0.7; h 900 6 0.7", Mix(Noise(480, 0.8, 0, 0, 34, 2.5), Drop(90, 42, 40, 28, 1)));
        Voice[] g = new Voice[46]; Random gr = new Random(9);
        for (int i = 0; i < 44; i++) g[i] = Tone(2200 + gr.NextDouble() * 7600, Math.Pow(gr.NextDouble(), 2.2) * 0.65, 18 + gr.NextDouble() * 55, 0.32);
        g[44] = Noise(4200, 0.7, 2, 0, 16, 1.6); g[45] = Drop(500, 120, 40, 30, 0.7);
        Fx(dir, "glass", 0.95, -14, 0.4, "H 200 0 0.7; p 4500 -3 0.8", Mix(g));
        Fx(dir, "takedown", 0.5, -14, 0.15, "H 42 0 0.7; p 300 -2 1.0; p 2400 2 0.9", Mix(Noise(1100, 0.8, 1, 0, 26, 2), Drop(150, 44, 26, 13, 1.1), Noise(2900, 2.4, 1, 0.21, 75, 3.4), Noise(1900, 2, 1, 0.235, 95, 3), Noise(420, 0.7, 0, 0.36, 26, 2.4)));
        Fx(dir, "swing", 0.2, -26, 0, delegate (double t, Random r) { return Nz(r) * Math.Sin(Math.PI * t / 0.2) * 0.3 * (0.5 + 0.5 * S(60, t)); });
        Fx(dir, "body", 0.4, -19, 0.12, "H 45 0 0.7; h 900 5 0.7", Mix(Noise(420, 0.8, 0, 0.0, 22, 2.6), Drop(110, 40, 30, 16, 1), Noise(520, 0.8, 0, 0.14, 26, 1.6)));
        Fx(dir, "hit", 0.2, -15, 0, "H 55 0 0.7; p 2200 4 0.9", Mix(Noise(1500, 0.8, 0, 0, 38, 3), Drop(200, 60, 45, 26, 0.9)));
        Fx(dir, "impact", 0.2, -21, 0.12, Mix(Noise(3200, 1.2, 1, 0, 55, 2.5), Tone(2700, 0, 60, 0.2), Drop(260, 90, 60, 50, 0.6)));
        Fx(dir, "door", 0.34, -24, 0.12, Mix(Noise(1700, 5, 1, 0, 90, 2), Noise(500, 0.8, 1, 0.05, 12, 0.7), Drop(140, 80, 30, 34, 0.5)));
        Fx(dir, "toss", 0.18, -29, 0, Mix(Tone(4100, 0, 28, 0.6), Tone(6700, 0, 34, 0.4)));
        Voice[] c = new Voice[12]; double[] ct = { 0, 0.17, 0.27, 0.33 };
        for (int i = 0; i < 4; i++) { c[i * 3] = Tone(4180, ct[i], 17 + i * 9, 0.7 / (i + 1)); c[i * 3 + 1] = Tone(6420, ct[i], 24 + i * 9, 0.5 / (i + 1)); c[i * 3 + 2] = Tone(9100, ct[i], 40, 0.25 / (i + 1)); }
        Fx(dir, "coin", 0.6, -20, 0.3, "H 1500 0 0.7; p 4200 -4 1.0", Mix(c));
        Fx(dir, "reload", 0.95, -21, 0, Mix(Noise(2100, 3, 1, 0, 80, 2.4), Noise(900, 2, 1, 0.42, 60, 2.6), Noise(2600, 3, 1, 0.46, 90, 2.4), Noise(3400, 3, 1, 0.8, 85, 3), Noise(1800, 3, 1, 0.86, 85, 3)));
        Fx(dir, "empty", 0.08, -23, 0, Mix(Noise(3200, 4, 1, 0, 130, 2), Tone(2100, 0, 110, 0.2)));
        Fx(dir, "ammo", 0.25, -24, 0, Mix(Noise(2700, 4, 1, 0, 90, 2), Noise(3600, 4, 1, 0.08, 90, 2), Tone(1320, 0.08, 24, 0.3)));
        Fx(dir, "huh", 0.32, -21, 0.25, Mix(Tone(196, 0, 13, 0.8), Tone(207.6, 0, 13, 0.6), Tone(392, 0, 20, 0.2)));
        double a1 = 0, a2 = 0, a3 = 0;
        Fx(dir, "alert", 0.6, -15, 0.45, "H 120 0 0.7; p 2800 -4 0.8; h 6000 -3 0.7", delegate (double t, Random r) { double b = 1 + 0.12 * Math.Min(1, t * 9); a1 = (a1 + 233 * b / SR) % 1; a2 = (a2 + 246.9 * b / SR) % 1; a3 = (a3 + 466 * b / SR) % 1; return Math.Tanh((a1 + a2 + a3 * 0.7 - 1.35) * 2.6) * Math.Exp(-t * 6); });
        Fx(dir, "radio", 0.75, -18, 0.1, "H 250 0 0.7; p 1100 -3 1.0; h 5000 -4 0.7", delegate (double t, Random r) { double gate = (t % 0.13) < 0.1 ? 1 : 0.2; return Math.Tanh(Nz(r) * 0.5 * gate + (t > 0.42 ? S(1180, t) * 0.8 : S(890, t) * (t < 0.12 ? 0.8 : 0))) * 0.8; });
        Fx(dir, "hurt", 0.4, -13, 0.1, Mix(Drop(180, 38, 22, 9, 1.4), Noise(900, 0.8, 0, 0, 20, 3)));
        Fx(dir, "roll", 0.3, -27, 0, delegate (double t, Random r) { return Nz(r) * 0.12 * Math.Sin(Math.PI * t / 0.3); });
        Fx(dir, "objective", 1.0, -18, 0.5, Mix(Tone(523.25, 0, 5, 0.6), Tone(1046.5, 0, 8, 0.2), Tone(783.99, 0.14, 4.5, 0.6), Tone(1568, 0.14, 8, 0.2)));
        Fx(dir, "lift", 1.4, -18, 0.5, "H 200 0 0.7; h 4000 2 0.7", Mix(Tone(1318.5, 0, 3, 0.6), Tone(2637, 0, 5, 0.2), Tone(1046.5, 0.3, 2.6, 0.6), Tone(2093, 0.3, 5, 0.2)));
        Fx(dir, "ui", 0.07, -26, 0, Mix(Tone(880, 0, 70, 0.6), Noise(4000, 3, 1, 0, 140, 1)));
        Voices(dir);
        Fx(dir, "dead", 1.6, -13, 0.5, "H 32 0 0.7; h 600 5 0.7", Mix(Drop(130, 30, 7, 2.4, 1.6), Noise(300, 0.8, 0, 0, 4, 2)));
    }
}
