// Every instrument on the album. Each takes a list of notes and returns a stereo recording as long as the song.
// The kick, rolling bass, hats, clap, pluck, acid and stabs are the game's own sounds from tools/Synth.cs, opened up to automation.
using System;
using System.Collections.Generic;

// Follows a one-note-at-a-time line.
public class Mono {
    readonly Note[] n; readonly int[] on, off; int k = -1; public bool Gate; public Note Now; public int Start;
    public Mono(Song s, List<Note> notes) {
        n = notes.ToArray(); Array.Sort(n, delegate (Note a, Note b) { return a.At.CompareTo(b.At); }); on = new int[n.Length]; off = new int[n.Length];
        for (int i = 0; i < n.Length; i++) { on[i] = s.At(n[i].At); off[i] = s.At(n[i].At + n[i].Len); }
    }
    public bool Step(int i) { bool hit = false; while (k + 1 < n.Length && on[k + 1] <= i) { k++; hit = true; Now = n[k]; Start = on[k]; } Gate = k >= 0 && i < off[k]; return hit; }
}

public partial class Song {
    const double Tau = 2 * Math.PI;
    static double Nz(Random r) { return r.NextDouble() * 2 - 1; }
    static Buf Twin(double[] x) { Buf b = new Buf(0); b.L = x; b.R = (double[])x.Clone(); return b; }
    delegate double Hit(double t, int i);
    void Strike(double[] to, double beat, double seconds, Hit f) { int o = At(beat); for (int i = 0; i < SR * seconds && o + i < N; i++) if (o + i >= 0) to[o + i] += f(i / (double)SR, i); }

    // -------------------------------------------------------------------- drums
    // Pitch is the note the kick settles on, so its ring belongs to the key.
    public Buf Kick(List<Note> ns, double fade, double drive, double rumble) {
        double[] k = new double[N]; Random rnd = new Random(1);
        foreach (Note n in ns) { double ph = 0, lo = Hz(n.Pitch); Strike(k, n.At, .36, delegate (double t, int i) {
            ph += (lo + 170 * Math.Exp(-t * 34) + 1100 * Math.Exp(-t * 260)) / SR; double amp = Math.Exp(-t * fade) * Math.Min(1, (.36 - t) * 22);
            return (Math.Tanh(Math.Sin(ph * Tau) * drive * amp) + Nz(rnd) * .35 * Math.Exp(-t * 420)) * n.Vel; }); }
        if (rumble > 0) {
            Buf v = Reverb(k, k, 1.9, .5, .7, 0); Svf lp = new Svf(125, .9), hp = new Svf(34, .7);
            for (int i = 0; i < N; i++) { lp.Run(v.L[i] + v.R[i]); hp.Run(lp.Lp); k[i] = Math.Tanh(k[i] * 1.15 + Math.Tanh(hp.Hp * 3.2) * .42 * rumble * Pump[i]); }
        }
        return Twin(k);
    }
    // Pitch picks the cymbal: 0 closed, 1 open, 2 ride, 3 shaker.
    public Buf Hats(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(3); double[] fq = { 5231, 6873, 8017, 9431, 4127, 11300 }; int count = 0;
        foreach (Note n in ns) {
            int kind = (int)n.Pitch; count++; double pan = kind == 1 ? 0 : kind == 2 ? .25 : ((count % 3) - 1) * .35, dec = kind == 1 ? 24 : kind == 2 ? 9 : kind == 3 ? 40 : 95, vol = n.Vel * (.9 + .2 * rnd.NextDouble()), met, off = 1 + (rnd.NextDouble() - .5) * (kind == 2 ? .07 : .02); double[] ph = new double[6]; for (int j = 0; j < 6; j++) ph[j] = rnd.NextDouble();
            Svf h = new Svf(kind == 2 ? 5200 : 7600, .8), h2 = new Svf(kind == 3 ? 5000 : 6000, .7); int o = At(n.At), len = (int)(SR * (kind == 2 ? .55 : kind == 1 ? .24 : .12));
            for (int i = 0; i < len && o + i < N; i++) {
                double t = i / (double)SR; met = 0; for (int j = 0; j < (kind == 2 ? 6 : 4); j++) { ph[j] = (ph[j] + fq[j] * off / SR) % 1; met += ph[j] < .5 ? .25 : -.25; }
                h.Run(Nz(rnd) * (kind == 2 ? .5 : .75) + (kind == 3 ? 0 : met * (kind == 2 ? .42 : .6))); h2.Run(h.Hp); double e = kind == 3 ? Math.Min(1, t * 45) : Math.Min(1, i / 20.0), v = h2.Hp * vol * Math.Exp(-t * dec) * e * Math.Min(1, (len - i) / 200.0);
                if (kind == 2) v += Math.Sin(Tau * 3730 * off * t) * .06 * vol * Math.Exp(-t * 14);
                b.L[o + i] += v * (1 - pan); b.R[o + i] += v * (1 + pan);
            }
        }
        return b;
    }
    public Buf Claps(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(4);
        foreach (Note n in ns) foreach (double[] to in new double[][] { b.L, b.R }) {
            Svf bp = new Svf(1500, .9); double wob = rnd.NextDouble() * .0015;
            Strike(to, n.At, .22, delegate (double t, int i) { double e = 0; for (int j = 0; j < 4; j++) { double u = t - j * (.0105 + wob); if (u >= 0) e = Math.Max(e, Math.Exp(-u * (j == 3 ? 24 : 160))); } bp.Run(Nz(rnd)); return Math.Tanh((bp.Bp * 1.6 + bp.Hp * .3) * 1.7) * e * n.Vel; });
        }
        return b;
    }
    // Pitch is the tom's resting frequency in Hz.
    public Buf Toms(List<Note> ns) {
        Buf b = new Buf(N); int c = 0;
        foreach (Note n in ns) { double ph = 0, pan = (c++ % 3 - 1) * .5; int o = At(n.At); for (int i = 0; i < SR * .24 && o + i < N; i++) { double t = i / (double)SR; ph += (n.Pitch + 90 * Math.Exp(-t * 40)) / SR; double v = Math.Tanh(Math.Sin(ph * Tau) * 1.6) * Math.Exp(-t * 18) * n.Vel * Math.Min(1, i / 30.0); b.L[o + i] += v * (1 - pan); b.R[o + i] += v * (1 + pan); } }
        return b;
    }
    public Buf Snare(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(6);
        foreach (Note n in ns) {
            double ph = 0; double[] m = new double[(int)(SR * .3)]; for (int i = 0; i < m.Length; i++) { double t = i / (double)SR; ph += (182 + 150 * Math.Exp(-t * 70)) / SR; m[i] = Math.Tanh(Math.Sin(ph * Tau) * 2 * Math.Exp(-t * 20)) * .7; }
            foreach (double[] to in new double[][] { b.L, b.R }) { Svf hp = new Svf(1300, .8); Strike(to, n.At, .3, delegate (double t, int i) { hp.Run(Nz(rnd)); return (m[i] + Math.Tanh(hp.Hp * 1.6) * Math.Exp(-t * 17) * .8) * n.Vel * Math.Min(1, (.3 - t) * 60); }); }
        }
        return b;
    }
    // Baseball bat meeting something, from the game's own bat hit.
    public Buf Bat(List<Note> ns) {
        double[] k = new double[N]; Random rnd = new Random(8);
        foreach (Note n in ns) { double ph = 0; Svf lp = new Svf(1900, .9); Strike(k, n.At, .3, delegate (double t, int i) {
            ph += (62 + 178 * Math.Exp(-t * 55)) / SR; lp.Run(Nz(rnd)); double w = Math.Sin(Tau * 430 * t) * Math.Exp(-t * 38) * .8 + Math.Sin(Tau * 1190 * t) * Math.Exp(-t * 60) * .6 + Math.Sin(Tau * 2050 * t) * Math.Exp(-t * 90) * .45;
            return Math.Tanh(Math.Sin(ph * Tau) * Math.Exp(-t * 18) * 1.3 + w + Math.Tanh(lp.Lp * 3) * Math.Exp(-t * 34)) * n.Vel; }); }
        return Twin(k);
    }
    // A stand full of boots: many soft thuds, never quite together.
    public Buf Stomps(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(12);
        foreach (Note n in ns) for (int v = 0; v < 9; v++) {
            double late = rnd.NextDouble() * .028, f = 58 + rnd.NextDouble() * 42, ph = 0, vol = n.Vel * (.5 + .5 * rnd.NextDouble()) / 3; Svf lp = new Svf(420 + 500 * rnd.NextDouble(), .8);
            Strike(v % 2 == 0 ? b.L : b.R, n.At + late * SR / Beat, .3, delegate (double t, int i) { ph += (f + 60 * Math.Exp(-t * 50)) / SR; lp.Run(Nz(rnd)); return (Math.Sin(ph * Tau) * Math.Exp(-t * 17) + Math.Tanh(lp.Lp * 4) * Math.Exp(-t * 30)) * vol; });
        }
        return b;
    }

