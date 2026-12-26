// Track 5, "Material Misstatement". The Widower. D minor, 118 bpm. His wife audited the books.
// The piano figure is fifteen steps long against a bar of sixteen, so the ledger slips by one every bar.
// The adding machine keys in four figures and pulls the total: the lever lands in the tune's empty place.
public static class Misstatement {
    internal const int D = 26, R = Rig.R;
    internal static readonly int[] Bass = { R, R, 0, R, R, 0, R, 0, R, R, 0, R, R, 0, R, 7 }, BassAlt = { R, R, 0, R, R, 0, R, 0, R, R, 0, 0, R, 3, R, -2 }, Arp = { 0, R, 7, R, R, 10, R, R, 3, R, R, 7, R, R, 2, R };
    internal static readonly int[] At = { 0, 3, 5, 8, 10, 13 };
    internal static readonly int[][] Figure = { new int[] { 0, 7, 3, 2, 7, 10 }, new int[] { -4, 3, 0, 7, 3, 8 }, new int[] { -7, 0, 3, 2, 5, 8 }, new int[] { -5, 2, -1, 5, 2, 7 } };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -4, 0, 3 }, new int[] { -7, 0, 3 }, new int[] { -5, -1, 2, 5 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 11 } };
    internal static readonly int[] Roots = { 0, -4, 5, 7 }, Sections = { 0, 12, 28, 44, 52, 68, 84, 100 };

    public static void Render(string dir) {
        Song s = new Song(118, 106, 3); s.HallTime = 3.2; Rig r = new Rig(s);
        for (int bar = 0; bar < 104; bar++) {
            int start = 0; foreach (int x in Sections) if (bar >= x) start = x; int p = (bar - start) % 8, c = p / 2; double b = bar * 4; bool drive = Rig.In(bar, 52, 68, 84, 100), beat = drive || Rig.In(bar, 12, 50), slow = Rig.In(bar, 68, 84); if (slow) c = (bar - 68) / 4;
            int until = bar == 27 || bar == 43 ? 8 : bar == 19 || bar == 35 ? 12 : 16;
            if (beat) { r.Four("kick", bar, D + 7, until); r.Roll("bass", bar, D + (bar >= 36 ? (c == 0 ? 0 : c == 1 ? -4 + 12 : c == 2 ? 5 : 7) : 0), bar % 4 == 3 ? BassAlt : Bass, until); }
            if (Rig.In(bar, 8, 12)) { r.Hit("heart", b, .5, D + 7, 1); r.Hit("heart", b + .5, .5, D + 7, .5); }
            // The slipping ledger
            if (!slow && !(bar >= 48 && bar < 52)) for (int q = 0; q < 16; q++) { int k = System.Array.IndexOf(At, ((bar - start) * 16 + q) % 15); if (k >= 0) r.Hit("piano", b + q / 4.0, 1.4, D + 36 + Figure[c][k], (k == 0 ? .62 : .46) * (bar < 4 ? .8 : 1)); }
            if (bar % 2 == 0) r.Hit("piano", b, 7.5, D + 12 + Roots[c] - (Roots[c] > 3 ? 12 : 0) + 12, .6);
            // The adding machine: four keys and the total
            if (Rig.In(bar, 4, 68, 76, 100)) { bool fast = Rig.In(bar, 44, 52) || drive; for (int rep = 0; rep < (fast ? 2 : 1); rep++) for (int q = 0; q < 4; q++) r.Hit("ticker", b + rep * 2 + q * (fast ? .25 : .75), .05, 0, .75); if (fast) r.Hit("ticker", b + 1.25, .1, 1, .8); r.Hit("ticker", b + 3.25, .1, 1, 1); for (int q = 0; q < 3; q++) r.Hit("ticker", b + 3.5 + q / 8.0, .05, 0, .3); }
            if (Rig.In(bar, 20, 50) || drive) r.Tops(bar, bar >= 36); if (Rig.In(bar, 60, 68, 84, 100)) r.Ride(bar); if (Rig.In(bar, 36, 44, 92, 100)) r.Shaker(bar); if (Rig.In(bar, 28, 50) || drive) r.Claps(bar);
            if (Rig.In(bar, 40, 51) || drive) r.Steps("pluck", bar, D + 24 + (c == 0 ? 0 : c == 1 ? -4 : c == 2 ? 5 : -5), Arp, 1, 0, 8);
            if (Rig.In(bar, 44, 52) || drive) r.Clock(bar, p, D + 48, Tune[c]);
            if (drive) foreach (int q in new int[] { 3, 6, 11, 14 }) r.Chord("stabs", bar + q / 16.0, .05, D + 36, Chords[c], q == 6 ? 1 : .75);
            if (bar % 2 == 0 && bar >= 8 && bar < 102) { r.Chord("pad", bar, 2, D + 36, Chords[c], .9); if (Rig.In(bar, 36, 44, 68, 100)) r.Chord("choir", bar, 2, D + 36, Chords[c], .9); if (slow) r.Hit("sub", b, 7.7, D + 12 + (Roots[c] > 5 ? Roots[c] - 12 : Roots[c]), 1); }
        }
        for (int i = 0; i < 4; i++) {
            foreach (int from in new int[] { 28, 36, 84, 92 }) { r.Tune("piano", from + i * 2, D + 48, Tune[i], .95, 1); r.Tune("piano", from + i * 2, D + 60, Tune[i], .6, 1); }
            r.Tune("caller", 36 + i * 2, D + 36, Tune[i], .9, 1); r.Tune("lead", 60 + i * 2, D + 36, Tune[i], .9, 1);
            r.Tune("piano", 68 + i * 4, D + 48, Tune[i], 1, 2); r.Tune("piano", 68 + i * 4, D + 36, Tune[i], .6, 2); if (i > 1) r.Tune("caller", 68 + i * 4, D + 36, Tune[i], .7, 2);
            r.Tune("caller", 84 + i * 2, D + 36, Tune[i], 1, 1); r.Tune("lead", 92 + i * 2, D + 48, Tune[i], 1, 1); r.Tune("caller", 92 + i * 2, D + 36, Tune[i], 1, 1);
            r.Hit("ticker", 104 * 4 + i * 1.5, .05, 0, .9); // four figures keyed in at the end, and nobody pulls the lever
        }
        r.Tune("piano", 104, D + 48, Tune[0], .7, 1); for (int bar = 68; bar < 84; bar++) if (bar % 2 == 1) { int[] f = Figure[(bar - 68) / 4]; for (int k = 0; k < 6; k++) r.Hit("piano", bar * 4 + k * .5, 2, D + 36 + f[k], .34); }
        r.SnareRoll(50, 2, .12, .8); r.SnareRoll(82, 1.5, .08, .6); r.Marks("rise", 14, D + 48, .8, 48.5); r.Marks("rise", 14, D + 48, 1, 80); r.Marks("boom", 4, D + 12, .6, 12, 28, 44, 68); r.Marks("boom", 4, D + 12, 1, 52, 84); r.Marks("suck", 3, 0, 1, 12, 20, 28, 36, 60, 68, 92, 100);
        s.MasterCut = new Env("0 0, 83.5 0, 83.505 -60, 83.997 -60, 83.997 0"); s.MasterEq = "l 85 -1 0.7; p 260 -1.5 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.Ride = new Env("0 -7, 12 -6, 12 -5, 28 -3.5, 36 -2.6, 44 -3, 50 -4, 52 -4, 52 -.6, 68 -.2, 68 -5.5, 76 -5, 83 -3, 84 -3, 84 0, 100 0, 100 -6, 106 -7");

        r.PutDrums("20 -8, 36 -3, 50 -1, 52 0", "28 -8, 36 -4, 52 -2, 84 0", 7, 2.7, .8);
        r.Put("bass", "", 0, delegate { return s.RollBass(r["bass"], new Env("12 .3, 28 .6, 44 .7, 50 1.4, 52 1, 68 1.2, 84 1.1, 100 1.3")); });
        r.Put("piano", "0 0, 12 0, 14 -2, 28 -1, 44 -3, 52 -4, 68 -3, 68 2, 84 2, 84 -1.5, 100 -1.5, 100 0", 1, delegate { return s.Piano(r["piano"], .35); });
        r.Put("ticker", "4 -8, 12 -3, 44 0, 52 -2, 76 -6, 84 -2, 103 -3", 1, delegate { return s.Ticker(r["ticker"]); });
        r.Put("pluck", "40 -8, 50 0, 52 -3", 0, delegate { return s.Pluck(r["pluck"], new Env("40 380, 50 1500, 52 700, 68 1000, 84 900, 100 1300")); });
        r.Put("clock", "44 -12, 51 0, 52 -2", 0, delegate { return s.Tine(r["clock"], 3.01, 1.4, 13, 7); });
        r.Put("stabs", "52 -5, 60 -2.5, 84 -2.5", -1, delegate { return s.Stabs(r["stabs"], 15, 3600); });
        r.Put("pad", "8 -9, 28 -3, 44 -1, 50 3, 52 -3, 68 -3, 68 1, 83 5, 84 0, 100 0, 102 -8", 0, delegate { return s.Pad(r["pad"], Env.Sweep("8 380, 28 700, 44 900, 51 2600, 52 1200, 68 600, 83 3000, 84 1900, 100 2200, 103 400"), .3, .35, .8); });
        r.Put("sub", "", 0, delegate { return s.Pad(r["sub"], new Env("0 170"), .3, .25, .7); });
        r.Put("choir", "36 -7, 68 -6, 76 0, 83 4, 84 0", 0, delegate { return s.Choir(r["choir"], new Env("36 .1, 68 .05, 83 .8, 84 .6, 100 .9"), .6, .5); });
        r.Put("caller", "36 -3, 68 -4, 84 -1.5", 0, delegate { return s.Caller(r["caller"], .07, new Env("36 .1, 44 .3, 68 .05, 84 .6, 100 .9")); });
        r.Put("lead", "60 -3, 68 -3, 92 0", 0, delegate { return s.Lead(r["lead"], .06, new Env("60 .25, 68 .6, 92 .6, 100 .9"), .3, 2); });
        s.Render(System.IO.Path.Combine(dir, "05_material_misstatement.wav"), -11);
    }
}
