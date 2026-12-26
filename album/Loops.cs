// Cuts the album into the music the game plays: six loops per track that fade in and out with the fighting.
//   kick, bass, tops, clap   the machine
//   dark                     sneaking: pluck, pad and whatever haunts that track
//   lead                     fighting: twice as long as the rest, so the tune only comes round every other time
// Notes come from songs/, so a change there reaches the album and the game. Run by tools/make_audio.ps1.
using System;
using System.Collections.Generic;
using System.IO;
using System.Threading.Tasks;

public static class Loops {
    const int R = Rig.R;
    // What the tracks built on a straight four have in common.
    class Score {
        public string Name; public double Bpm; public int Root, Low; public int[] Bass, Alt, Arp, Acid, Stab, Roots = { 0, 0, 0, 0 }; public int[][] Chords, Tune;
        public double Open = 1, Fade = 6.6, Drive = 3.1; public Action<Rig, int> Dark, Lead, Tops;
    }

    public static void Render(string dir, string only) {
        List<Action> all = new List<Action>(); foreach (Score k in Straights()) { Score t = k; if (Want(only, t.Name)) all.Add(delegate { Straight(dir, t); }); }
        all.Add(delegate { Bell(dir, only); }); all.Add(delegate { Knocks(dir, only); }); all.Add(delegate { Title(dir, only); }); all.Add(delegate { Hold(dir, only); }); all.Add(delegate { if (Want(only, "writtenoff")) WrittenOff.Render(dir, true); });
        Parallel.ForEach(all, new ParallelOptions { MaxDegreeOfParallelism = 3 }, delegate (Action a) { a(); });
    }
    static bool Want(string only, string name) { return only == "" || only == name; }

    // One layer. Bars is its length; unit is the shortest layer of the track, and all lengths are whole multiples of it to the sample.
    static void Cut(string dir, string track, string stem, double bpm, int bars, int unit, bool mono, Action<Rig, int> write) {
        Song s = new Song(bpm, bars * 2, .2); Rig r = new Rig(s); write(r, bars * 2);
        s.Loop(Path.Combine(dir, track + "_" + stem + ".wav"), s.At(bars * 4), (int)Math.Round(s.Beat * 4 * unit) * (bars / unit), mono);
    }
    // Automation that swings from lo to hi and back every so many bars.
    static Env Wave(int bars, double period, double lo, double hi) { string s = "0 " + lo.ToString("0.###"); for (double b = period / 2; b <= bars + period; b += period / 2) s += ", " + b.ToString("0.##") + " " + ((int)Math.Round(b / (period / 2)) % 2 == 1 ? hi : lo).ToString("0.###"); return new Env(s); }
    // A gain that is up only for the second half of every sixteen bars.
    static string Late(int bars, double first, double second) { List<string> s = new List<string>(); for (int b = 0; b < bars; b += 16) { s.Add(b + " " + first); s.Add((b + 8) + " " + first); s.Add((b + 8) + " " + second); s.Add((b + 16) + " " + second); } return string.Join(", ", s); }

    static int[][] Up(int[][] chords) { int[][] o = new int[chords.Length][]; for (int i = 0; i < o.Length; i++) { o[i] = (int[])chords[i].Clone(); for (int j = 0; j < o[i].Length; j++) o[i][j] += 12; } return o; } // an octave higher