    // --------------------------------------------------------------------- bass
    // The game's rolling bass. Vel is how far each note opens the filter.
    public Buf RollBass(List<Note> ns, Env open) {
        double[] y = new double[N]; Saw a = new Saw(0), b = new Saw(.37), c = new Saw(.71); Svf f = new Svf(), hp = new Svf(32, .7); Sat s1 = new Sat(), s2 = new Sat(); Mono m = new Mono(this, ns); double ph = 0, fr = 0, env = 0, gate = 0, cut = 0, o = 1;
        for (int i = 0; i < N; i++) {
            if (m.Step(i)) { env = 1; cut = m.Now.Vel; if (fr == 0) fr = Hz(m.Now.Pitch); }
            if (!m.Gate && gate < 1e-4) continue;
            if (i % 16 == 0) { o = open.At(Bar(i)); f.Set(95 + 1500 * o * cut * env * env, 1.7); }
            fr += (Hz(m.Now.Pitch) - fr) * .006; gate += ((m.Gate ? 1 : 0) - gate) * .006; env *= .99972; ph += fr / SR;
            f.Run(s1.Run((a.Next(fr) * .5 + b.Next(fr * 1.007) * .4 + c.Next(fr * 2 * .996) * .28) * 1.6)); hp.Run(s2.Run((f.Lp * 1.5 + Math.Sin(ph * Tau) * .75) * 1.7) * gate); y[i] = hp.Hp;
        }
        return Twin(y);
    }
    // A bass with a throat: two moving mouth resonances over a saw, with a clean sub kept apart underneath.
    public Buf Growl(List<Note> ns, Env mouth, double sub) {
        Buf o = new Buf(N); double[] low = new double[N];
        for (int c = 0; c < 2; c++) {
            double[] y = c == 0 ? o.L : o.R; Saw a = new Saw(0), b = new Saw(.4), d = new Saw(.8); Svf f1 = new Svf(), f2 = new Svf(), lp = new Svf(); Sat s1 = new Sat(), s2 = new Sat(); Mono m = new Mono(this, ns); double fr = 0, amp = 0, env = 0, ph = 0, mo = 0; Random rnd = new Random(2);
            for (int i = 0; i < N; i++) {
                if (m.Step(i)) { env = 1; fr = Hz(m.Now.Pitch - .9 * m.Now.Vel); }
                if (!m.Gate && amp < 1e-4) continue;
                double t = (i - m.Start) / (double)SR; amp += ((m.Gate ? 1 : 0) - amp) * (m.Gate ? .008 : .004); fr += (Hz(m.Now.Pitch) - fr) * .0011; env *= .99990;
                if (i % 16 == 0) { mo = mouth.At(Bar(i)) * (.55 + .45 * m.Now.Vel); double w = mo * (.35 + .65 * Math.Sin(Math.PI * Math.Min(1, t * 3.4))); f1.Set(260 + 560 * w, 3.2); f2.Set(720 + 1500 * w, 4.0); lp.Set(240 + 900 * mo * env, .8); }
                double det = c == 0 ? 1.004 : .996, x = s1.Run((a.Next(fr) * .6 + b.Next(fr * det) * .5 + d.Next(fr * .5) * .35) * 1.8);
                f1.Run(x); f2.Run(x); lp.Run(x); y[i] = s2.Run((lp.Lp * .9 + f1.Bp * .75 + f2.Bp * .5) * 2.2) * amp;
                if (c == 0) { ph += fr * .5 / SR; low[i] = Math.Tanh(Math.Sin(ph * Tau) * 1.3) * amp; }
            }
        }
        foreach (double[] x in new double[][] { o.L, o.R }) { Svf hp = new Svf(95, .7); for (int i = 0; i < N; i++) { hp.Run(x[i]); x[i] = hp.Hp + low[i] * sub; } }
        return o;
    }

