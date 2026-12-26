// Track 10, "The Fifth Signature". Credits. F minor, 128 bpm, ending in F major.
// Everyone signs in turn: the Widower's piano, the lift, the Broker's organ, the Collector's bass, the Salesman's fall.
// Then somebody dials the fifth digit, and the tune gets its last note.
public static class FifthSignature {
    internal const int F = 29, R = Rig.R;
    internal static readonly int[] Bass = { R, 0, 0, 0, R, 0, 0, 3, R, 0, 0, 0, R, -2, 0, 5 }, Plain = { R, 0, 0, 0, R, 0, 0, 12, R, 0, 0, 0, R, 0, 12, 0 }, Arp = { 0, R, R, 7, R, R, 3, R, R, 10, R, R, 7, R, 12, R }, Bright = { 0, R, R, 7, R, R, 4, R, R, 9, R, R, 7, R, 12, R }, Acid = { 0, 0, 12, 0, 3, 0, 12, 10, 0, 0, 15, 0, 12, 0, 1, 3 }, Stab = { 0, 3, 6, 11 };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -2, 3, 7 }, new int[] { -4, 0, 8 }, new int[] { 1, 5, 8 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 1 } };
    // Resolved: the bass walks down F E D D flat, and every phrase has five notes
    internal static readonly int[][] Home = { new int[] { 0, 4, 7 }, new int[] { -1, 4, 7 }, new int[] { -3, 0, 5 }, new int[] { -4, 0, 5 } }, HomeTune = { new int[] { 4, 7, 9, 2, 0 }, new int[] { 4, 7, 11, 7, 12 }, new int[] { 4, 9, 11, 7, 12 }, new int[] { 5, 8, 7, 2, 0 } };
    internal static readonly int[] Roots = { 0, -2, -4, 1 }, HomeRoots = { 0, -1, -3, -4 };
    internal static void Five(Rig r, string part, int bar, int root, int phrase, double vel) { double[] at = { 0, 6, 12, 16, 24 }, len = { 5.7, 5.7, 3.8, 7.7, 7.6 }; for (int i = 0; i < 5; i++) r.Hit(part, bar * 4 + at[i] / 4, len[i] / 4, root + HomeTune[phrase][i], i >= 3 ? vel : vel * .85); }

    public static void Render(string dir) {
        Song s = new Song(128, 141, 1.6); Rig r = new Rig(s);
        for (int bar = 0; bar < 136; bar++) {
            int p = bar % 8, c = p / 2; double b = bar * 4; bool home = bar >= 104, high = Rig.In(bar, 40, 88, 104, 128), beat = Rig.In(bar, 16, 88, 104, 134), slow = Rig.In(bar, 88, 104); int[] ch = home ? Home[c] : Chords[slow ? (bar - 88) / 4 : c]; int root = home ? HomeRoots[c] : Roots[slow ? (bar - 88) / 4 : c];
            int until = bar == 23 || bar == 39 || bar == 55 || bar == 71 || bar == 119 ? 8 : bar == 31 || bar == 63 || bar == 111 || bar == 127 ? 12 : 16;
            if (beat) { r.Four("kick", bar, F, until); r.Roll("bass", bar, F + (bar >= 32 ? root : 0), bar >= 32 ? Plain : Bass, until); if (until < 16) r.SnareRoll(bar + until / 16.0, 1 - until / 16.0, .3, .9); }
            if (Rig.In(bar, 4, 24, 128, 136)) { for (int q = 0; q < 4; q++) r.Hit("ticker", b + q * .75, .05, 0, .75); r.Hit("ticker", b + 3.25, .1, 1, home ? 1.0 : .8); }
            if (Rig.In(bar, 20, 88, 104, 132)) r.Tops(bar, bar >= 28 && bar < 128); if (Rig.In(bar, 28, 40, 72, 88, 104, 128)) r.Shaker(bar); if (Rig.In(bar, 72, 88, 104, 128)) r.Ride(bar); if (Rig.In(bar, 32, 88, 104, 132)) r.Claps(bar); if (high) r.Toms(bar);
            if (Rig.In(bar, 8, 40, 56, 88, 92, 134)) r.Steps("pluck", bar, F + 24, home ? Bright : Arp, 1, 0, 9); if (Rig.In(bar, 24, 56, 72, 88, 104, 132)) r.Clock(bar, p, F + 48, home ? HomeTune[c] : Tune[c]);
            if (Rig.In(bar, 56, 88)) r.Steps("acid", bar, F + 12, Acid, 1.04, 3, 6, 11, 14); if (high) foreach (int q in Stab) r.Chord("stabs", bar + q / 16.0, .06, F + 24, ch, q == 0 ? 1 : .8);
            if (bar % 2 == 0 && bar >= 8) { r.Chord("pad", bar, 2, F + 24, ch, .9); if (home) r.Chord("pad", bar, 2, F + 36, ch, .55); if (bar >= 72) r.Chord("choir", bar, 2, F + 36, ch, .9); if (slow) r.Hit("sub", b, 7.7, F + 12 + root, 1); }
            // The Broker
            if (Rig.In(bar, 40, 56, 112, 128)) { r.Hit("stomp", b, .3, 0, .8); r.Hit("stomp", b + 1, .3, 0, 1); r.Hit("stomp", b + 2, .3, 0, .8); r.Hit("stomp", b + 3, .3, 0, 1); if (bar % 2 == 1) r.Hit("hey", b + 3, .4, 0, 1); }
            // The Collector
            if (Rig.In(bar, 56, 72) && bar % 4 == 3) for (int q = 0; q < 4; q++) r.Hit("knock", b + q * .75, .3, 0, .85 + q * .05);
            // The Salesman
            if (Rig.In(bar, 80, 88) && bar % 2 == 1) { int[] down = { 15, 14, 10, 8, 7, 3 }; for (int i = 0; i < 6; i++) r.Hit("keys", b + 2.5 + i / 4.0, .3, F + 48 + down[i], .8 - i * .06); }
        }
        for (int i = 0; i < 4; i++) {
            foreach (int from in new int[] { 8, 16 }) { r.Tune("piano", from + i * 2, F + 36, Tune[i], .95, 1); r.Tune("piano", from + i * 2, F + 48, Tune[i], .55, 1); r.Hit("piano", (from + i * 2) * 4, 7.5, F + 12 + (Roots[i] < 0 ? Roots[i] + 12 : Roots[i]), .6); }
            r.Tune("keys", 24 + i * 2, F + 36, Tune[i], .9, 1); r.Tune("keys", 32 + i * 2, F + 36, Tune[i], .9, 1); r.Tune("caller", 32 + i * 2, F + 36, Tune[i], .9, 1);
            foreach (int from in new int[] { 40, 48 }) for (int k = 0; k < 4; k++) { int top = F + 36 + Tune[i][k]; double[] at = { 0, 1.5, 3, 4 }, len = { 1.4, 1.4, .95, 2.6 }; r.Hit("organ", (from + i * 2) * 4 + at[k], len[k], top, 1); foreach (int n in OpeningBell.Under(top, F, Chords[i], 2)) r.Hit("organ", (from + i * 2) * 4 + at[k], len[k], n, .5); }
            foreach (int from in new int[] { 56, 64 }) r.Tune("growl", from + i * 2, F + 12, Tune[i], 1, 1); r.Tune("caller", 64 + i * 2, F + 36, Tune[i], .9, 1);
            foreach (int from in new int[] { 72, 80 }) r.Tune("lead", from + i * 2, F + (i < 2 ? 48 : 36), Tune[i], 1, 1); r.Tune("caller", 80 + i * 2, F + 36, Tune[i], 1, 1);
            if (i < 3) { r.Tune("piano", 88 + i * 4, F + 48, Tune[i], .95, 2); r.Tune("piano", 88 + i * 4, F + 36, Tune[i], .6, 2); r.Tune("caller", 88 + i * 4, F + 36, Tune[i], .7, 2); }
            foreach (int from in new int[] { 104, 112, 120, 128 }) { Five(r, "caller", from + i * 2, F + 36, i, from == 128 ? .8 : 1); if (from < 128) Five(r, "lead", from + i * 2, F + (from == 104 ? 36 : 48), i, 1); else { Five(r, "piano", from + i * 2, F + 48, i, .9); Five(r, "piano", from + i * 2, F + 36, i, .6); } if (from == 120) Five(r, "keys", from + i * 2, F + 48, i, .8); }
            for (int k = 0; k < 5; k++) { double[] at = { 0, 1.5, 3, 4, 6 }, len = { 1.4, 1.4, .95, 1.9, 1.9 }; foreach (int from in new int[] { 112, 120 }) { int top = F + 36 + HomeTune[i][k]; r.Hit("organ", (from + i * 2) * 4 + at[k], len[k], top, 1); foreach (int n in OpeningBell.Under(top, F, Home[i], 2)) r.Hit("organ", (from + i * 2) * 4 + at[k], len[k], n, .5); } }
        }
        // The voice alone, then the number dialled again, and this time all of it
        r.Tune("caller", 100, F + 36, Tune[0], 1, 1); r.Tune("lead", 100, F + 36, Tune[0], .7, 1);
        r.Hit("handset", .5, 1, 0, 1); r.Phone.Add(new Song.Tone(.8, 10.2, 349.23, 415.3, .8)); r.Dial(r.Phone, "7014", 11, 1, .42, 1); r.Phone.Add(new Song.Tone(20, 4.2, 440, 480, .75));
        r.Dial(r.Phone, "7014", 102 * 4 + 1, 1, .42, 1); r.Dial(r.Phone, "5", 103 * 4 + 2, 1, .9, 1.25);
        r.Phone.Add(new Song.Tone(136 * 4 + 2, 13, 349.23, 440, .55)); r.Hit("handset", 139.9 * 4, 1, 0, .9); // the dial tone, F major at last
        foreach (int n in new int[] { 0, 12, 24, 28, 31, 36, 48 }) r.Hit("piano", 136 * 4 + n * .004, 15, F + n, n == 48 ? .9 : .65); r.Chord("choir", 136, 2.5, F + 36, Home[0], .7); r.Hit("bell", 104 * 4, 4, F + 36, 1); r.Hit("bell", 120 * 4, 4, F + 36, .8);
        r.SnareRoll(86, 2, .1, .8); r.Marks("rise", 16, F + 48, .7, 36, 52, 68); r.Marks("rise", 16, F + 48, 1, 96); r.Marks("boom", 4, F, .7, 16, 24, 40, 56, 88); r.Marks("boom", 4, F, 1, 72, 104, 120); r.Marks("suck", 3, 0, 1, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 112, 120, 128);
        s.MasterLow = Env.Sweep("0 19000"); s.MasterCut = new Env("0 0, 102.1 0, 102.105 -60, 103.997 -60, 103.997 0"); s.MasterEq = "l 85 -1 0.7; p 260 -1 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.Ride = new Env("0 -6, 8 -6, 16 -5, 24 -4, 32 -3.2, 40 -3, 40 -2, 56 -1.6, 72 -1.2, 72 -.6, 88 -.6, 88 -6, 98 -5, 100 -3, 104 -3, 104 0, 128 0, 128 -2.4, 134 -3, 136 -5, 141 -5");

        r.PutDrums("20 -8, 28 -3, 40 -1, 72 0, 104 1, 128 -3, 132 -8", "32 -4, 40 -1, 72 0, 128 -3", 6.6, 3.1, .8);
        r.Put("bass", "", 0, delegate { return s.RollBass(r["bass"], new Env("16 .4, 24 .9, 40 1.1, 72 1.2, 88 1.4, 104 1.15, 128 1.2, 134 .4")); });
        r.Put("growl", "", 0, delegate { return s.Growl(r["growl"], new Env("56 .7, 72 1"), .4); });
        r.Put("piano", "8 0, 24 0, 88 0, 128 -1, 136 1", .5, delegate { return s.Piano(r["piano"], .32); });
        r.Put("ticker", "4 -5, 16 0, 24 -4, 128 -2", 0, delegate { return s.Ticker(r["ticker"]); }); r.Put("knock", "", -1, delegate { return s.Knock(r["knock"]); });
        r.Put("pluck", "8 -6, 24 0, 32 -4, 88 -4, 92 -6, 100 2, 104 -4, 128 0, 134 -6", 0, delegate { return s.Pluck(r["pluck"], new Env("8 380, 24 700, 40 600, 88 900, 92 400, 102 2200, 104 1000, 128 900, 134 350")); });
        r.Put("clock", "24 -6, 32 0, 104 0, 132 -10", 0, delegate { return s.Tine(r["clock"], 3.01, 1.5, 13, 7); });
        r.Put("acid", "56 -8, 64 -2, 72 0, 88 0", -.5, delegate { return s.Acid(r["acid"], new Env("56 .1, 64 .5, 72 .5, 80 .9, 88 1")); });
        r.Put("stabs", "40 -5, 56 -3, 72 0, 104 -1.5", 0, delegate { return s.Stabs(r["stabs"], 8, 5200); });
        Strip o = r.Put("organ", "40 0, 112 -3", 0, delegate { return s.Organ(r["organ"], "888800006", 2.4, .5, new Env("40 6.2")); }); o.Eq = "H 180 0 0.7; p 420 -2 0.9; p 2800 1 1.0"; o.Lufs = -21.5; o.Pump = .3; o.Room = .25; o.Hall = .18;
        Strip st = r.Put("stomp", "", 0, delegate { return s.Stomps(r["stomp"]); }); st.Eq = "H 45 0 0.7; p 250 -2 1.0"; st.Lufs = -27; st.Room = .6; st.Hall = .2; Strip he = r.Put("hey", "40 0, 112 -2", 0, delegate { return s.Shout(r["hey"], 18); }); he.Eq = "H 260 0 0.7; p 2800 1.5 1.0"; he.Lufs = -24; he.Room = .7; he.Hall = .45;
        r.Put("pad", "8 -5, 24 -3, 40 -3, 72 -3, 88 -3, 88 2, 102 5, 104 2, 134 1", 0, delegate { return s.Pad(r["pad"], Env.Sweep("8 500, 24 800, 40 1100, 72 1500, 88 1500, 88 600, 102 4000, 104 2800, 128 2200, 136 600"), .25, .35, .8); });
        r.Put("sub", "", 0, delegate { return s.Pad(r["sub"], new Env("0 160"), .3, .2, .7); });
        r.Put("choir", "72 -4, 88 -4, 88 -2, 102 3, 104 1", 0, delegate { return s.Choir(r["choir"], new Env("72 .6, 88 .7, 88 .05, 102 .9, 104 1, 128 .8, 140 .2"), .4, .5); });
        r.Put("keys", "24 0, 80 -3, 120 -4", 0, delegate { return s.Tine(r["keys"], 1, 1.4, 3, 1.1); });
        r.Put("caller", "32 -2, 80 -1.5, 88 -3, 100 0, 104 -1, 128 -1", 0, delegate { return s.Caller(r["caller"], .045, new Env("32 .3, 64 .6, 88 .7, 88 .05, 100 .4, 104 .9, 128 .9, 136 .4")); });
        r.Put("lead", "72 -1, 100 -2, 104 0", 0, delegate { return s.Lead(r["lead"], .03, new Env("72 .5, 88 .8, 100 .5, 104 .65, 128 1"), .7, 2.3); });
        r.Put("fall", "70 -20, 72 -3, 80 -5, 88 -5, 90 -40", 0, delegate { return s.Fall(70, 90, F, new Env("70 5, 88 8, 90 30")); });
        Strip bl = r.Put("bell", "", 0, delegate { return s.Bell(r["bell"], .9); }); bl.Eq = "H 300 0 0.7; h 5000 -3 0.7"; bl.Lufs = -27; bl.Hall = .3;
        r.Put("phone", "0 0, 5 0, 5 -3, 8 -3, 102 -3, 104 -3, 136 -10, 137.5 -3, 140 -3", 0, delegate { return s.Line(r.Phone, null, .05, .2, 7.4); });
        s.Render(System.IO.Path.Combine(dir, "10_the_fifth_signature.wav"), -11);
    }
}
