// Track 4, "Golden Parachute". The Salesman. G minor, 130 bpm, from the game's parachute loops.
// Always falling: a chord that sinks for ever without getting lower, tunes that start high and drop, runs down into every hole.
public static class GoldenParachute {
    internal const int G = 31, R = Rig.R;
    internal static readonly int[] Bass = { R, 0, R, 0, R, 0, 0, R, R, 0, R, 0, R, 7, 5, 3 }, BassAlt = { R, 0, R, 0, R, 3, 3, R, R, -2, R, -2, R, -4, -4, -2 };
    internal static readonly int[] Arp = { 0, 7, R, R, 12, R, 10, R, R, 3, R, 7, R, R, 5, R }, Acid = { 0, 0, 7, 12, 0, 10, 0, 12, 3, 0, 15, 0, 7, 12, 0, 10 }, Stab = { 0, 4, 7, 10, 13 }, Down = { 15, 14, 10, 8, 7, 3 };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -4, 0, 3 }, new int[] { -2, 2, 5 }, new int[] { -5, 0, 3 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 8, 10, 7 }, new int[] { 2, 5, 10, 5 }, new int[] { 5, 8, 7, 2 } };
    // For eight bars the parachute opens
    internal static readonly int[][] Open = { new int[] { -4, 0, 3 }, new int[] { -2, 2, 5 }, new int[] { 3, 7, 10 }, new int[] { -5, 2, 5 } }, OpenTune = { new int[] { 3, 7, 10, 8 }, new int[] { 5, 7, 10, 2 }, new int[] { 3, 7, 10, 5 }, new int[] { 10, 7, 5, 2 } };
    internal static readonly int[] Roots = { 0, -4, -2, -5 };

    public static void Render(string dir) {
        Song s = new Song(130, 109, 2.5); Rig r = new Rig(s);
        for (int bar = 0; bar < 108; bar++) {
            int p = bar % 8, c = p / 2; double b = bar * 4; bool drop = Rig.In(bar, 48, 64, 88, 104), beat = drop || Rig.In(bar, 8, 46), follow = Rig.In(bar, 32, 40, 88, 104), chute = Rig.In(bar, 80, 88), free = Rig.In(bar, 64, 80);
            int hole = bar == 23 || bar == 39 ? 8 : bar == 15 || bar == 31 ? 12 : 16; int[] now = chute ? Open[c] : Chords[free ? (bar - 64) / 4 : c];
            if (beat) { r.Four("kick", bar, G, drop && p == 7 ? 12 : hole); if (drop && p == 7) { r.Hit("kick", b + 2.5, .5, G, 1); r.Hit("kick", b + 3.5, .5, G, 1); r.SnareRoll(bar + .75, .25, .3, .9); } }
            if (beat || chute) { int[] pat = (int[])(bar % 4 == 3 ? BassAlt : Bass).Clone(); if (follow || chute) for (int q = 0; q < 16; q++) if (pat[q] == 0) pat[q] = Roots[c]; r.Roll("bass", bar, G, pat, chute ? 16 : hole); }
            if (chute) { r.Hit("kick", b, .5, G, 1); r.Hit("kick", b + 2.5, .5, G, .8); r.Hit("snare", b + 2, .2, 0, 1); r.Hit("clap", b + 2, .2, 0, 1); r.Shaker(bar); }
            if (Rig.In(bar, 12, 46) || drop) r.Tops(bar, bar >= 16); if (Rig.In(bar, 24, 40, 92, 104)) r.Shaker(bar); if (Rig.In(bar, 56, 64, 88, 104)) r.Ride(bar);
            if (Rig.In(bar, 16, 46) || drop) r.Claps(bar); if (Rig.In(bar, 32, 46) || drop) r.Toms(bar);
            if (Rig.In(bar, 2, 63, 72, 106)) r.Steps("pluck", bar, G + (chute ? 27 : 24), Arp, 1, 0, 4);
            if (Rig.In(bar, 8, 24, 40, 47, 80, 88) || drop) r.Clock(bar, p, G + 48, chute ? OpenTune[c] : Tune[c]);
            if (Rig.In(bar, 40, 47) || drop) { r.Steps("acid", bar, G + 12, Acid, 1.04, 2, 5, 10, 13); foreach (int q in Stab) r.Chord("stabs", bar + q / 16.0, .06, G + 24, now, q == 0 ? 1 : .8); }
            if (bar % 2 == 0 && bar >= 16 && bar < 104) { r.Chord("pad", bar, 2, G + 24, now, .9); if (free || chute || bar >= 88) r.Chord("choir", bar, 2, G + 36, now, .9); if (free) r.Hit("sub", b, 7.7, G + 12 + Roots[(bar - 64) / 4], 1); }
            if (bar % 2 == 1 && (Rig.In(bar, 32, 40, 56, 64, 96, 104))) for (int i = 0; i < 6; i++) r.Hit("keys", b + 2.5 + i / 4.0, .3, G + 48 + Down[i], .8 - i * .06);
        }
        for (int i = 0; i < 4; i++) {
            r.Tune("lead", 24 + i * 2, G + (i < 2 ? 48 : 36), Tune[i], .9, 1); r.Tune("lead", 32 + i * 2, G + (i < 2 ? 48 : 36), Tune[i], 1, 1); r.Tune("keys", 32 + i * 2, G + 36, Tune[i], .8, 1);
            r.Tune("keys", 64 + i * 4, G + 36, Tune[i], .9, 2); r.Tune("caller", 64 + i * 4, G + 36, Tune[i], .8, 2); r.Tune("lead", 80 + i * 2, G + 36, OpenTune[i], .9, 1); r.Tune("caller", 80 + i * 2, G + 36, OpenTune[i], .9, 1);
            r.Tune("lead", 88 + i * 2, G + (i < 2 ? 48 : 36), Tune[i], 1, 1); r.Tune("caller", 88 + i * 2, G + 36, Tune[i], 1, 1); r.Tune("lead", 96 + i * 2, G + (i < 2 ? 48 : 36), Tune[i], 1, 1); r.Tune("caller", 96 + i * 2, G + 36, Tune[i], 1, 1);
        }
        r.SnareRoll(46, 2, .15, .9); r.SnareRoll(78, 2, .1, .7); r.Marks("rise", 16, G + 48, .8, 44); r.Marks("rise", 24, G + 48, 1, 74); r.Marks("boom", 4, G, .6, 8, 24, 32); r.Marks("boom", 4, G, 1, 48, 80, 88, 108); r.Marks("suck", 3, 0, 1, 8, 16, 24, 32, 48, 56, 64, 96); r.Dial(r.Blips, "7014", 26 * 4 - 1, 8, .4, 1);
        s.MasterCut = new Env("0 0, 87.74 0, 87.745 -60, 87.997 -60, 87.997 0"); s.MasterEq = "l 85 -1 0.7; p 260 -1 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.Ride = new Env("0 -6, 8 -5, 16 -4, 24 -3, 32 -2.2, 46 -3.5, 48 -3.5, 48 -.4, 64 0, 64 -5, 78 -4, 80 -3, 80 -1.6, 88 -1.2, 88 0, 104 0, 104 -5, 108 -4");

        r.PutDrums("12 -8, 16 -3, 32 -1, 48 0, 80 -4, 88 -4, 88 1", "16 -4, 32 -1.5, 48 0", 6.8, 3, .7);
        r.Put("bass", "80 -2, 88 -2, 88 0", 0, delegate { return s.RollBass(r["bass"], new Env("8 .6, 24 1, 40 1.2, 46 1.6, 48 1.1, 64 1.3, 80 .7, 88 1.2, 104 1.3")); });
        r.Put("pluck", "2 -4, 8 0, 24 -4, 40 -3, 48 -5, 64 -4, 72 -8, 80 -1, 88 -5, 104 1", 0, delegate { return s.Pluck(r["pluck"], new Env("2 500, 24 1100, 46 1800, 48 900, 64 700, 72 500, 80 1600, 104 900, 106 2200")); });
        r.Put("clock", "8 -10, 16 -3, 40 0", .5, delegate { return s.Tine(r["clock"], 3.01, 1.3, 11, 5); });
        r.Put("acid", "40 -14, 46 -2, 48 -1, 88 -2", 0, delegate { return s.Acid(r["acid"], new Env("40 .08, 46 .6, 48 .4, 56 .9, 63 .5, 88 .5, 96 1, 104 .6")); });
        r.Put("stabs", "40 -7, 46 -4, 48 0, 88 -1.5", 0, delegate { return s.Stabs(r["stabs"], 8, 5600); });
        r.Put("pad", "16 -9, 24 -2, 46 0, 48 -4, 64 -4, 64 3, 80 5, 80 6, 88 6, 88 0", 0, delegate { return s.Pad(r["pad"], Env.Sweep("16 420, 32 1100, 46 2400, 48 1200, 64 700, 78 3200, 80 3600, 88 2400, 104 2600"), .2, .3, .8); });
        r.Put("sub", "", 0, delegate { return s.Pad(r["sub"], new Env("0 170"), .3, .2, .7); });
        r.Put("choir", "64 -6, 78 1, 80 3, 88 3, 88 -1", 0, delegate { return s.Choir(r["choir"], new Env("64 .1, 80 .9, 104 1"), .4, .4); });
        r.Put("keys", "32 -3, 64 -3, 64 0, 80 0, 88 -4", 0, delegate { return s.Tine(r["keys"], 2, 1.2, 3.5, 1.3); });
        r.Put("caller", "64 -3, 80 -3, 80 -1, 88 -2", 0, delegate { return s.Caller(r["caller"], .06, new Env("64 .1, 80 .7, 88 .8, 104 1")); });
        r.Put("lead", "24 -3, 32 -1, 80 0", 0, delegate { return s.Lead(r["lead"], .035, new Env("24 .3, 40 .6, 80 .7, 88 .7, 104 1"), .8, 2); });
        r.Put("fall", "0 0, 8 -2, 16 -9, 40 -9, 46 0, 48 -6, 62 -4, 64 0, 79 5, 80 6, 80 -60, 88 -60, 88 -9, 103 -6, 104 5, 108 9", 0, delegate { return s.Fall(0, 108, G, new Env("0 3, 40 3, 47 20, 48 5, 64 2, 80 22, 88 5, 104 6, 108 80")); });
        r.Put("air", "0 0, 8 -6, 16 -60, 63 -60, 66 0, 79 7, 80 7, 80 -60, 103.9 -60, 104 2, 108 11", 0, delegate { return s.Air(0, 108, new Env("0 500, 64 450, 80 1500, 104 700, 108 2600")); });
        s.Render(System.IO.Path.Combine(dir, "04_golden_parachute.wav"), -11);
    }
}