    // -------------------------------------------------------- plucks, stabs, leads
    public Buf Pluck(List<Note> ns, Env bright) {
        double[] d = new double[N]; Svf f = new Svf(); Saw a = new Saw(0), b = new Saw(.5); Mono m = new Mono(this, ns); double env = 0;
        for (int i = 0; i < N; i++) { if (m.Step(i)) env = 1; if (env < 1e-4) continue; env *= .99968; double fr = Hz(m.Now.Pitch); if (i % 16 == 0) f.Set(160 + bright.At(Bar(i)) * 2.4 * env, 2.6); f.Run((a.Next(fr) + b.Next(fr * 1.004)) * .4); d[i] = f.Lp * env * m.Now.Vel; }
        return Twin(d);
    }
    public Buf Acid(List<Note> ns, Env open) {
        double[] y = new double[N]; Saw a = new Saw(0); Svf f = new Svf(), f2 = new Svf(); Sat s1 = new Sat(), s2 = new Sat(); Mono m = new Mono(this, ns); double fr = 100, env = 0, gate = 0, op = 0; bool acc = false;
        for (int i = 0; i < N; i++) {
            if (m.Step(i)) { acc = m.Now.Vel > .8; env = acc ? 1.35 : .8; }
            if (!m.Gate && gate < 1e-4) continue;
            fr += (Hz(m.Now.Pitch) - fr) * (acc ? .0009 : .01); env *= .99976; gate += ((m.Gate ? 1 : 0) - gate) * .004;
            if (i % 8 == 0) { op = open.At(Bar(i)); double fc = 180 + 3400 * op * env * env; f.Set(fc, 7.5); f2.Set(fc * 1.5, 1.2); }
            f.Run(a.Next(fr)); f2.Run(s1.Run(f.Lp * 1.3)); y[i] = s2.Run(f2.Lp * 3.4) * gate;
        }
        return Twin(y);
    }
    // Notes that start together make one chord.
    public Buf Stabs(List<Note> ns, double fade, double bright) {
        Buf b = new Buf(N); SortedDictionary<double, List<Note>> at = new SortedDictionary<double, List<Note>>(); foreach (Note n in ns) { if (!at.ContainsKey(n.At)) at[n.At] = new List<Note>(); at[n.At].Add(n); }
        foreach (List<Note> ch in at.Values) for (int c = 0; c < 2; c++) {
            Saw[] v = new Saw[ch.Count * 3]; for (int j = 0; j < v.Length; j++) v[j] = new Saw((j * .377 + c * .21) % 1); Svf g = new Svf(); Sat s1 = new Sat(), s2 = new Sat(); double len = 2.1 / fade;
            Strike(c == 0 ? b.L : b.R, ch[0].At, len, delegate (double t, int i) {
                double x = 0; for (int j = 0; j < v.Length; j++) x += v[j].Next(Hz(ch[j / 3].Pitch) * (1 + ((j + c) % 3 - 1) * .0075)); if (i % 8 == 0) g.Set(500 + bright * ch[0].Vel * Math.Exp(-t * 1.6 * fade), 1.5);
                g.Run(s1.Run(x * .5)); return s2.Run(g.Lp * 2) * Math.Exp(-t * fade) * Math.Min(1, i / 60.0) * Math.Min(1, (len - t) * 40) * ch[0].Vel; });
        }
        return b;
    }
    // Big singing synth. Glide in seconds, bright 0 to 1.
    public Buf Lead(List<Note> ns, double glide, Env bright, double octave, double drive) {
        Buf o = new Buf(N); double slide = 1 - Math.Exp(-1 / (glide * SR));
        for (int c = 0; c < 2; c++) {
            double[] y = c == 0 ? o.L : o.R; Saw a = new Saw(.1), b = new Saw(.45), d = new Saw(.8), e = new Saw(.3), e2 = new Saw(.62); Svf f = new Svf(); Sat s = new Sat(); Mono m = new Mono(this, ns); double fr = 0, amp = 0, env = 0, vel = 0;
            for (int i = 0; i < N; i++) {
                if (m.Step(i)) { if (amp < .02) fr = Hz(m.Now.Pitch); env = 1; vel = m.Now.Vel; }
                if (!m.Gate && amp < 1e-4) { continue; }
                double t = (i - m.Start) / (double)SR, vib = .0045 * Math.Min(1, Math.Max(0, t - .28) * 3) * Math.Sin(Tau * 5.2 * t); amp += ((m.Gate ? vel : 0) - amp) * (m.Gate ? .006 : .0006); env *= .99993; fr += (Hz(m.Now.Pitch) - fr) * slide;
                double q = fr * (1 + vib), sd = c == 0 ? 1 : -1; if (i % 16 == 0) f.Set(320 + bright.At(Bar(i)) * (1500 + 5200 * env * vel), 1.1);
                double x = a.Next(q * (1 + .0042 * sd)) * .5 + b.Next(q * (1 - .0031 * sd)) * .5 + d.Next(q * .5) * .28 + (e.Next(q * 2 * (1 + .0022 * sd)) - e2.Next(q * 2 * (1 - .0027 * sd))) * .3 * octave;
                f.Run(x); y[i] = s.Run(f.Lp * drive) / Math.Sqrt(drive) * amp;
            }
        }
        return o;
    }
    // The voice on the line: a singing throat with no words. Vowel runs from 0 "oo" through 0.5 "oh" to 1 "ah".
    static readonly double[][] Vowels = { new double[] { 310, 870, 2240 }, new double[] { 470, 1000, 2500 }, new double[] { 720, 1140, 2650 } };
    static double Mouth(double v, int k) { v = Math.Max(0, Math.Min(1.999, v * 2)); int i = (int)v; return Vowels[i][k] + (Vowels[i + 1][k] - Vowels[i][k]) * (v - i); }
    public Buf Caller(List<Note> ns, double glide, Env vowel) {
        Buf o = new Buf(N); double slide = 1 - Math.Exp(-1 / (glide * SR)); Random rnd = new Random(17);
        for (int c = 0; c < 2; c++) {
            double[] y = c == 0 ? o.L : o.R; Saw a = new Saw(0), b = new Saw(.5), d = new Saw(.2); Svf f1 = new Svf(), f2 = new Svf(), f3 = new Svf(), lp = new Svf(900, .8), br = new Svf(3200, 1.2); Sat s = new Sat(); Mono m = new Mono(this, ns); double fr = 0, amp = 0, vel = 0, lfo = 0;
            for (int i = 0; i < N; i++) {
                if (m.Step(i)) { if (amp < .02) fr = Hz(m.Now.Pitch - .6); vel = m.Now.Vel; }
                if (!m.Gate && amp < 1e-4) continue;
                double t = (i - m.Start) / (double)SR; amp += ((m.Gate ? vel : 0) - amp) * (m.Gate ? .0022 : .0005); fr += (Hz(m.Now.Pitch) - fr) * slide; lfo += 5.05 / SR;
                double q = fr * (1 + .0062 * Math.Min(1, Math.Max(0, t - .22) * 2.6) * Math.Sin(Tau * lfo) + (c == 0 ? .0016 : -.0016));
                if (i % 16 == 0) { double v = vowel.At(Bar(i)) + .22 * Math.Sin(Math.PI * Math.Min(1, t * 1.6)); f1.Set(Math.Max(Mouth(v, 0), q * .98), 5); f2.Set(Mouth(v, 1), 7); f3.Set(Mouth(v, 2), 9); }
                double x = a.Next(q) - b.Next(q * 1.0007) * .75 + d.Next(q * .5) * .18; br.Run(Nz(rnd)); f1.Run(x); f2.Run(x); f3.Run(x + br.Bp * .25); lp.Run(x);
                y[i] = s.Run((f1.Bp * 1.0 + f2.Bp * .7 + f3.Bp * .34 + lp.Lp * .22) * 1.5) * amp;
            }
        }
        return o;
    }
    // Two-operator bell, electric piano or tine, depending on the numbers.
    public Buf Tine(List<Note> ns, double ratio, double index, double soften, double fade) {
        Buf b = new Buf(N);
        foreach (Note n in ns) {
            double f = Hz(n.Pitch), len = Math.Min(4.5 / fade + .1, 6); int o = At(n.At), off = At(n.At + n.Len) - o; double rel = 1, pan = Math.Sin(n.Pitch * 1.7 + n.At) * .35;
            for (int i = 0; i < len * SR && o + i < N; i++) {
                double t = i / (double)SR; if (i > off) rel *= .9997; double md = Math.Sin(Tau * f * ratio * t) * index * n.Vel * Math.Exp(-t * soften), ting = Math.Sin(Tau * f * 13.98 * t) * .1 * n.Vel * Math.Exp(-t * 28);
                double v = (Math.Sin(Tau * f * t + md) * Math.Exp(-t * fade) + Math.Sin(Tau * f * 2.002 * t + md * .4) * .16 * Math.Exp(-t * fade * 1.7) + ting) * n.Vel * rel * Math.Min(1, i / 40.0), tr = pan + .28 * Math.Sin(Tau * 4.4 * (o + i) / SR);
                b.L[o + i] += v * (1 - tr); b.R[o + i] += v * (1 + tr);
            }
        }
        return b;
    }