    static void Kicks(Rig r, int bars, Score k) {
        for (int bar = 0; bar < bars; bar++) { bool fill = bar % 8 == 7; r.Four("kick", bar, k.Low, fill ? 12 : 16); if (fill) { r.Hit("kick", bar * 4 + 2.5, .5, k.Low, 1); r.Hit("kick", bar * 4 + 3.5, .5, k.Low, 1); } }
        r.S.Duck(r["kick"]);
    }
    static void Straight(string dir, Score k) {
        Cut(dir, k.Name, "kick", k.Bpm, 8, 8, true, delegate (Rig r, int n) { Kicks(r, n, k); r.Put("kick", "", 0, delegate { return r.S.Kick(r["kick"], k.Fade, k.Drive, .8); }); });
        Cut(dir, k.Name, "bass", k.Bpm, 8, 8, true, delegate (Rig r, int n) {
            Kicks(r, n, k); for (int bar = 0; bar < n; bar++) { int[] p = (int[])(bar % 4 == 3 ? k.Alt : k.Bass).Clone(); for (int q = 0; q < 16; q++) if (p[q] == 0) p[q] = k.Roots[bar % 8 / 2]; r.Roll("bass", bar, k.Root, p, 16); }
            r.Put("bass", "", 0, delegate { return r.S.RollBass(r["bass"], new Env("0 " + k.Open)); }); });
        Cut(dir, k.Name, "tops", k.Bpm, 8, 8, false, delegate (Rig r, int n) { Kicks(r, n, k); for (int bar = 0; bar < n; bar++) { r.Tops(bar, true); if (bar % 8 > 3) r.Shaker(bar); } r.Put("hats", "", 0, delegate { return r.S.Hats(r["hats"]); }); if (k.Tops != null) k.Tops(r, n); });
        Cut(dir, k.Name, "clap", k.Bpm, 8, 8, false, delegate (Rig r, int n) {
            Kicks(r, n, k); for (int bar = 0; bar < n; bar++) { r.Claps(bar); r.Toms(bar); if (bar % 8 == 7) r.SnareRoll(bar + .25, .75, .15, .75); }
            r.Put("clap", "", 0, delegate { return r.S.Claps(r["clap"]); }); r.Put("toms", "", 0, delegate { return r.S.Toms(r["toms"]); }); r.Put("snare", "", -1, delegate { return r.S.Snare(r["snare"]); }); });
        Cut(dir, k.Name, "dark", k.Bpm, 8, 8, false, delegate (Rig r, int n) {
            Kicks(r, n, k); for (int bar = 0; bar < n; bar++) { r.Steps("pluck", bar, k.Root + 24, k.Arp, 1, 0, 9); if (bar % 2 == 0) r.Chord("pad", bar, 2, k.Root + 24, k.Chords[bar % 8 / 2], .9); }
            r.Put("pluck", "", 0, delegate { return r.S.Pluck(r["pluck"], Wave(n, 8, 420, 1050)); }); r.Put("pad", "", 0, delegate { return r.S.Pad(r["pad"], Wave(n, 8, 450, 850), .25, .3, .8); }); if (k.Dark != null) k.Dark(r, n); });
        Cut(dir, k.Name, "lead", k.Bpm, 16, 8, false, delegate (Rig r, int n) {
            Kicks(r, n, k);
            for (int bar = 0; bar < n; bar++) {
                int p = bar % 8, c = p / 2; if (k.Acid != null) r.Steps("acid", bar, k.Root + 12, k.Acid, 1.04, 3, 6, 11, 14); foreach (int q in k.Stab) r.Chord("stabs", bar + q / 16.0, .06, k.Root + 24, k.Chords[c], q == k.Stab[0] ? 1 : .8); r.Clock(bar, p, k.Root + 48, k.Tune[c]);
            }
            if (k.Acid != null) r.Put("acid", Late(n, 0, -2), 0, delegate { return r.S.Acid(r["acid"], Wave(n, 16, .4, 1)); });
            r.Put("stabs", Late(n, 0, -2), 0, delegate { return r.S.Stabs(r["stabs"], 8, 5200); }); r.Put("clock", Late(n, -3, 0), 0, delegate { return r.S.Tine(r["clock"], 3.01, 1.5, 13, 7); });
            k.Lead(r, n); });
    }
    // The tune in the second half of every sixteen bars, on the synth and the voice on the line.
    static void Sing(Rig r, int n, Score k, params int[] octaves) {
        for (int from = 8; from < n; from += 16) for (int i = 0; i < 4; i++) { r.Tune("lead", from + i * 2, k.Root + octaves[i], k.Tune[i], 1, 1); r.Tune("caller", from + i * 2, k.Root + 36, k.Tune[i], 1, 1); }
        r.Put("lead", "", 0, delegate { return r.S.Lead(r["lead"], .03, new Env("0 .6"), .7, 2.4); }); r.Put("caller", "", -1, delegate { return r.S.Caller(r["caller"], .045, new Env("0 .8")); });
    }
    // Four quick notes and a gap, for the bars before the tune proper.
    static void Hint(Rig r, int bar, int root, int[] tune, double vel) { double[] at = { 0, .75, 1.5, 2 }, len = { .6, .6, .4, 1.1 }; for (int i = 0; i < 4; i++) r.Hit("lead", bar * 4 + at[i], len[i], root + tune[i], i == 3 ? vel : vel * .8); }

