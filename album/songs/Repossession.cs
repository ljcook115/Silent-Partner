// Track 6, "Repossession". The Collector. A minor, 100 bpm. He limps, he breathes through a machine, and he knocks four times.
// Beats two and four arrive late, behind the drag of the bad leg. The bass sings the tune through its throat.
public static class Repossession {
    internal const int A = 33, R = Rig.R; const double Late = .055;
    internal static readonly int[] Bass = { R, 0, 0, R, 0, R, 0, 0, R, 0, 0, R, 0, 1, R, -2 }, BassAlt = { R, 0, 0, R, 0, R, 0, 3, R, 0, 0, R, 3, 1, R, -2 }, Arp = { 0, R, R, 1, R, R, 7, R, R, 8, R, R, 3, R, R, R }, Acid = { 0, 0, 12, 0, 0, 1, 0, 12, 0, 0, 7, 0, 8, 0, 1, 0 };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -2, 3, 7 }, new int[] { 1, 5, 8 }, new int[] { -2, 1, 5 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 5 }, new int[] { 5, 8, 7, 1 } };
    internal static readonly int[] Roots = { 0, -2, 1, -2 };

    public static void Render(string dir) {
        Song s = new Song(100, 84, .4); Rig r = new Rig(s);
        for (int bar = 0; bar < 82; bar++) {
            int p = bar >= 60 ? (bar - 60) % 8 : bar >= 48 ? (bar - 48) % 8 : bar % 8, c = p / 2; double b = bar * 4; bool full = Rig.In(bar, 32, 48, 60, 76), beat = full || Rig.In(bar, 8, 32, 76, 80); bool walk = Rig.In(bar, 0, 7, 48, 52, 80, 82);
            int until = bar == 23 || bar == 31 || bar == 47 ? 8 : 16;
            for (int q = 0; q < 4; q++) { double at = b + q + (q % 2 == 1 ? Late : 0); if (beat && q * 4 < until) r.Hit("kick", at, .5, A, q % 2 == 0 ? 1 : .72); if (walk) r.Hit("heart", at, .5, A, q % 2 == 0 ? 1 : .55); if (q % 2 == 1 && (walk || beat)) r.Hit("drag", at, walk ? .7 : .45, 0, walk ? 1 : .8); }
            if (beat) r.Roll("bass", bar, A + (full ? Roots[c] : 0), bar % 4 == 3 ? BassAlt : Bass, until);
            // Breath: in over two beats, out over the next two
            if (walk || Rig.In(bar, 48, 60)) { r.Hit("lungs", b, 1.7, 0, 1); r.Hit("lungs", b + 1.9, 1.9, 1, 1); } else if (beat && bar % 2 == 1) { r.Hit("lungs", b + 1.5, 1, 0, .8); r.Hit("lungs", b + 2.6, 1.3, 1, .9); }
            if (Rig.In(bar, 12, 48, 60, 80)) r.Tops(bar, bar >= 24 && bar < 76); if (Rig.In(bar, 68, 76)) r.Ride(bar); if (full) r.Shaker(bar);
            if (Rig.In(bar, 16, 48, 60, 80)) for (int q = 1; q < 4; q += 2) if (q * 4 < until) { r.Hit("snare", b + q + Late, .3, 0, 1); r.Hit("clap", b + q + Late, .2, 0, 1); }
            if (full) r.Toms(bar); if (bar % 4 == 3 && (Rig.In(bar, 8, 48, 60, 80))) for (int q = 0; q < 4; q++) r.Hit("knock", b + q * .75, .3, 0, .8 + q * .06);
            if (Rig.In(bar, 4, 60, 60, 80)) r.Steps("pluck", bar, A + 24, Arp, 1, 0, 6, 9); if (Rig.In(bar, 40, 48, 56, 60, 60, 76)) r.Steps("acid", bar, A + 12, Acid, 1.04, 2, 7, 10, 12); if (Rig.In(bar, 32, 48, 60, 76)) r.Clock(bar, p, A + 48, Tune[c]);
            if (full) foreach (int q in new int[] { 0, 3, 10 }) r.Chord("stabs", bar + q / 16.0, .1, A + 24, Chords[c], q == 0 ? 1 : .75);
            if (bar % 2 == 0 && bar >= 4 && bar < 80) { r.Chord("pad", bar, 2, A + 24, Chords[c], .9); if (Rig.In(bar, 48, 76)) r.Chord("choir", bar, 2, A + 24, Chords[c], .9); if (Rig.In(bar, 48, 58)) r.Hit("sub", b, 7.7, A + Roots[c], 1); }
        }
        for (int i = 0; i < 4; i++) {
            foreach (int from in new int[] { 24, 32, 40, 60, 68 }) r.Tune("growl", from + i * 2, A + 12, Tune[i], 1, 1); r.Tune("caller", 32 + i * 2, A + 36, Tune[i], .9, 1); r.Tune("caller", 48 + i * 2, A + 24, Tune[i], .8, 1); r.Tune("keys", 48 + i * 2, A + 36, Tune[i], .8, 1);
            r.Tune("lead", 60 + i * 2, A + 24, Tune[i], 1, 1); r.Tune("lead", 68 + i * 2, A + 36, Tune[i], 1, 1); r.Tune("caller", 68 + i * 2, A + 36, Tune[i], 1, 1);
        }
        // Four knocks, harder each time, and then the door. Again before the last drop, closer together. Again at the end, and nobody answers.
        foreach (double[] k in new double[][] { new double[] { 3, .75, .45 }, new double[] { 5, .75, .7 }, new double[] { 7, .6, 1 }, new double[] { 56, .75, .6 }, new double[] { 57, .6, .75 }, new double[] { 58, .45, .9 }, new double[] { 59, .4, 1 }, new double[] { 82, .75, .6 } }) for (int q = 0; q < 4; q++) r.Hit("knock", k[0] * 4 + q * k[1], .3, 0, k[2] * (.86 + q * .05));
        r.SnareRoll(56, 3.4, .06, .75); r.Marks("rise", 14, A + 48, .7, 28); r.Marks("rise", 14, A + 48, 1, 56); r.Marks("boom", 4, A, 1, 8, 32, 60); r.Marks("boom", 4, A, .6, 24, 48, 76); r.Marks("suck", 3, 0, 1, 8, 16, 24, 32, 40, 48, 68, 76); r.Dial(r.Blips, "7014", 40 * 4 + 7, 8, .4, 1);
        s.MasterCut = new Env("0 0, 59.5 0, 59.505 -60, 59.997 -60, 59.997 0"); s.MasterEq = "l 85 -.5 0.7; p 260 -1.5 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.Ride = new Env("0 -7, 7 -6, 7.9 -4, 8 -4.5, 16 -4, 24 -3, 32 -3, 32 -1, 48 -.6, 48 -5.5, 56 -5, 59 -3, 60 -3, 60 0, 76 0, 76 -3, 84 -5");

        r.PutDrums("12 -6, 24 -2, 32 0, 76 -4", "16 -5, 32 -1.5, 60 0", 5.6, 3.6, .8);
        r.Put("bass", "24 0, 24 -2, 48 -2, 60 -2", 0, delegate { return s.RollBass(r["bass"], new Env("8 .5, 24 .9, 32 1, 48 1.3, 60 1.1, 76 1.3, 80 .4")); });
        r.Put("growl", "", .5, delegate { return s.Growl(r["growl"], new Env("24 .45, 32 .75, 48 1, 60 .8, 76 1"), .7); });
        Strip dr = r.Put("drag", "0 0, 7 0, 8 -3, 48 -1, 52 -3, 80 0", 0, delegate { return s.Drag(r["drag"]); }); dr.Eq = "H 260 0 0.7; h 6000 -3 0.7"; dr.Lufs = -30; dr.Room = .4; dr.Hall = .12;
        r.Put("lungs", "0 0, 8 0, 8 -5, 48 -5, 48 2, 60 2, 60 -5, 80 -5, 80 0", 0, delegate { return s.Lungs(r["lungs"]); });
        r.Put("knock", "", 0, delegate { return s.Knock(r["knock"]); });
        r.Put("pluck", "4 -8, 12 0, 32 -4, 48 -2, 60 -5, 76 0", 0, delegate { return s.Pluck(r["pluck"], new Env("4 300, 24 700, 32 450, 48 500, 59 1500, 60 700, 76 800, 80 350")); });
        r.Put("clock", "32 -6, 40 0", 0, delegate { return s.Tine(r["clock"], 3.01, 1.6, 13, 7); });
        r.Put("acid", "40 -8, 47 -1, 56 -18, 59 -4, 60 -1.5", 0, delegate { return s.Acid(r["acid"], new Env("40 .1, 47 .7, 56 .06, 59 .5, 60 .45, 68 .8, 76 1")); });
        r.Put("stabs", "32 -3, 60 -1", 0, delegate { return s.Stabs(r["stabs"], 5.5, 4200); });
        r.Put("pad", "4 -8, 24 -3, 48 -3, 48 3, 58 5, 60 0", 0, delegate { return s.Pad(r["pad"], Env.Sweep("4 350, 24 700, 32 1000, 48 500, 59 2800, 60 1700, 76 2000, 80 300"), .3, .3, .8); });
        r.Put("sub", "", 0, delegate { return s.Pad(r["sub"], new Env("0 170"), .3, .2, .7); });
        r.Put("choir", "48 -4, 59 3, 60 0", 0, delegate { return s.Choir(r["choir"], new Env("48 .05, 59 .7, 60 .7, 76 .9"), .5, .4); });
        r.Put("keys", "", -1, delegate { return s.Tine(r["keys"], 1, 1.3, 3, 1.1); });
        r.Put("caller", "32 -3, 48 -3, 68 -1.5", 0, delegate { return s.Caller(r["caller"], .07, new Env("32 .3, 48 .05, 58 .3, 68 .8, 76 1")); });
        r.Put("lead", "60 -2, 68 0", 0, delegate { return s.Lead(r["lead"], .05, new Env("60 .5, 68 .6, 76 1"), .5, 3); });
        s.Render(System.IO.Path.Combine(dir, "06_repossession.wav"), -11);
    }
}