    // -------------------------------------------------------------- pads and choir
    public Buf Pad(List<Note> ns, Env cut, double attack, double release, double q) {
        Buf b = new Buf(N); Random rnd = new Random(21); double[] det = { -.0037, .0021, -.0016, .0040 };
        foreach (Note n in ns) {
            Saw[] v = new Saw[4]; for (int j = 0; j < 4; j++) v[j] = new Saw(rnd.NextDouble()); double f = Hz(n.Pitch), amp = 0; int o = At(n.At), g = At(n.At + n.Len), e = Math.Min(N, g + (int)(release * 5 * SR)); double up = 1 - Math.Exp(-2.5 / (attack * SR)), down = 1 - Math.Exp(-1 / (release * SR));
            for (int i = o; i < e; i++) { amp += ((i < g ? n.Vel : 0) - amp) * (i < g ? up : down); b.L[i] += (v[0].Next(f * (1 + det[0])) + v[1].Next(f * (1 + det[1]))) * amp; b.R[i] += (v[2].Next(f * (1 + det[2])) + v[3].Next(f * (1 + det[3]))) * amp; }
        }
        foreach (double[] x in new double[][] { b.L, b.R }) { Svf lp = new Svf(), l2 = new Svf(); for (int i = 0; i < N; i++) { if (i % 32 == 0) { double fc = cut.At(Bar(i)); lp.Set(fc, q); l2.Set(fc * 1.6, .7); } lp.Run(x[i]); l2.Run(lp.Lp); x[i] = l2.Lp; } }
        Ensemble(b, .0021, .6); return b;
    }
    public Buf Choir(List<Note> ns, Env vowel, double attack, double release) {
        Buf b = new Buf(N); Random rnd = new Random(23);
        foreach (Note n in ns) for (int j = 0; j < 6; j++) {
            double[] to = j % 2 == 0 ? b.L : b.R; Saw s = new Saw(rnd.NextDouble()); double f = Hz(n.Pitch) * (1 + (rnd.NextDouble() - .5) * .011), rate = 4.6 + rnd.NextDouble() * 1.4, ph = rnd.NextDouble(), amp = 0, late = rnd.NextDouble() * .06; int o = At(n.At) + (int)(late * SR), g = At(n.At + n.Len), e = Math.Min(N, g + (int)(release * 5 * SR)); double up = 1 - Math.Exp(-2.5 / (attack * SR)), down = 1 - Math.Exp(-1 / (release * SR));
            for (int i = o; i < e; i++) { amp += ((i < g ? n.Vel : 0) - amp) * (i < g ? up : down); to[i] += s.Next(f * (1 + .005 * Math.Sin(Tau * (rate * i / SR + ph)))) * amp; }
        }
        Random air = new Random(29);
        foreach (double[] x in new double[][] { b.L, b.R }) {
            Svf f1 = new Svf(), f2 = new Svf(), f3 = new Svf(), lp = new Svf(500, .7); double loud = 0;
            for (int i = 0; i < N; i++) { if (i % 32 == 0) { double v = vowel.At(Bar(i)); f1.Set(Mouth(v, 0), 4); f2.Set(Mouth(v, 1), 6); f3.Set(Mouth(v, 2), 8); } loud += (Math.Abs(x[i]) - loud) * .001; double z = x[i]; f1.Run(z); f2.Run(z); f3.Run(z + Nz(air) * loud * .5); lp.Run(z); x[i] = f1.Bp + f2.Bp * .6 + f3.Bp * .3 + lp.Lp * .25; }
        }
        Ensemble(b, .0016, .5); return b;
    }

