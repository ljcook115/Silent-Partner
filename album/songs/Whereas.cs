// Track 1, "Whereas". Title screen. F minor, 92 bpm. One note of the tune to a bar, so each phrase is five bars long:
// four notes and an empty bar. The machine that drives the rest of the album is switched on behind it.
public static class Whereas {
    internal const int F = 29, R = Rig.R;
    internal static readonly int[] Bass = { R, 0, R, 0, R, 0, 0, R, R, 0, R, 0, R, 0, 12, 0 }, Arp = { 0, R, R, 7, R, R, 3, R, R, 10, R, R, 7, R, 12, R };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -2, 3, 7 }, new int[] { -4, 0, 8 }, new int[] { 1, 5, 8 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 1 } };
    internal static readonly int[] Roots = { 0, -2, -4, 1 };

    public static void Render(string dir) {
        Song s = new Song(92, 61, 3); s.HallTime = 4; Rig r = new Rig(s);
        for (int bar = 0; bar < 59; bar++) {
            int k = bar % 5, c = bar < 5 ? 0 : bar >= 55 ? 0 : (bar - 5) / 5 % 4; if (bar >= 50 && bar < 55) c = 3; double b = bar * 4; bool empty = k == 4;
            if (Rig.In(bar, 15, 25)) { r.Hit("heart", b, .5, F, 1); if (!empty) r.Hit("heart", b + 2.5, .5, F, .55); }
            if (Rig.In(bar, 25, 55)) { r.Four("kick", bar, F, bar == 44 || bar == 54 ? 8 : 16); r.Roll("bass", bar, F + Roots[c], Bass, bar == 44 || bar == 54 ? 8 : 16); }
            if (Rig.In(bar, 35, 55)) r.Tops(bar, bar >= 40); if (Rig.In(bar, 40, 55)) r.Claps(bar); if (Rig.In(bar, 45, 55)) { r.Ride(bar); r.Toms(bar); }
            if (Rig.In(bar, 8, 58)) r.Steps("pluck", bar, F + 24, Arp, 1, 0, 9); if (Rig.In(bar, 30, 55)) r.Clock(bar, k, F + 48, Tune[c]);
            if (k == 0 && bar >= 5 && bar < 55) { r.Chord("pad", bar, 5, F + 24, Chords[c], .9); if (bar >= 25) r.Chord("choir", bar, 5, F + 36, Chords[c], .9); if (bar < 25) r.Hit("sub", b, 19, F + 12 + Roots[c], 1); }
            if (bar >= 5 && bar < 55 && !empty) { int n = Tune[c][k]; r.Hit("caller", b, 3.8, F + 36 + n, k == 3 ? 1 : .85); if (bar >= 25) r.Hit("keys", b, 3.8, F + 36 + n, .9); if (bar >= 45) r.Hit("lead", b, 3.8, F + 48 + n, .9); }
            if (bar >= 25 && bar < 55 && empty) r.Dial(r.Blips, "7014", b + 1, .5, .3, 1);
        }
        // An empty lobby: the line opens, the major chord sours, nobody dials
        r.Hit("handset", .6, 1, 0, 1); r.Phone.Add(new Song.Tone(1, 17, 349.23, 440, .8)); r.Phone.Add(new Song.Tone(55 * 4, 12, 349.23, 415.3, .7)); r.Hit("handset", 58.4 * 4, 1, 0, .9);
        r.Hit("ding", 59 * 4, 4, F + 59, .9); r.Hit("ding", 59 * 4 + .8, 4, F + 55, .9); // the lift arrives
        r.Marks("rise", 16, F + 48, .6, 21); r.Marks("rise", 16, F + 48, .9, 41); r.Marks("boom", 4, F, .7, 5, 25, 55); r.Marks("boom", 4, F, 1, 45); r.Marks("suck", 3, 0, 1, 15, 25, 35, 40, 50, 55);
        s.MasterEq = "l 85 -1 0.7; p 260 -1.5 0.8; h 3500 2 0.6; h 9000 1.5 0.7"; s.Ride = new Env("0 -4, 5 -6, 25 -5, 25 -4, 35 -3, 40 -2.4, 45 -2, 45 0, 55 0, 55 -4");

        r.PutDrums("35 -8, 40 -4, 45 0", "40 -6, 45 -2", 6, 2.8, .9);
        r.Put("bass", "25 -4, 30 0", 0, delegate { return s.RollBass(r["bass"], new Env("25 .2, 35 .7, 44 1.3, 45 1.1, 55 1.4")); });
        r.Put("sub", "", 1, delegate { return s.Pad(r["sub"], new Env("0 160"), .8, .5, .7); });
        r.Put("pluck", "8 -14, 15 -3, 25 0, 45 -4, 55 -2, 58 -8", 0, delegate { return s.Pluck(r["pluck"], new Env("8 260, 25 600, 44 1500, 45 800, 55 700, 58 300")); });
        r.Put("clock", "30 -12, 40 -2, 45 0", 0, delegate { return s.Tine(r["clock"], 3.01, 1.5, 13, 7); });
        r.Put("pad", "5 -4, 25 0, 45 0", 1, delegate { return s.Pad(r["pad"], Env.Sweep("5 350, 25 700, 35 900, 44 2600, 45 1700, 55 2200"), 1.2, .8, .8); });
        r.Put("choir", "25 -6, 44 2, 45 0", 0, delegate { return s.Choir(r["choir"], new Env("25 .05, 45 .7, 55 .9"), 1, .8); });
        Strip ca = r.Put("caller", "5 -3, 25 -1, 45 0", 0, delegate { return s.Caller(r["caller"], .09, new Env("5 .02, 25 .15, 45 .6, 55 .8")); }); ca.Hall = .5;
        r.Put("keys", "25 -4, 45 -4", 0, delegate { return s.Tine(r["keys"], 1, 1.4, 3, .9); });
        r.Put("lead", "", -1, delegate { return s.Lead(r["lead"], .06, new Env("45 .4, 55 .8"), .5, 2); });
        r.Put("phone", "0 -2, 5 -2, 55 -6, 58 -6", 0, delegate { return s.Line(r.Phone, new Env("0 0, 2 0, 4 -24.7, 5 -24.7, 5.001 0"), .05, .2, 58.4); });
        r.Put("air", "0 0, 5 -4, 25 -60, 54 -60, 56 0", 0, delegate { return s.Air(0, 60, new Env("0 420")); });
        Strip d = r.Put("ding", "", 0, delegate { return s.Tine(r["ding"], 2, .4, 4, 1.3); }); d.Lufs = -29; d.Hall = .5; d.Post = true;
        s.Render(System.IO.Path.Combine(dir, "01_whereas.wav"), -12.5);
    }
}