    static List<Score> Straights() {
        List<Score> all = new List<Score>();
        all.Add(new Score { Name = "closing", Bpm = 128, Root = Closing.F, Low = Closing.F, Bass = Closing.Bass, Alt = Closing.BassAlt, Arp = Closing.Arp, Acid = Closing.Acid, Stab = Closing.Stab, Chords = Closing.Chords, Tune = Closing.Tune,
            Dark = delegate (Rig r, int n) { for (int bar = 4; bar < n; bar += 8) r.Tune("murmur", bar, Closing.F + 36, Closing.Tune[0], 1, 1); r.Put("murmur", "", 2, delegate { return r.S.Caller(r["murmur"], .06, new Env("0 .2")); }); },
            Lead = delegate (Rig r, int n) { for (int from = 0; from < n; from += 16) for (int b = 4; b < 8; b++) Hint(r, from + b, Closing.F + 36, Closing.Tune[b / 2], .75); Sing(r, n, all[0], 36, 36, 36, 36); } });
        all.Add(new Score { Name = "hostile", Bpm = 134, Root = Hostile.E, Low = Hostile.E + 7, Fade = 7, Drive = 3.6, Open = 1.1, Bass = Hostile.Bass, Alt = Hostile.BassAlt, Arp = Hostile.Arp, Acid = Hostile.Acid, Stab = Hostile.Stab, Chords = Hostile.Chords, Tune = Hostile.Tune,
            Dark = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar += 2) for (int q = 0; q < 4; q++) r.Hit("knock", bar * 4 + Hostile.Blows[q] / 4.0, .3, 0, q == 3 ? 1 : .8); Strip b = r.Put("knock", "", -5, delegate { return r.S.Knock(r["knock"]); }); b.Eq = "H 60 0 0.7; L 900 0 0.7"; b.Hall = .5; },
            Lead = delegate (Rig r, int n) {
                for (int bar = 0; bar < n; bar += 2) { foreach (int q in Hostile.Blows) r.Chord("stabs", bar + q / 16.0, .1, Hostile.E + 24, Hostile.Chords[bar % 8 / 2], 1); if (bar % 16 < 8) { r.Hit("siren", bar * 4, 3.9, Hostile.E + 36, .9); r.Hit("siren", bar * 4 + 4, 3.9, Hostile.E + 42, .9); } }
                Strip s = r.Put("siren", "", 0, delegate { return r.S.Lead(r["siren"], .32, Wave(n, 16, .3, .9), .2, 3); }); s.Eq = "H 400 0 0.7; p 3000 -3 1.0"; s.Lufs = -28; s.Hall = .3; s.Pump = .4; Sing(r, n, all[1], 48, 48, 48, 48); } });
        all.Add(new Score { Name = "parachute", Bpm = 130, Root = GoldenParachute.G, Low = GoldenParachute.G, Roots = GoldenParachute.Roots, Bass = GoldenParachute.Bass, Alt = GoldenParachute.BassAlt, Arp = GoldenParachute.Arp, Acid = GoldenParachute.Acid, Stab = GoldenParachute.Stab, Chords = GoldenParachute.Chords, Tune = GoldenParachute.Tune,
            Dark = delegate (Rig r, int n) { r.Put("fall", "", 0, delegate { return r.S.Fall(0, n, GoldenParachute.G, new Env("0 3")); }); },   // three semitones a bar: two octaves a loop, so it joins up
            Lead = delegate (Rig r, int n) { for (int bar = 1; bar < n; bar += 2) for (int i = 0; i < 6; i++) r.Hit("keys", bar * 4 + 2.5 + i / 4.0, .3, GoldenParachute.G + 48 + GoldenParachute.Down[i], .8 - i * .06); r.Put("keys", "", -3, delegate { return r.S.Tine(r["keys"], 2, 1.2, 3.5, 1.3); }); Sing(r, n, all[2], 48, 48, 36, 36); } });
        all.Add(new Score { Name = "misstatement", Bpm = 118, Root = Misstatement.D, Low = Misstatement.D + 7, Fade = 7, Drive = 2.7, Open = .9, Roots = new int[] { 0, 8, 5, 7 }, Bass = Misstatement.Bass, Alt = Misstatement.BassAlt, Arp = Misstatement.Arp, Stab = new int[] { 6, 3, 11, 14 }, Chords = Up(Misstatement.Chords), Tune = Misstatement.Tune,
            Tops = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) { double b = bar * 4; for (int q = 0; q < 4; q++) r.Hit("ticker", b + q * .75, .05, 0, .75); r.Hit("ticker", b + 3.25, .1, 1, 1); } r.Put("ticker", "", 3, delegate { return r.S.Ticker(r["ticker"]); }); },
            Dark = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) for (int q = 0; q < 16; q++) { int k = Array.IndexOf(Misstatement.At, (bar % 8 * 16 + q) % 15); if (k >= 0) r.Hit("piano", bar * 4 + q / 4.0, 1.4, Misstatement.D + 36 + Misstatement.Figure[bar % 8 / 2][k], k == 0 ? .62 : .46); } r.Put("piano", "", 2, delegate { return r.S.Piano(r["piano"], .35); }); },
            Lead = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar += 2) { int i = bar % 8 / 2; r.Tune("piano", bar, Misstatement.D + 48, Misstatement.Tune[i], .95, 1); r.Tune("piano", bar, Misstatement.D + 60, Misstatement.Tune[i], .6, 1); } for (int bar = 0; bar < n; bar++) r.Steps("pluck", bar, Misstatement.D + 24, Misstatement.Arp, 1, 0, 8); r.Put("piano", "", 1.5, delegate { return r.S.Piano(r["piano"], .3); }); r.Put("pluck", "", 0, delegate { return r.S.Pluck(r["pluck"], Wave(n, 16, 800, 1500)); }); Sing(r, n, all[3], 36, 36, 36, 36); } });
        // Floor 11: the only place in the game where the tune gets its fifth note
        all.Add(new Score { Name = "fifth", Bpm = 128, Root = FifthSignature.F, Low = FifthSignature.F, Open = 1.15, Roots = FifthSignature.HomeRoots, Bass = FifthSignature.Plain, Alt = FifthSignature.Plain, Arp = FifthSignature.Bright, Stab = FifthSignature.Stab, Chords = FifthSignature.Home, Tune = FifthSignature.HomeTune,
            Dark = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar += 2) { r.Chord("choir", bar, 2, FifthSignature.F + 36, FifthSignature.Home[bar % 8 / 2], .9); FifthSignature.Five(r, "piano", bar, FifthSignature.F + 48, bar % 8 / 2, .8); } r.Put("choir", "", 1, delegate { return r.S.Choir(r["choir"], new Env("0 .4"), .5, .5); }); r.Put("piano", "", 1, delegate { return r.S.Piano(r["piano"], .35); }); },
            Lead = delegate (Rig r, int n) {
                for (int bar = 0; bar < n; bar += 2) { int i = bar % 8 / 2; bool late = bar % 16 >= 8; FifthSignature.Five(r, "lead", bar, FifthSignature.F + (late ? 48 : 36), i, 1); FifthSignature.Five(r, "caller", bar, FifthSignature.F + 36, i, 1); if (late) FifthSignature.Five(r, "keys", bar, FifthSignature.F + 48, i, .8); }
                r.Put("lead", "", 0, delegate { return r.S.Lead(r["lead"], .03, new Env("0 .7"), .7, 2.3); }); r.Put("caller", "", -1, delegate { return r.S.Caller(r["caller"], .045, new Env("0 .9")); }); r.Put("keys", "", -3, delegate { return r.S.Tine(r["keys"], 1, 1.4, 3, 1.1); }); } });
        return all;
    }

    // The Broker's shuffle: twelve steps to the bar.
    static void Bell(string dir, string only) {
        if (!Want(only, "bell")) return; const double T = OpeningBell.T; const int E = OpeningBell.E;
        Action<Rig, int> kicks = delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) { bool gap = bar % 8 == 7; for (int q = 0; q < (gap ? 3 : 4); q++) r.Hit("kick", bar * 4 + q, .5, E - 12, 1); if (gap) r.Hit("kick", bar * 4 + 3 + 2 * T, .4, E - 12, .9); else if (bar % 2 == 1) r.Hit("kick", bar * 4 + 11 * T, .3, E - 12, .8); } r.S.Duck(r["kick"]); };
        Action<string, int, bool, Action<Rig, int>> cut = delegate (string stem, int bars, bool mono, Action<Rig, int> w) { Cut(dir, "bell", stem, 124, bars, 8, mono, delegate (Rig r, int n) { r.S.EchoBeats = 2 * T; r.S.EchoBack = .4; kicks(r, n); w(r, n); }); };
        cut("kick", 8, true, delegate (Rig r, int n) { r.Put("kick", "", 0, delegate { return r.S.Kick(r["kick"], 7, 3.4, .6); }); });
        cut("bass", 8, true, delegate (Rig r, int n) {   // the riff, then under the chorus chords
            for (int bar = 0; bar < n; bar++) { int c = bar % 8, k = E + OpeningBell.Roots[c]; double b = bar * 4; if (c < 2) { foreach (double[] x in OpeningBell.Riff[c]) r.Hit("growl", b + x[0] * T, x[1] * T, E + x[2], x[0] % 3 == 2 ? .5 : 1); continue; } int[] at = { 0, 2, 3, 5, 6, 8, 9, 11 }, up = { 0, 0, 0, 12, 0, 0, 7, 12 }; for (int i = 0; i < 8; i++) r.Hit("growl", b + at[i] * T, (at[i] % 3 == 0 ? 1.7 : .75) * T, k + up[i], at[i] % 3 == 0 ? .9 : .5); }
            r.Put("growl", "", 0, delegate { return r.S.Growl(r["growl"], Wave(n, 8, .5, .85), .85); }); });
        cut("tops", 8, false, delegate (Rig r, int n) {
            Random rnd = new Random(7); bool[] punch = new bool[48]; for (int i = 0; i < 48; i++) punch[i] = rnd.NextDouble() < .62;
            for (int bar = 0; bar < n; bar++) { for (int q = 0; q < 24; q++) if (punch[bar % 2 * 24 + q]) r.Hit("ticker", bar * 4 + q * T / 2, .05, 0, q % 6 == 4 ? 1 : q % 2 == 0 ? .7 : .4); for (int q = 0; q < 12; q++) if (q % 3 != 1) r.Hit("hats", bar * 4 + q * T, .1, q % 3 == 2 ? 1 : 0, q % 3 == 2 ? .8 : .4); }
            r.Put("hats", "", 0, delegate { return r.S.Hats(r["hats"]); }); r.Put("ticker", "", 1, delegate { return r.S.Ticker(r["ticker"]); }); });
        cut("clap", 8, false, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { double b = bar * 4; bool gap = bar % 8 == 7; for (int q = 1; q < 4; q += 2) { if (gap && q == 3) continue; r.Hit("back", b + q, .3, 0, 1); r.Hit("clap", b + q, .2, 0, 1); } if (bar % 4 == 3) r.Hit("back", b + 8 * T, .3, 0, .45); for (int q = 0; q < 4; q++) r.Hit("stomp", b + q, .3, 0, q % 2 == 0 ? .8 : 1); if (gap) for (int q = 6; q < 12; q++) r.Hit("toms", b + q * T, .2, 170 - (q - 6) * 17, .7 + (q - 6) * .06); }
            Strip k = r.Put("back", "", 0, delegate { Buf a = r.S.Bat(r["back"]), c = r.S.Snare(r["back"]); for (int i = 0; i < r.S.N; i++) { a.L[i] = a.L[i] * .8 + c.L[i] * .7; a.R[i] = a.R[i] * .8 + c.R[i] * .7; } return a; }); k.Lufs = -22; k.Room = .55; k.Hall = .08;
            Strip t = r.Put("stomp", "", 0, delegate { return r.S.Stomps(r["stomp"]); }); t.Eq = "H 90 0 0.7; p 250 -2 1.0"; t.Lufs = -28; t.Room = .6; t.Hall = .15; r.Put("clap", "", -1.5, delegate { return r.S.Claps(r["clap"]); }); r.Put("toms", "", 4, delegate { return r.S.Toms(r["toms"]); }); });
        cut("dark", 8, false, delegate (Rig r, int n) {   // an empty stadium with somebody still at the organ
            for (int from = 0; from < n; from += 8) OpeningBell.Hook(r["far"], from, E, 2, 1, .8); for (int bar = 0; bar < n; bar++) { r.Chord("pad", bar, 1, E + 12, new int[] { 0, 7, 12 }, .9); if (bar % 4 != 3) foreach (int q in new int[] { 2, 5, 8, 11 }) foreach (int x in new int[] { 12, 15, 19 }) r.Hit("comp", bar * 4 + q * T, .55 * T, E + x, .7); }
            Strip f = r.Put("far", "", 0, delegate { return r.S.Organ(r["far"], "008806000", .9, .3, new Env("0 .8")); }); f.Eq = "H 260 0 0.7; L 2200 0 0.7"; f.Lufs = -26; f.Hall = .9; Strip c = r.Put("comp", "", 0, delegate { return r.S.Organ(r["comp"], "808800000", 3, 1, new Env("0 1.1")); }); c.Eq = "H 260 0 0.7; p 500 -2 0.9"; c.Lufs = -30; c.Room = .4; c.Echo = .2; c.Pump = .2;
            r.Put("pad", "", 0, delegate { return r.S.Pad(r["pad"], Wave(n, 8, 380, 650), .2, .2, .8); }); Strip p = r.Put("pit", "", 0, delegate { return r.S.Pit(0, n, new Env("0 22")); }); p.Eq = "H 250 0 0.7; h 4000 -5 0.7"; p.Lufs = -36; p.Hall = .6; p.Room = .4; });
        cut("lead", 16, false, delegate (Rig r, int n) {
            for (int from = 0; from < n; from += 16) { OpeningBell.Hook(r["organ"], from, E, 2, 2, 1); OpeningBell.Hook(r["organ"], from + 8, E, 2, 2, 1); OpeningBell.Hook(r["brass"], from + 8, E, 3, 0, 1); }
            for (int bar = 0; bar < n; bar++) { if (bar % 2 == 1) { r.Hit("hey", bar * 4 + 2, .4, 0, 1); if (bar % 8 == 7) r.Hit("hey", bar * 4 + 3, .4, 0, .85); } if (bar % 16 >= 8) for (int q = 0; q < 12; q++) { int k = (bar % 8 * 12 + q) % 5; if (k < 4) r.Hit("clock", bar * 4 + q * T, .8 * T, E + 36 + OpeningBell.Tune[bar % 8 / 2][k], k == 0 ? 1 : .7); } }
            Strip o = r.Put("organ", "", 0, delegate { return r.S.Organ(r["organ"], "888800006", 2.6, .5, new Env("0 6.4")); }); o.Eq = "H 180 0 0.7; p 420 -2 0.9; p 2800 1 1.0"; o.Lufs = -20.5; o.Pump = .3; o.Room = .25; o.Hall = .16;
            Strip h = r.Put("hey", "", 0, delegate { return r.S.Shout(r["hey"], 18); }); h.Eq = "H 260 0 0.7; p 1000 1 1.0; p 2800 1.5 1.0"; h.Lufs = -22; h.Room = .7; h.Hall = .4; r.Put("clock", "", 0, delegate { return r.S.Tine(r["clock"], 3.01, 1.6, 12, 6); });
            Strip b = r.Put("brass", "", 0, delegate { return r.S.Lead(r["brass"], .02, new Env("0 .7"), .5, 2.6); }); b.Eq = "H 260 0 0.7; p 400 -2 0.9; h 6000 2 0.7"; b.Lufs = -23.5; b.Pump = .3; b.Hall = .2; b.Echo = .2; });
    }

    // The Collector: beats two and four arrive late, behind the bad leg.
    static void Knocks(string dir, string only) {
        if (!Want(only, "repossession")) return; const int A = Repossession.A; const double Late2 = .055; int[][] ch = Repossession.Chords, tune = Repossession.Tune;
        Action<string, int, bool, Action<Rig, int>> cut = delegate (string stem, int bars, bool mono, Action<Rig, int> w) { Cut(dir, "repossession", stem, 100, bars, 8, mono, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) for (int q = 0; q < 4; q++) if (!(bar % 8 == 7 && q == 3)) r.Hit("kick", bar * 4 + q + (q % 2 == 1 ? Late2 : 0), .5, A, q % 2 == 0 ? 1 : .72); r.S.Duck(r["kick"]); w(r, n); }); };
        cut("kick", 8, true, delegate (Rig r, int n) { r.Put("kick", "", 0, delegate { return r.S.Kick(r["kick"], 5.6, 3.6, .8); }); });
        cut("bass", 8, true, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) r.Roll("bass", bar, A + Repossession.Roots[bar % 8 / 2], bar % 4 == 3 ? Repossession.BassAlt : Repossession.Bass, 16); r.Put("bass", "", 0, delegate { return r.S.RollBass(r["bass"], new Env("0 1")); }); });
        cut("tops", 8, false, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) { r.Tops(bar, true); if (bar % 8 > 3) r.Shaker(bar); for (int q = 1; q < 4; q += 2) r.Hit("drag", bar * 4 + q + Late2, .45, 0, .9); } r.Put("hats", "", 0, delegate { return r.S.Hats(r["hats"]); }); Strip d = r.Put("drag", "", 0, delegate { return r.S.Drag(r["drag"]); }); d.Eq = "H 260 0 0.7; h 6000 -3 0.7"; d.Lufs = -29; d.Room = .4; });
        cut("clap", 8, false, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { for (int q = 1; q < 4; q += 2) { r.Hit("snare", bar * 4 + q + Late2, .3, 0, 1); r.Hit("clap", bar * 4 + q + Late2, .2, 0, 1); } r.Toms(bar); if (bar % 4 == 3) for (int q = 0; q < 4; q++) r.Hit("knock", bar * 4 + q * .75, .3, 0, .8 + q * .06); }
            r.Put("snare", "", 1, delegate { return r.S.Snare(r["snare"]); }); r.Put("clap", "", -1, delegate { return r.S.Claps(r["clap"]); }); r.Put("toms", "", 0, delegate { return r.S.Toms(r["toms"]); }); r.Put("knock", "", 1.5, delegate { return r.S.Knock(r["knock"]); }); });
        cut("dark", 8, false, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { r.Steps("pluck", bar, A + 24, Repossession.Arp, 1, 0, 6, 9); if (bar % 2 == 0) { r.Chord("pad", bar, 2, A + 24, ch[bar % 8 / 2], .9); r.Hit("lungs", bar * 4 + .5, 2.4, 0, 1); r.Hit("lungs", bar * 4 + 3.2, 3.4, 1, 1); } }
            r.Put("pluck", "", 0, delegate { return r.S.Pluck(r["pluck"], Wave(n, 8, 350, 850)); }); r.Put("pad", "", 0, delegate { return r.S.Pad(r["pad"], Wave(n, 8, 400, 750), .3, .3, .8); }); r.Put("lungs", "", 1, delegate { return r.S.Lungs(r["lungs"]); }); });
        cut("lead", 16, false, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { int c = bar % 8 / 2; r.Steps("acid", bar, A + 12, Repossession.Acid, 1.04, 2, 7, 10, 12); r.Clock(bar, bar % 8, A + 48, tune[c]); foreach (int q in new int[] { 0, 3, 10 }) r.Chord("stabs", bar + q / 16.0, .1, A + 24, ch[c], q == 0 ? 1 : .75); if (bar % 2 == 0) { r.Tune("growl", bar, A + 12, tune[c], 1, 1); if (bar % 16 >= 8) { r.Tune("lead", bar, A + 36, tune[c], 1, 1); r.Tune("caller", bar, A + 36, tune[c], 1, 1); } } }
            Strip g = r.Put("growl", "", 1, delegate { return r.S.Growl(r["growl"], new Env("0 .9"), .15); }); g.Eq = "H 120 0 0.7; p 320 -1 1.0"; r.Put("acid", Late(n, 0, -2), -.5, delegate { return r.S.Acid(r["acid"], Wave(n, 16, .4, .95)); }); r.Put("stabs", Late(n, 0, -1), 0, delegate { return r.S.Stabs(r["stabs"], 5.5, 4200); }); r.Put("clock", Late(n, -3, 0), 0, delegate { return r.S.Tine(r["clock"], 3.01, 1.6, 13, 7); });
            r.Put("lead", "", 0, delegate { return r.S.Lead(r["lead"], .05, new Env("0 .65"), .5, 3); }); r.Put("caller", "", -1, delegate { return r.S.Caller(r["caller"], .07, new Env("0 .8")); }); });
    }

    // Title screen. The machine idles in five-bar loops under four five-bar phrases of the tune. No claps.
    static void Title(string dir, string only) {
        if (!Want(only, "whereas")) return; const int F = Whereas.F; int[][] tune = Whereas.Tune;
        Action<string, int, bool, Action<Rig, int>> cut = delegate (string stem, int bars, bool mono, Action<Rig, int> w) { Cut(dir, "whereas", stem, 92, bars, 5, mono, delegate (Rig r, int n) { r.S.HallTime = 4; for (int bar = 0; bar < n; bar++) { r.Hit("kick", bar * 4, .5, F, 1); if (bar % 5 != 4) r.Hit("kick", bar * 4 + 2.5, .5, F, .6); } r.S.Duck(r["kick"]); w(r, n); }); };
        cut("kick", 5, true, delegate (Rig r, int n) { Strip k = r.Put("kick", "", 0, delegate { return r.S.Kick(r["kick"], 5.6, 2.4, .9); }); k.Room = .1; });
        cut("bass", 5, true, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) r.Roll("bass", bar, F, Whereas.Bass, bar % 5 == 4 ? 12 : 16); r.Put("bass", "", 0, delegate { return r.S.RollBass(r["bass"], new Env("0 .55")); }); });
        cut("tops", 5, false, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar++) r.Tops(bar, false); r.Put("hats", "", 0, delegate { return r.S.Hats(r["hats"]); }); });
        cut("dark", 20, false, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { int c = bar / 5 % 4; r.Steps("pluck", bar, F + 24, Whereas.Arp, 1, 0, 9); if (bar % 5 == 0) { r.Chord("pad", bar, 5, F + 24, Whereas.Chords[c], .9); r.Chord("choir", bar, 5, F + 36, Whereas.Chords[c], .9); r.Hit("sub", bar * 4, 19, F + 12 + Whereas.Roots[c], 1); } }
            r.Put("pluck", "", -1, delegate { return r.S.Pluck(r["pluck"], Wave(n, 20, 350, 950)); }); r.Put("pad", "", 2, delegate { return r.S.Pad(r["pad"], Wave(n, 10, 450, 1100), 1.2, .8, .8); }); r.Put("choir", "", -1, delegate { return r.S.Choir(r["choir"], Wave(n, 20, .05, .5), 1, .8); }); r.Put("sub", "", 0, delegate { return r.S.Pad(r["sub"], new Env("0 160"), .8, .5, .7); }); r.Put("air", "", -2, delegate { return r.S.Air(0, n, new Env("0 420")); }); });
        cut("lead", 20, true, delegate (Rig r, int n) {
            for (int bar = 0; bar < n; bar++) { int c = bar / 5 % 4, k = bar % 5; if (k < 4) { r.Hit("caller", bar * 4, 3.8, F + 36 + tune[c][k], k == 3 ? 1 : .85); r.Hit("keys", bar * 4, 3.8, F + 36 + tune[c][k], .8); } else if (c % 2 == 1) r.Dial(r.Blips, "7014", bar * 4 + 1, .5, .3, 1); }
            Strip v = r.Put("caller", "", 0, delegate { return r.S.Caller(r["caller"], .09, Wave(n, 20, .05, .4)); }); v.Hall = .55; r.Put("keys", "", -5, delegate { return r.S.Tine(r["keys"], 1, 1.4, 3, .9); }); r.Put("blips", "", 0, delegate { return r.S.Line(r.Blips, null, 0, 0, 0); }); });
    }

    // Lift calls. Hold music on the lead, the shaft on dark, and the next floor at 120 on kick and bass: three beats to the hold music's two.
    static void Hold(string dir, string only) {
        if (!Want(only, "hold")) return; const int F = PleaseHold.F;
        Action<string, bool, Action<Rig, int>> cut = delegate (string stem, bool mono, Action<Rig, int> w) { Cut(dir, "hold", stem, 80, 8, 8, mono, delegate (Rig r, int n) { for (int k = 0; k < n * 6; k++) r.Hit("kick", k * 2 / 3.0, .3, F, 1); r.S.Duck(r["kick"]); w(r, n); }); };
        cut("kick", true, delegate (Rig r, int n) { r.S.MasterLow = Env.Sweep("0 210"); r.Put("kick", "", 0, delegate { return r.S.Kick(r["kick"], 6.6, 3.1, .6); }); });
        cut("bass", true, delegate (Rig r, int n) { r.S.MasterLow = Env.Sweep("0 320"); for (int k = 0; k < n * 24; k++) { int x = PleaseHold.Bass[k % 16]; if (x != R) r.Hit("bass", k / 6.0, .13, F + x, k % 4 == 2 ? 1 : .62); } r.Put("bass", "", 0, delegate { return r.S.RollBass(r["bass"], new Env("0 .9")); }); });
        cut("dark", false, delegate (Rig r, int n) { for (int bar = 0; bar < n; bar += 8) r.Chord("pad", bar, 8, F + 12, new int[] { 0, 7, 12 }, .9); Strip a = r.Put("air", "", 3, delegate { return r.S.Air(0, n, new Env("0 240")); }); a.Eq = "H 90 0 0.7"; Strip p = r.Put("pad", "", 0, delegate { return r.S.Pad(r["pad"], new Env("0 300"), 1, 1, .7); }); p.Pump = 0; });
        cut("lead", false, delegate (Rig r, int n) { PleaseHold.Music(r, 0, n, false); Strip h = r.Put("hold", "", 0, delegate { return PleaseHold.Tape(r, new Env("0 .22"), new Env("0 .03")); }); h.Eq = PleaseHold.Phone; h.Lufs = -22; h.Width = .4; h.Hall = .06; r.Put("phone", "", -8, delegate { return r.S.Line(r.Phone, null, 0, 0, 0); }).Post = false; });
    }
}