    // -------------------------------------------------------------------- organ
    // Drawbar organ into an overdriven rotating speaker. Bars are the nine drawbars, 0 to 8. Speed is the horn's turns per second.
    public Buf Organ(List<Note> ns, string bars, double drive, double perc, Env speed) {
        double[] r = { .5, 1.4983, 1, 2, 2.9966, 4, 5.0397, 5.9932, 8 }, vol = new double[9]; for (int j = 0; j < 9; j++) vol[j] = bars[j] == '0' ? 0 : Math.Pow(10, (bars[j] - '8') * 3 / 20.0);
        double[] x = new double[N]; Random rnd = new Random(31);
        foreach (Note n in ns) {
            double f = Hz(n.Pitch), amp = 0; int o = At(n.At), g = At(n.At + n.Len), e = Math.Min(N, g + 1600); double[] c = new double[9], s = new double[9], cw = new double[9], sw = new double[9]; Svf ck = new Svf(2400, .8);
            for (int j = 0; j < 9; j++) { double p = Tau * ((r[j] * f * 1.37) % 1), w = Tau * Math.Min(f * r[j], 12000) / SR; c[j] = Math.Cos(p); s[j] = Math.Sin(p); cw[j] = Math.Cos(w); sw[j] = Math.Sin(w); }
            for (int i = o; i < e; i++) {
                double t = (i - o) / (double)SR, v = 0; amp += ((i < g ? n.Vel : 0) - amp) * (i < g ? .02 : .006);
                for (int j = 0; j < 9; j++) { double nc = c[j] * cw[j] - s[j] * sw[j]; s[j] = c[j] * sw[j] + s[j] * cw[j]; c[j] = nc; v += s[j] * vol[j]; }
                if (perc > 0) v += s[4] * perc * Math.Exp(-t * 6); if (t < .012) { ck.Run(Nz(rnd)); v += ck.Bp * 1.6 * (1 - t / .012); }
                x[i] += v * amp * .22;
            }
        }
        Sat sat = new Sat(); Svf tone = new Svf(5200, .7), split = new Svf(780, .6); double[] horn = new double[N], drum = new double[N];
        for (int i = 0; i < N; i++) { double v = drive > 0 ? sat.Run(x[i] * drive + .12) - .119 : x[i]; tone.Run(v); split.Run(tone.Lp); horn[i] = split.Hp + split.Bp * .5; drum[i] = split.Lp + split.Bp * .5; }
        Buf b = new Buf(N); double ph1 = 0, ph2 = .3, sp = speed.At(0);
        for (int i = 0; i < N; i++) {
            if (i % 32 == 0) sp += (speed.At(Bar(i)) - sp) * .0016; ph1 = (ph1 + sp / SR) % 1; ph2 = (ph2 + sp * .86 / SR) % 1;
            for (int c = 0; c < 2; c++) {
                double a = Tau * (ph1 + c * .3), back = 40 + 17 * Math.Sin(a); int k = (int)back; double fr = back - k; if (i < 64) continue;
                double h = (horn[i - k] * (1 - fr) + horn[i - k - 1] * fr) * (.72 + .28 * Math.Cos(a)), d = drum[i] * (.86 + .14 * Math.Cos(Tau * (ph2 + c * .22))); (c == 0 ? b.L : b.R)[i] = h * 1.1 + d;
            }
        }
        return b;
    }

    // ------------------------------------------------------------------- voices
    // Group shout, "hey". Vel is how many people and how sure they are.
    public Buf Shout(List<Note> ns, int people) {
        Buf b = new Buf(N); Random rnd = new Random(37);
        foreach (Note n in ns) for (int p = 0; p < people; p++) Say(b, rnd, n.At + rnd.NextDouble() * .045 * SR / Beat, .26 + rnd.NextDouble() * .16, 125 + rnd.NextDouble() * 150, n.Vel * (.6 + .4 * rnd.NextDouble()), rnd.NextDouble() * 1.7 - .85, new double[] { 560, 1820, 2520 }, new double[] { 330, 2150, 2850 }, .9);
        return b;
    }
    // Traders talking over each other: short syllables, no words. Density in syllables a second, over bars.
    public Buf Pit(double from, double to, Env density) {
        Buf b = new Buf(N); Random rnd = new Random(41); double[][] v = { new double[] { 720, 1140, 2500 }, new double[] { 500, 1750, 2480 }, new double[] { 310, 2100, 2800 }, new double[] { 430, 900, 2400 }, new double[] { 640, 1300, 2500 } }; double at = from * Per, end = to * Per;
        double[] who = new double[14]; for (int i = 0; i < 14; i++) who[i] = 92 + 95 * Math.Pow(rnd.NextDouble(), 1.4);
        while (at < end) { double d = Math.Max(1, density.At(at / Per)); at += -Math.Log(1 - rnd.NextDouble()) / d * SR / Beat; int w = rnd.Next(14); if (At(at) + SR >= N) break; Say(b, rnd, at, .09 + .2 * rnd.NextDouble(), who[w] * (.9 + .35 * rnd.NextDouble()), .25 + .75 * rnd.NextDouble() * rnd.NextDouble(), Math.Sin(w * 2.4) * .85, v[rnd.Next(5)], v[rnd.Next(5)], .35); }
        return b;
    }
    void Say(Buf b, Random rnd, double beat, double len, double pitch, double vol, double pan, double[] from, double[] to, double effort) {
        Saw s = new Saw(rnd.NextDouble()); Svf a = new Svf(), c = new Svf(), d = new Svf(); double size = .92 + .2 * rnd.NextDouble(), jit = 0; int o = At(beat), n = (int)(len * SR);
        for (int i = 0; i < n && o + i < N; i++) {
            double u = i / (double)n, t = i / (double)SR; if (i % 16 == 0) { double m = u * u * (3 - 2 * u); a.Set((from[0] + (to[0] - from[0]) * m) * size, 6); c.Set((from[1] + (to[1] - from[1]) * m) * size, 9); d.Set((from[2] + (to[2] - from[2]) * m) * size, 9); jit += (Nz(rnd) - jit) * .06; }
            double breath = Nz(rnd) * (effort * .9 * Math.Exp(-t * 34) + .07), x = s.Next(pitch * (1.1 - .28 * u * effort + .05 * jit)) * Math.Min(1, t * 26) + breath; a.Run(x); c.Run(x); d.Run(x);
            double v = Math.Tanh((a.Bp + c.Bp * .8 + d.Bp * .5) * (1 + effort)) * vol * Math.Min(1, (1 - u) * 4) * Math.Min(1, i / 90.0); b.L[o + i] += v * (1 - pan) * .5; b.R[o + i] += v * (1 + pan) * .5;
        }
    }
    // The man in the bull mask, breathing out. Len is one breath.
    public Buf Snort(List<Note> ns) {
        double[] y = new double[N]; Random rnd = new Random(43);
        foreach (Note n in ns) { double len = n.Len * Beat / SR, fl = 0; Svf a = new Svf(), b = new Svf(), lo = new Svf(150, 1); Strike(y, n.At, len, delegate (double t, int i) {
            double u = t / len, e = Math.Min(1, u * 9) * Math.Pow(1 - u, 1.5); if (i % 16 == 0) { a.Set(420 - 170 * u, 2.4); b.Set(1250 - 500 * u, 2.6); } fl += (33 - 9 * u) / SR; double x = Nz(rnd) * (.72 + .28 * Math.Sin(Tau * fl)); a.Run(x); b.Run(x); lo.Run(x); return Math.Tanh((a.Bp * 1.4 + b.Bp * .7 + lo.Lp * 1.3) * 1.5) * e * n.Vel; }); }
        return Twin(y);
    }

