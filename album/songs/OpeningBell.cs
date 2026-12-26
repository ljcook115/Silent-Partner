// Track 7, "Opening Bell". The Broker's theme: E minor, then F minor. A shuffle at 124 bpm, twelve steps to the bar.
// Steps are thirds of a beat, so 0 3 6 9 are the beats and 2 5 8 11 are the short, late notes that make it swagger.
using System;
using System.Collections.Generic;

public static class OpeningBell {
    internal const double T = 1 / 3.0; internal const int E = 40; // one step, in beats; E2
    // Riff, four bars: step, length, semitones above E
    internal static readonly double[][][] Riff = {
        new double[][] { new double[] { 0, 1.7, 0 }, new double[] { 2, .8, 0 }, new double[] { 3, 1.7, 3 }, new double[] { 5, .8, 0 }, new double[] { 6, 2.6, 5 }, new double[] { 9, 1.7, 3 }, new double[] { 11, .8, 0 } },
        new double[][] { new double[] { 0, 1.4, 0 }, new double[] { 5, .8, 0 }, new double[] { 6, 1.7, 6 }, new double[] { 8, .8, 5 }, new double[] { 9, 1.7, 3 }, new double[] { 11, .8, 1 } },
        new double[][] { new double[] { 0, 1.7, 0 }, new double[] { 2, .8, 0 }, new double[] { 3, 1.7, 3 }, new double[] { 5, .8, 0 }, new double[] { 6, 2.6, 5 }, new double[] { 9, .8, 6 }, new double[] { 10, .8, 5 }, new double[] { 11, .8, 3 } },
        new double[][] { new double[] { 0, 1.7, 0 }, new double[] { 2, .8, 0 }, new double[] { 3, 1.7, -2 }, new double[] { 5, .8, -2 }, new double[] { 6, 1.7, 1 }, new double[] { 8, 1.6, 1 } } };
    // Chorus, eight bars: chord notes above E and the bass note under each bar. Em, C, Am, F to B7.
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { 0, 3, 7 }, new int[] { 8, 0, 3 }, new int[] { 8, 0, 3 }, new int[] { 5, 8, 0 }, new int[] { 5, 8, 0 }, new int[] { 1, 5, 8 }, new int[] { 7, 11, 2, 5 } };
    internal static readonly int[] Roots = { 0, 0, -4, -4, 5, 5, 1, 7 };
    internal static readonly int[][] Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 1 } }; // the same four holes as Closing

    static bool In(int bar, int from, int to) { return bar >= from && bar < to; }
    // Chord notes just under a melody note, the way an organist fills out a tune with one hand.
    public static List<int> Under(int top, int key, int[] chord, int count) { List<int> l = new List<int>(); for (int n = top - 3; n > top - 20 && l.Count < count; n--) foreach (int c in chord) if (((n - key - c) % 12 + 12) % 12 == 0) { l.Add(n); n -= 2; break; } return l; }
    internal static void Hook(List<Note> to, int bar, int key, int octave, int fill, double vel) {
        double[] at = { 0, 3, 6, 9 }, len = { 2.6, 2.6, 2.6, 8 };
        for (int p = 0; p < 4; p++) for (int i = 0; i < 4; i++) { int top = key + octave * 12 + Tune[p][i]; double b = (bar + p * 2) * 4 + at[i] * T; to.Add(new Note(b, len[i] * T, top, vel)); foreach (int n in Under(top, key, Chords[p * 2], fill)) to.Add(new Note(b, len[i] * T, n, vel * .5)); }
    }

    public static void Render(string dir) {
        Song s = new Song(124, 108, 3); s.EchoBeats = 2 * T; s.EchoBack = .4;
        List<Note> kick = new List<Note>(), soft = new List<Note>(), back = new List<Note>(), stomp = new List<Note>(), clap = new List<Note>(), snare = new List<Note>(), hats = new List<Note>(), tick = new List<Note>(), toms = new List<Note>();
        List<Note> growl = new List<Note>(), organ = new List<Note>(), comp = new List<Note>(), far = new List<Note>(), brass = new List<Note>(), choir = new List<Note>(), box = new List<Note>(), hey = new List<Note>(), bell = new List<Note>(), snort = new List<Note>(), tapeTick = new List<Note>(), toll = new List<Note>(), goodbye = new List<Note>(), sub = new List<Note>(), arp = new List<Note>();
        Random rnd = new Random(7); bool[] punch = new bool[48]; for (int i = 0; i < 48; i++) punch[i] = rnd.NextDouble() < .62;

        for (int bar = 0; bar < 104; bar++) {
            double b = bar * 4; int key = bar >= 82 ? E + 1 : E, p = bar % 8; bool chorus = In(bar, 24, 40) || In(bar, 48, 56) || In(bar, 82, 98), verse = In(bar, 8, 24) || In(bar, 40, 48) || In(bar, 98, 104), play = chorus || verse, last = bar >= 82;
            int c = (chorus ? (bar >= 82 ? bar - 82 : bar) : 0) % 8;
            // Stomp
            if (play) {
                bool gap = bar == 23 || bar == 39 || bar == 47 || bar == 97; for (int q = 0; q < 4; q++) if (!(gap && q >= 2)) kick.Add(new Note(b + q, .5, key - 12, 1)); if (bar % 2 == 1 && !gap) kick.Add(new Note(b + 11 * T, .3, key - 12, .8));
                if (bar >= 12) { back.Add(new Note(b + 1, .3, 0, 1)); if (!gap) back.Add(new Note(b + 3, .3, 0, 1)); } if (bar >= 12 && bar % 4 == 3) back.Add(new Note(b + 8 * T, .3, 0, .45));
                if (chorus) { for (int q = 0; q < 4; q++) stomp.Add(new Note(b + q, .3, 0, q % 2 == 0 ? .8 : 1)); clap.Add(new Note(b + 1, .2, 0, 1)); clap.Add(new Note(b + 3, .2, 0, 1)); }
                if (gap) for (int q = 6; q < 12; q++) { toms.Add(new Note(b + q * T, .2, 170 - (q - 6) * 17, .7 + (q - 6) * .06)); snare.Add(new Note(b + q * T, .2, 0, .35 + (q - 6) * .1)); }
                if (bar >= 16) for (int q = 0; q < 12; q++) { if (q % 3 == 1) continue; bool late = q % 3 == 2; hats.Add(new Note(b + q * T, .1, late && chorus ? 1 : 0, late ? .8 : .4)); if (last && q % 3 != 1) hats.Add(new Note(b + q * T, .4, 2, late ? .5 : .9)); }
            }
            if (In(bar, 4, 7)) { foreach (int q in new int[] { 0, 5, 6 }) stomp.Add(new Note(b + q * T, .3, 0, .9)); foreach (int q in new int[] { 3, 9 }) clap.Add(new Note(b + q * T, .2, 0, .7)); }
            // The ticker machine runs all day
            if (In(bar, 0, 6) || In(bar, 14, 24) || In(bar, 32, 47) || In(bar, 52, 56) || In(bar, 78, 81) || In(bar, 90, 104)) for (int q = 0; q < 24; q++) if (punch[(bar % 2) * 24 + q]) tick.Add(new Note(b + q * T / 2, .05, 0, q % 6 == 4 ? 1 : q % 2 == 0 ? .7 : .4)); if (In(bar, 0, 104) && bar % 4 == 3 && (bar < 6 || play)) tick.Add(new Note(b + 11 * T, .1, 1, 1));
            // Bass
            if (verse) foreach (double[] n in Riff[bar % 4]) growl.Add(new Note(b + n[0] * T, n[1] * T, key + n[2], n[0] % 3 == 2 ? .5 : 1));
            if (chorus) { int r = key + Roots[c]; int[] up = { 0, 0, 0, 12, 0, 0, 7, 12 }; int[] at = { 0, 2, 3, 5, 6, 8, 9, 11 }; for (int i = 0; i < 8; i++) growl.Add(new Note(b + at[i] * T, (at[i] % 3 == 0 ? 1.7 : .75) * T, r + up[i], at[i] % 3 == 0 ? .9 : .5)); }
            // Organ chopping on the short notes
            if (In(bar, 16, 24) || In(bar, 40, 47) || In(bar, 98, 104)) foreach (int q in new int[] { 2, 5, 8, 11 }) if (!(bar % 4 == 3 && q > 5)) foreach (int n in bar % 4 == 3 && q > 2 ? new int[] { 13, 17, 20 } : new int[] { 12, 15, 19, 22 }) comp.Add(new Note(b + q * T, .55 * T, key + n, q % 6 == 5 ? .9 : .7));
            if (In(bar, 40, 48) && bar % 2 == 1) { int[] run = { 30, 29, 27, 24, 22, 24 }; for (int i = 0; i < 6; i++) if (bar < 47) organ.Add(new Note(b + (6 + i) * T, .8 * T, key + run[i], .9)); }
            // The crowd shouts in the hole
            if (chorus && bar % 2 == 1) { hey.Add(new Note(b + 2, .4, 0, 1)); if (last || bar % 8 == 7) hey.Add(new Note(b + 3, .4, 0, .85)); } if (verse && bar % 4 == 3 && bar > 11 && bar != 23) hey.Add(new Note(b + 3, .4, 0, .8));
            if (chorus) { foreach (int n in Chords[c]) choir.Add(new Note(b, 3.95, key + 24 + (n % 12), .8)); }
            if (last && chorus) for (int q = 0; q < 12; q++) { int k = ((bar - 82) % 8 * 12 + q) % 5; if (k < 4) arp.Add(new Note(b + q * T, .8 * T, key + 36 + Tune[c / 2][k], k == 0 ? 1 : .7)); }
        }
        // Chorus tunes
        Hook(organ, 24, E, 2, 2, 1); Hook(organ, 32, E, 2, 2, 1); Hook(organ, 48, E, 2, 2, 1); Hook(organ, 82, E + 1, 2, 2, 1); Hook(organ, 90, E + 1, 2, 3, 1);
        Hook(brass, 32, E, 2, 0, .9); Hook(brass, 48, E, 2, 0, .9); Hook(brass, 82, E + 1, 2, 0, 1); Hook(brass, 90, E + 1, 3, 0, 1);
        // Far away at the start: the hook as heard from the car park
        Hook(far, 0, E, 2, 1, .8);

        // Breakdown: the twelve steps regroup into three slow beats of four, and the stomp becomes a fairground waltz
        const double W = 4 * T; List<Note> waltz = new List<Note>(), oom = new List<Note>();
        for (int bar = 58; bar < 74; bar++) {
            double b = bar * 4; int k = (bar - 58) % 8; int[] ch = Chords[k]; int root = E + Roots[k]; bool full = bar >= 66;
            oom.Add(new Note(b, W * .9, root, .9)); for (int beat = 1; beat < 3; beat++) foreach (int n in ch) oom.Add(new Note(b + beat * W, W * .42, E + 12 + (n % 12), .42));
            if (k % 2 == 0) { int[] t = Tune[k / 2]; double[] at = { 0, 2, 3, 4 }, len = { 1.9, .95, .95, .98 }; for (int i = 0; i < 4; i++) { waltz.Add(new Note(b + at[i] * W, len[i] * W, E + 24 + t[i], 1)); if (full) { box.Add(new Note(b + at[i] * W, len[i] * W, E + 36 + t[i], .8)); foreach (int n in Under(E + 24 + t[i], E, ch, 1)) waltz.Add(new Note(b + at[i] * W, len[i] * W, n, .6)); } } }
            if (full) { foreach (int n in ch) choir.Add(new Note(b, 3.95, E + 24 + (n % 12), .9)); soft.Add(new Note(b, .5, E - 12, 1)); soft.Add(new Note(b + .42, .5, E - 12, .5)); }
        }
        // Ballpark build: a step up every bar, twice as busy every few
        for (int bar = 74; bar < 82; bar++) {
            double b = bar * 4; int key = E + 1 + (bar - 74); int[] at = bar < 78 ? new int[] { 0, 3, 6, 9 } : bar < 80 ? new int[] { 0, 2, 3, 5, 6, 8, 9, 11 } : new int[] { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 };
            foreach (int q in at) { if (bar == 81 && q > 7) continue; foreach (int n in new int[] { 12, 16, 19, 22, 24 }) organ.Add(new Note(b + q * T, (bar < 78 ? 1.6 : .7) * T, key + n, .85)); clap.Add(new Note(b + q * T, .2, 0, q % 3 == 0 ? 1 : .7)); if (bar >= 78) snare.Add(new Note(b + q * T, .1, 0, .3 + (bar - 78) * .16)); if (q % 3 == 0) stomp.Add(new Note(b + q * T, .3, 0, 1)); }
            if (bar < 80) for (int q = 0; q < 4; q++) kick.Add(new Note(b + q, .5, E - 12, .9)); sub.Add(new Note(b, bar == 81 ? 2.6 : 3.9, key - 12 + (bar > 77 ? 0 : 12), 1));
        }
        // The exchange bell: one hammer blow on every step, over two bars
        for (int q = 0; q < 17; q++) bell.Add(new Note(28 + q * T, .3, E + 36, q == 0 ? 1 : .8)); for (int q = 0; q < 14; q++) bell.Add(new Note(56 * 4 + q * T, .3, E + 36, q == 0 ? 1 : .8 - q * .03)); foreach (int b in new int[] { 82, 90 }) for (int q = 0; q < 6; q++) bell.Add(new Note(b * 4 + q * T, .3, E + 37, .6 - q * .06));
        snort.Add(new Note(3 * 4 + 1, 1.5, 0, .8)); snort.Add(new Note(3 * 4 + 2.8, 2, 0, 1)); snort.Add(new Note(57 * 4 + 1.2, 1.2, 0, .8)); snort.Add(new Note(57 * 4 + 2.5, 2, 0, 1)); snort.Add(new Note(81 * 4 + 2.95, .95, 0, 1)); snort.Add(new Note(107 * 4 - .6, 1.4, 0, .8)); snort.Add(new Note(107 * 4 + 1.1, 2.2, 0, 1));
        // After the crash
        toll.Add(new Note(104 * 4, 4, E + 25, 1)); double gap2 = .16, x = 104 * 4 + .4; while (x < 106.6 * 4) { tapeTick.Add(new Note(x, .05, 0, .8)); x += gap2; gap2 *= 1.17; } tapeTick.Add(new Note(x, .1, 1, 1));
        for (int i = 0; i < 4; i++) goodbye.Add(new Note(105 * 4 + i * 1.5, i == 3 ? 2.4 : 1.4, E + 25 + Tune[0][i], .9));

        List<Note> rise = new List<Note> { new Note(20 * 4, 16, E + 36, .5), new Note(76 * 4, 23, E + 37, 1) }, boom = new List<Note>(), suck = new List<Note>(); foreach (int b in new int[] { 8, 24, 40, 48, 56, 82, 90 }) boom.Add(new Note(b * 4, 4, 28 + (b >= 82 ? 1 : 0), b == 8 || b == 82 ? 1 : .6)); foreach (int b in new int[] { 16, 24, 32, 40, 48, 56, 90, 98 }) suck.Add(new Note(b * 4, 3, 0, 1));
        s.Ride = new Env("0 -5, 6 -4, 7 -5, 8 -5, 8 -3, 16 -3, 24 -3, 24 -1.6, 40 -1.6, 40 -3, 48 -3, 48 -1.2, 56 -1, 56 -4, 58 -5, 66 -4.5, 74 -4, 81 -2, 82 -2, 82 0, 98 0, 98 -1, 102 -1");
        s.MasterEq = "l 85 -1 0.7; p 260 -1 0.8; h 3500 2.5 0.6; h 9000 2 0.7";
        s.MasterCut = new Env("0 0, 81.66 0, 81.665 -60, 81.997 -60, 81.997 0"); s.StopBar = 102; s.StopBeats = 8; // the market crashes
        List<Note> pushes = new List<Note>(kick); foreach (Note n in soft) pushes.Add(new Note(n.At, n.Len, 0, n.Vel * .4)); s.Duck(pushes);

        s.Add("kick", new Strip { Eq = "H 32 0 0.7; l 52 -2 0.7; p 105 2 1.0; p 320 -3 1.0; h 2500 4 0.7", Lufs = -19.5, Gain = new Env("74 0, 74 -5, 80 -2, 82 -2, 82 0") }, delegate { return s.Kick(kick, 7, 3.4, .6); });
        s.Add("soft", new Strip { Eq = "H 32 0 0.7; L 700 0 0.7", Lufs = -28, Room = .2 }, delegate { return s.Kick(soft, 7, 2, 0); });
        s.Add("back", new Strip { Eq = "H 70 0 0.7; p 220 2 1.0; p 2200 1.5 0.9", Lufs = -22, Room = .55, Hall = .08 }, delegate { Buf a = s.Bat(back), c = s.Snare(back); for (int i = 0; i < s.N; i++) { a.L[i] = a.L[i] * .8 + c.L[i] * .7; a.R[i] = a.R[i] * .8 + c.R[i] * .7; } return a; });
        s.Add("stomp", new Strip { Eq = "H 45 0 0.7; p 250 -2 1.0", Lufs = -25, Room = .6, Hall = .2, Gain = new Env("4 -4, 7 0, 24 -2, 74 0") }, delegate { return s.Stomps(stomp); });
        s.Add("clap", new Strip { Eq = "H 250 0 0.7; p 3000 -1.5 1.0; h 6000 1 0.7", Lufs = -24.5, Room = .5, Hall = .25, Gain = new Env("4 -4, 24 0") }, delegate { return s.Claps(clap); });
        s.Add("snare", new Strip { Eq = "H 160 0 0.7; p 500 -3 1.0", Lufs = -26, Room = .5, Hall = .12 }, delegate { return s.Snare(snare); });
        s.Add("toms", new Strip { Eq = "H 60 0 0.7; h 3000 3 0.7", Lufs = -23, Room = .5 }, delegate { return s.Toms(toms); });
        s.Add("hats", new Strip { Eq = "H 3000 0 0.7; p 8500 -2 1.0", Lufs = -27, Pump = .15, Gain = new Env("16 -4, 24 0, 40 -3, 48 0, 82 1") }, delegate { return s.Hats(hats); });
        s.Add("ticker", new Strip { Eq = "H 900 0 0.7; p 3400 -2 1.0", Lufs = -29, Room = .35, Hall = .06, Gain = new Env("0 -2, 14 -8, 17 0, 90 -2") }, delegate { return s.Ticker(tick); });
        s.Add("growl", new Strip { Eq = "H 30 0 0.7; p 55 -2 1.0; p 120 2 0.8; p 320 -2 1.0; h 3500 -2 0.7", Lufs = -20, Pump = .85, Width = .8 }, delegate { return s.Growl(growl, new Env("8 .35, 16 .8, 24 .55, 40 .7, 47 1, 48 .6, 56 .8, 82 .75, 98 .8, 104 1"), .85); });
        s.Add("sub", new Strip { Eq = "H 30 0 0.7; L 220 0 0.7", Lufs = -25, Pump = .5 }, delegate { return s.Pad(sub, new Env("0 190"), .05, .1, .7); });
        s.Add("organ", new Strip { Eq = "H 180 0 0.7; p 420 -2 0.9; p 2800 1 1.0", Lufs = -20.5, Pump = .3, Room = .25, Hall = .16, Gain = new Env("24 0, 40 0, 40 -2, 48 -2, 48 0, 74 0, 74 -5, 81 0") }, delegate { return s.Organ(organ, "888800006", 2.6, .5, new Env("24 6.4, 40 6.4, 41 1, 48 1, 48 6.6, 74 6.6, 74 .7, 81 7.4")); });
        s.Add("comp", new Strip { Eq = "H 260 0 0.7; p 500 -2 0.9", Lufs = -26.5, Pump = .2, Room = .35, Echo = .12 }, delegate { return s.Organ(comp, "808800000", 3.2, 1, new Env("0 1.1")); });
        s.Add("far", new Strip { Eq = "H 330 0 0.7; L 1500 0 0.7", Lufs = -30, Hall = 1.3, Gain = new Env("0 -6, 4 0, 6.5 -1, 7 -20") }, delegate { return s.Organ(far, "008806000", .8, .3, new Env("0 .8")); });
        s.Add("brass", new Strip { Eq = "H 260 0 0.7; p 400 -2 0.9; p 3000 -1 1.2; h 6000 2 0.7", Lufs = -24, Pump = .3, Hall = .2, Echo = .2, Gain = new Env("32 -2, 82 0, 90 .5") }, delegate { return s.Lead(brass, .02, new Env("32 .45, 48 .55, 82 .7, 90 .85, 98 1"), .5, 2.6); });
        s.Add("arp", new Strip { Eq = "H 500 0 0.7", Lufs = -29, Pump = .5, Echo = .3, Hall = .2, Width = 1.5, Gain = new Env("82 -8, 90 0") }, delegate { return s.Tine(arp, 3.01, 1.6, 12, 6); });
        s.Add("choir", new Strip { Eq = "H 260 0 0.7; p 500 -2 1.0", Lufs = -28.5, Pump = .55, Hall = .5, Width = 1.3, Gain = new Env("24 -6, 40 -2, 56 0, 66 -6, 73 2, 82 -1") }, delegate { return s.Choir(choir, new Env("24 .7, 56 .9, 66 .05, 73 .5, 82 1"), .12, .25); });
        s.Add("waltz", new Strip { Eq = "H 200 0 0.7; p 500 -1 0.9", Lufs = -23, Hall = .45, Room = .1, Gain = new Env("58 -2, 66 0, 73 1") }, delegate { return s.Organ(waltz, "008606040", .9, .4, new Env("58 .8, 72 .8, 74 5")); });
        s.Add("oom", new Strip { Eq = "H 60 0 0.7; p 300 -2 0.9; L 4000 0 0.7", Lufs = -25.5, Hall = .3, Room = .1 }, delegate { return s.Organ(oom, "808400000", .9, 0, new Env("58 .7")); });
        s.Add("box", new Strip { Eq = "H 700 0 0.7", Lufs = -29, Hall = .4, Echo = .3 }, delegate { return s.Tine(box, 3.51, 1.1, 9, 2.4); });
        s.Add("hey", new Strip { Eq = "H 260 0 0.7; p 1000 1 1.0; p 2800 1.5 1.0", Lufs = -21.5, Room = .7, Hall = .4 }, delegate { return s.Shout(hey, 18); });
        s.Add("pit", new Strip { Eq = "H 250 0 0.7; p 1200 1 1.0; h 5000 -4 0.7", Lufs = -31, Room = .5, Hall = .5, Gain = new Env("0 -12, 1.5 0, 6 2, 7.3 -30, 53 -30, 56 -3, 58 -3, 60 -40, 74 -40, 74 -12, 81 2, 82 -60, 95 -60, 98 -6, 104 2") }, delegate { return s.Pit(0, 104, new Env("0 10, 6 34, 8 34, 8 1, 53 1, 53 20, 58 26, 60 1, 74 1, 74 8, 81 60, 82 1, 95 1, 95 20, 104 50")); });
        s.Add("snort", new Strip { Eq = "H 70 0 0.7; L 2600 0 0.7; L 4200 0 0.7", Lufs = -28.5, Post = true, Hall = .2 }, delegate { return s.Snort(snort); });
        s.Add("bell", new Strip { Eq = "H 350 0 0.7; p 3200 -3 1.0; h 7000 -3 0.7", Lufs = -24, Room = .2, Hall = .16, Gain = new Env("7 0, 8 0, 9 -3, 56 -1, 82 -5") }, delegate { return s.Bell(bell, 2.2); });
        s.Add("rise", new Strip { Eq = "H 250 0 0.7", Lufs = -28, Hall = .2 }, delegate { return s.Rise(rise); });
        s.Add("boom", new Strip { Eq = "H 28 0 0.7; p 300 -3 1.0", Lufs = -23, Hall = .25 }, delegate { return s.Impact(boom); });
        s.Add("suck", new Strip { Lufs = -30, Hall = .15 }, delegate { return s.Suck(suck); });
        s.Add("toll", new Strip { Eq = "H 120 0 0.7; h 4000 -3 0.7", Lufs = -28.5, Post = true, Hall = .35 }, delegate { return s.Bell(toll, .8); });
        s.Add("tapetick", new Strip { Eq = "H 900 0 0.7", Lufs = -34, Post = true, Hall = .12 }, delegate { return s.Ticker(tapeTick); });
        s.Add("goodbye", new Strip { Eq = "H 250 0 0.7; L 2600 0 0.7", Lufs = -31, Post = true, Hall = .9 }, delegate { return s.Organ(goodbye, "008604000", .8, .4, new Env("0 .7")); });
        s.Render(System.IO.Path.Combine(dir, "07_opening_bell.wav"), -11);
    }
}