    // ------------------------------------------------------------ bells and machines
    // Cast bell. Pitch is the strike note.
    public Buf Bell(List<Note> ns, double fade) {
        Buf b = new Buf(N); double[] r = { .5, 1, 1.19, 1.5, 2, 2.51, 2.67, 3.01, 4.1, 5.43, 6.8 }, a = { .35, .8, .55, .3, 1, .4, .35, .4, .3, .25, .18 }; Random rnd = new Random(47);
        foreach (Note n in ns) {
            double f = Hz(n.Pitch), amp = n.Vel * (.85 + .15 * rnd.NextDouble()), len = Math.Min(8, 5 / fade); int o = At(n.At);
            for (int j = 0; j < r.Length; j++) { double w = Tau * f * r[j] / SR, k = fade * (.6 + .5 * r[j]), dl = Math.Exp(-k / SR), e = amp * a[j] * (.8 + .4 * rnd.NextDouble()), pan = Math.Sin(j * 2.1) * .5, ph = rnd.NextDouble(); if (f * r[j] > 16000) continue;
                for (int i = 0; i < len * SR && o + i < N; i++) { double v = Math.Sin(w * i + ph) * e * Math.Min(1, i / 25.0) * Math.Min(1, (len * SR - i) / 2000); e *= dl; b.L[o + i] += v * (1 - pan); b.R[o + i] += v * (1 + pan); } }
        }
        return b;
    }
    // Ticker-tape machine: each note is one hammer. Pitch 1 is the carriage thunk.
    public Buf Ticker(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(53);
        foreach (Note n in ns) {
            bool thunk = n.Pitch == 1; double f = thunk ? 900 : 2700 + 900 * rnd.NextDouble(), pan = thunk ? -.2 : -.45 + .9 * ((n.At * .5) % 1); Svf bp = new Svf(f, 2.2), hp = new Svf(6500, .8); int o = At(n.At);
            for (int i = 0; i < SR * .07 && o + i < N; i++) { double t = i / (double)SR, w = Nz(rnd); bp.Run(w); hp.Run(w); double v = (bp.Bp * 2.4 * Math.Exp(-t * (thunk ? 60 : 210)) + hp.Hp * .5 * Math.Exp(-t * 380) + Math.Sin(Tau * f * 1.31 * t) * .5 * Math.Exp(-t * 190)) * n.Vel; b.L[o + i] += v * (1 - pan); b.R[o + i] += v * (1 + pan); }
        }
        return b;
    }
    // Pairs of pure tones down a phone line. Bend moves the second tone, in Hz, over bars.
    public struct Tone { public double At, Len, A, B, Vel; public Tone(double at, double len, double a, double b, double vel) { At = at; Len = len; A = a; B = b; Vel = vel; } }
    public static double[] Digit(char c) { int i = "123A456B789C*0#D".IndexOf(c); return new double[] { new double[] { 697, 770, 852, 941 }[i / 4], new double[] { 1209, 1336, 1477, 1633 }[i % 4] }; }
    public Buf Line(List<Tone> ns, Env bend, double hiss, double from, double to) {
        double[] y = new double[N]; Random rnd = new Random(59);
        foreach (Tone n in ns) { double p1 = 0, p2 = 0, amp = 0; int o = At(n.At), g = At(n.At + n.Len), e = Math.Min(N, g + 900); for (int i = o; i < e; i++) { amp += ((i < g ? n.Vel : 0) - amp) * .012; p1 += n.A / SR; p2 += (n.B + (bend == null ? 0 : bend.At(Bar(i)))) / SR; y[i] += (Math.Sin(Tau * p1) + Math.Sin(Tau * p2)) * .4 * amp; } }
        Svf h = new Svf(320, .8), h2 = new Svf(320, .6), l = new Svf(3300, .9), l2 = new Svf(3300, .6); int a = At(from * Per), z = Math.Min(N, At(to * Per)); double on = 0;
        for (int i = 0; i < N; i++) { bool live = i >= a && i < z; on += ((live ? 1 : 0) - on) * .02; if (!live && on < 1e-4 && y[i] == 0) continue; double crack = rnd.NextDouble() < .00006 ? Nz(rnd) * 14 : 0; h.Run(Math.Tanh(y[i] * 1.5 + on * (Nz(rnd) * hiss + crack * hiss))); h2.Run(h.Hp); l.Run(h2.Hp); l2.Run(l.Lp); y[i] = l2.Lp; }
        return Twin(y);
    }
    // Handset lifted or dropped into its cradle.
    public Buf Handset(List<Note> ns) {
        double[] y = new double[N]; Random rnd = new Random(61);
        foreach (Note n in ns) for (int c = 0; c < 3; c++) { double f = 700 + 500 * rnd.NextDouble(), v = n.Vel * (c == 0 ? 1 : .55); Svf bp = new Svf(f, 1.6); Strike(y, n.At + (c * .055 + rnd.NextDouble() * .012) * SR / Beat, .09, delegate (double t, int i) { bp.Run(Nz(rnd)); return (Math.Tanh(bp.Bp * 5) * Math.Exp(-t * 95) + Math.Sin(Tau * f * .31 * t) * .7 * Math.Exp(-t * 60)) * v; }); }
        return Twin(y);
    }

    // -------------------------------------------------------------- tension and release
    // Noise and a siren climbing from one bar to another. Vel is loudness, Pitch the note it lands on.
    public Buf Rise(List<Note> ns) {
        Buf b = new Buf(N);
        foreach (Note n in ns) for (int c = 0; c < 2; c++) { double[] to = c == 0 ? b.L : b.R; Random rnd = new Random(67 + c); Svf bp = new Svf(); Saw a = new Saw(c * .3), d = new Saw(.5); double len = n.Len * Beat / SR; Strike(to, n.At, len, delegate (double t, int i) {
            double u = t / len; if (i % 16 == 0) bp.Set(300 * Math.Pow(26, u), 1.4); double f = Hz(n.Pitch - 24 + 24 * u * u); bp.Run(Nz(rnd) * 1.1 + (a.Next(f) + d.Next(f * (c == 0 ? 1.008 : .992))) * .28); return bp.Bp * u * u * n.Vel * (1 - .45 * u * (.5 + .5 * Math.Cos(Tau * t * SR / Beat * (u > .5 ? 4 : 2)))) * Math.Min(1, (1 - u) * 200); }); }
        return b;
    }
    // Sub drop and a burst of air. Pitch is the note the sub falls to.
    public Buf Impact(List<Note> ns) {
        Buf b = new Buf(N);
        foreach (Note n in ns) for (int c = 0; c < 2; c++) { Random rnd = new Random(71 + c); Svf lp = new Svf(); double ph = 0, lo = Hz(n.Pitch); Strike(c == 0 ? b.L : b.R, n.At, 2.6, delegate (double t, int i) { if (i % 16 == 0) lp.Set(300 + 7000 * Math.Exp(-t * 3.4), .7); ph += (lo + 95 * Math.Exp(-t * 6)) / SR; lp.Run(Nz(rnd)); return (Math.Tanh(Math.Sin(ph * Tau) * 1.6) * Math.Exp(-t * 1.7) * .8 + lp.Lp * Math.Exp(-t * 2.6) * .55) * n.Vel * Math.Min(1, (2.6 - t) * 3) * Math.Min(1, i / 40.0); }); }
        return b;
    }
    // Cymbal played backwards, ending on the beat it is given.
    public Buf Suck(List<Note> ns) {
        Buf b = new Buf(N);
        foreach (Note n in ns) for (int c = 0; c < 2; c++) { Random rnd = new Random(73 + c); Svf hp = new Svf(2600, .8); double len = n.Len * Beat / SR; Strike(c == 0 ? b.L : b.R, n.At - n.Len, len, delegate (double t, int i) { hp.Run(Nz(rnd)); double u = t / len; return hp.Hp * Math.Pow(u, 4) * n.Vel * Math.Min(1, (1 - u) * 150); }); }
        return b;
    }

    // ------------------------------------------------- piano, door, lungs, falling, tape
    // Felted upright. Soft runs from 0, bright, to 1, barely touched. Two strings a hair apart, one per side.
    public Buf Piano(List<Note> ns, double soft) {
        Buf b = new Buf(N); Random rnd = new Random(79);
        foreach (Note n in ns) {
            double f = Hz(n.Pitch), stiff = .0003 * Math.Pow(2, (n.Pitch - 60) / 16); int o = At(n.At + rnd.NextDouble() * .012), g = At(n.At + n.Len), count = (int)Math.Min(12, 9000 / f);
            for (int j = 1; j <= count; j++) {
                double fj = f * j * Math.Sqrt(1 + stiff * j * j), a = n.Vel * Math.Pow(j, -1.0 - soft) * (.25 + Math.Abs(Math.Sin(Math.PI * j / 7.4))) * Math.Pow(.35 + .65 * n.Vel, j * .35), k = (.5 + .3 * j) * Math.Pow(f / 262, .55), len = Math.Min(6, 5.2 / (k * .45));
                for (int c = 0; c < 2; c++) {
                    double w = Tau * fj * (c == 0 ? 1.00035 : .99965) / SR, cw = Math.Cos(w), sw = Math.Sin(w), p = j * 1.3 + c * .4, re = Math.Cos(p), im = Math.Sin(p), e1 = a * .72, e2 = a * .28, d1 = Math.Exp(-k * 2.6 / SR), d2 = Math.Exp(-k * .5 / SR), rel = Math.Exp(-14.0 / SR); double[] to = c == 0 ? b.L : b.R;
                    for (int i = 0; i < len * SR && o + i < N; i++) { double t = re * cw - im * sw; im = re * sw + im * cw; re = t; to[o + i] += im * (e1 + e2) * (i < 60 ? i / 60.0 : 1); e1 *= d1; e2 *= d2; if (o + i > g) { e1 *= rel; e2 *= rel; if (e1 + e2 < 1e-5) break; } }
                }
            }
            Svf lp = new Svf(700 + 900 * (1 - soft), .7); for (int i = 0; i < SR * .05 && o + i < N; i++) { double t = i / (double)SR; lp.Run(Nz(rnd)); double v = (lp.Lp * .3 * Math.Exp(-t * 130) + Math.Sin(Tau * 96 * t) * .07 * Math.Exp(-t * 60)) * n.Vel * Math.Min(1, i / 30.0); b.L[o + i] += v; b.R[o + i] += v; }
        }
        return b;
    }
    // Knuckles on an apartment door.
    public Buf Knock(List<Note> ns) {
        double[] y = new double[N]; Random rnd = new Random(83); double[] f = { 92, 171, 296, 455, 690, 1130 }, a = { 1, .8, .55, .4, .3, .2 }, k = { 26, 34, 48, 62, 85, 120 };
        foreach (Note n in ns) { double off = 1 + (rnd.NextDouble() - .5) * .03; Svf lp = new Svf(1500 + 1400 * n.Vel, .9); Strike(y, n.At, .22, delegate (double t, int i) { double v = 0; for (int j = 0; j < 6; j++) v += Math.Sin(Tau * f[j] * off * t) * a[j] * Math.Exp(-t * k[j]); lp.Run(Nz(rnd)); return Math.Tanh((v * .7 + lp.Lp * 1.6 * Math.Exp(-t * 190)) * 1.4) * n.Vel * Math.Min(1, i / 20.0); }); }
        return Twin(y);
    }
    // Breathing through a mask and a valve. Pitch 0 draws in, 1 lets out.
    public Buf Lungs(List<Note> ns) {
        double[] y = new double[N], pipe = new double[97]; Random rnd = new Random(89); int at = 0; double[] x = new double[N];
        foreach (Note n in ns) {
            bool draw = n.Pitch < .5; double len = n.Len * Beat / SR; Svf a = new Svf(), b = new Svf(), c = new Svf(2300, 3);
            Strike(x, n.At, len, delegate (double t, int i) { double u = t / len, e = draw ? Math.Pow(Math.Sin(Math.PI * Math.Pow(u, .75)), .8) : Math.Min(1, u * 14) * Math.Pow(1 - u, 1.2); if (i % 16 == 0) { a.Set(draw ? 620 + 900 * u : 900 - 480 * u, 3); b.Set(draw ? 1500 + 1300 * u : 1900 - 700 * u, 3.5); } double w = Nz(rnd); a.Run(w); b.Run(w); c.Run(Nz(rnd)); return ((a.Bp + b.Bp * .6) * Math.Max(0, e) + c.Bp * 2.2 * (Math.Exp(-t * 190) + (t > len - .04 ? Math.Exp(-(t - len + .04) * 190) * .7 : 0))) * n.Vel; });
        }
        for (int i = 0; i < N; i++) { double v = x[i] + pipe[at] * .55; pipe[at] = v; if (++at >= 97) at = 0; y[i] = v; }
        return Twin(y);
    }
    // A bad leg and a length of chain, dragged up to the beat it is given.
    public Buf Drag(List<Note> ns) {
        Buf b = new Buf(N); Random rnd = new Random(97);
        foreach (Note n in ns) { double len = n.Len * Beat / SR; double[][] ch = { b.L, b.R }; for (int c = 0; c < 2; c++) { Svf p1 = new Svf(1750, 9), p2 = new Svf(2930, 12), p3 = new Svf(4650, 12), lo = new Svf(420, 1); double grain = 0; Strike(ch[c], n.At - n.Len, len, delegate (double t, int i) { double u = t / len; if (rnd.NextDouble() < .0022 * (1 + 2 * u)) grain = .4 + .6 * rnd.NextDouble(); grain *= .9962; double w = Nz(rnd) * grain; p1.Run(w); p2.Run(w); p3.Run(w); lo.Run(Nz(rnd)); return (p1.Bp + p2.Bp * .9 + p3.Bp * .6 + lo.Lp * .35 * u) * Math.Pow(Math.Sin(Math.PI * Math.Pow(u, 1.6)), .7) * n.Vel; }); } }
        return b;
    }
    // A chord that is always falling and never gets lower: each voice fades out at the bottom as another fades in at the top.
    // Speed is semitones per bar.
    public Buf Fall(double from, double to, double root, Env speed) {
        Buf b = new Buf(N); double pos = 0; double[] ph = new double[18], amp = new double[18], inc = new double[18]; int a = At(from * Per), z = Math.Min(N, At(to * Per));
        for (int i = a; i < z; i++) {
            if (i % 32 == 0 || i == a) { pos += speed.At(Bar(i)) * 32 / (Beat * Per); for (int j = 0; j < 18; j++) { double p = ((j * 6 + (j % 2) - pos) % 108 + 108) % 108; inc[j] = Hz(root + p) / SR; amp[j] = Math.Exp(-Math.Pow((p - 46) / 19, 2)); } }
            double l = 0, r = 0; for (int j = 0; j < 18; j++) { ph[j] += inc[j]; if (ph[j] >= 1) ph[j] -= 1; double s = Math.Sin(Tau * ph[j]), v = (s + .35 * s * Math.Abs(s) + .16 * Math.Sin(Tau * 3 * ph[j])) * amp[j]; if (j % 4 < 2) { l += v; r += v * .45; } else { r += v; l += v * .45; } }
            double e = Math.Min(1, (i - a) / (.4 * SR)) * Math.Min(1, (z - i) / (.02 * SR)); b.L[i] = l * e * .2; b.R[i] = r * e * .2;
        }
        return b;
    }
    // Moving air: a lift shaft, or the wind on the way down. Tone is the middle of it in Hz.
    public Buf Air(double from, double to, Env tone) {
        Buf b = new Buf(N); int a = At(from * Per), z = Math.Min(N, At(to * Per));
        for (int c = 0; c < 2; c++) { Random rnd = new Random(101 + c); Svf p = new Svf(), q = new Svf(); double g = 0, w = 0; for (int i = a; i < z; i++) { if (i % 32 == 0) { w += (Nz(rnd) - w) * .012; double f = tone.At(Bar(i)) * (1 + 2.2 * w); p.Set(f, 1.3); q.Set(f * 2.7, 2); g = 1 + 5 * w; } double x = Nz(rnd), e = Math.Min(1, (i - a) / (.8 * SR)) * Math.Min(1, (z - i) / (.03 * SR)); p.Run(x); q.Run(x); (c == 0 ? b.L : b.R)[i] = (p.Bp + q.Bp * .3) * Math.Max(.1, g) * e; } }
        return b;
    }
    // Worn tape: pitch that sways, sound that drops away for a moment. Both 0 to 1 over bars.
    public Buf Tape(Buf x, Env wow, Env drop) {
        Buf o = new Buf(N); Random rnd = new Random(103); double p1 = 0, p2 = .3, gone = 1, want = 1, slow = 0, sway = 0, sway2 = 0;
        for (int i = 0; i < N; i++) {
            if (i % 64 == 0) { double d = drop.At(Bar(i)); if (rnd.NextDouble() < d * .006) want = .08 + .4 * rnd.NextDouble(); else if (rnd.NextDouble() < .016) want = 1; slow += (Nz(rnd) - slow) * .004; }
            sway += (Math.Max(-1, Math.Min(1, slow * 14)) - sway) * .00012; sway2 += (sway - sway2) * .00012; // smoothed twice, or the tape crackles
            gone += (want - gone) * .0012; double w = wow.At(Bar(i)); p1 += .43 / SR; p2 += 6.1 / SR; double back = 40 + w * SR * (.011 * (1 + Math.Sin(Tau * p1)) + .00022 * (1 + Math.Sin(Tau * p2)) + .02 * (1 + sway2)); int k = (int)back; double f = back - k; if (i - k - 1 < 0) continue;
            o.L[i] = (x.L[i - k] * (1 - f) + x.L[i - k - 1] * f) * gone; o.R[i] = (x.R[i - k] * (1 - f) + x.R[i - k - 1] * f) * gone;
        }
        return o;
    }
    // Plays a stretch of bars backwards.
    public Buf Backwards(Buf x, double from, double to) { int a = At(from * Per), n = Math.Min(N, At(to * Per)) - a; Array.Reverse(x.L, a, n); Array.Reverse(x.R, a, n); return x; }
}
