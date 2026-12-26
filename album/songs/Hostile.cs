// Track 8, "Hostile". Combat. E flat minor, 134 bpm, from the game's hostile loops.
// For the first three minutes the tune is only a rhythm, four blows and a gap, used as a weapon. The notes arrive in the last.
public static class Hostile {
    internal const int E = 27, R = Rig.R;
    internal static readonly int[] Bass = { R, 0, 12, 0, R, 0, 0, 12, R, 0, 12, 0, R, 0, 3, 1 }, BassAlt = { R, 0, 12, 0, R, 0, 0, 12, R, 3, 3, 6, R, 5, 3, 1 }, Arp = { 0, R, 1, R, R, 7, R, R, 0, R, R, 8, R, 7, R, 3 }, Acid = { 0, 12, 0, 0, 1, 0, 13, 0, 0, 12, 0, 6, 0, 3, 15, 1 }, Stab = { 2, 5, 8, 14 }, Blows = { 0, 6, 12, 16 };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { 1, 5, 8 }, new int[] { 0, 3, 7 }, new int[] { -2, 1, 6 } }, Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 5, 8, 7, 1 }, new int[] { 3, 7, 10, 7 }, new int[] { 6, 10, 8, 1 } };
    internal static readonly int[] Roots = { 0, 1, 0, -2 };

    public static void Render(string dir) {
        Song s = new Song(134, 117, 2); Rig r = new Rig(s);
        for (int bar = 0; bar < 112; bar++) {
            int p = bar >= 76 && bar < 88 ? (bar - 76) % 8 : bar % 8, c = p / 2; double b = bar * 4; bool tune = Rig.In(bar, 88, 112), drop = Rig.In(bar, 48, 64, 76, 112), beat = drop || Rig.In(bar, 4, 46);
            int until = bar == 15 || bar == 23 || bar == 39 || bar == 87 ? 8 : bar == 7 ? 4 : 16;
            if (beat) { bool fill = drop && p == 7 && until == 16; r.Four("kick", bar, E + 7, fill ? 12 : until); if (fill) { r.Hit("kick", b + 2.5, .5, E + 7, 1); r.Hit("kick", b + 3.5, .5, E + 7, 1); } if (drop && bar % 2 == 1 && !fill) r.Hit("kick", b + 3.75, .3, E + 7, .75); if (until < 16 || fill) r.SnareRoll(bar + (fill ? .75 : .5), fill ? .25 : .5, .3, .9); r.Roll("bass", bar, E + (tune ? Roots[c] : 0), bar % 4 == 3 ? BassAlt : Bass, until); }
            if (Rig.In(bar, 64, 72)) for (int q = 0; q < 4; q += 2) { r.Hit("heart", b + q, .5, E + 7, 1); r.Hit("heart", b + q + .4, .5, E + 7, .55); }
            if (Rig.In(bar, 10, 46) || drop) r.Tops(bar, bar >= 16); if (Rig.In(bar, 32, 46, 56, 64, 88, 112)) r.Shaker(bar); if (Rig.In(bar, 56, 64, 76, 112)) r.Ride(bar); if (Rig.In(bar, 16, 46) || drop) r.Claps(bar); if (Rig.In(bar, 24, 46) || drop) r.Toms(bar);
            if (Rig.In(bar, 4, 40, 64, 75) || tune) r.Steps("pluck", bar, E + 24, Arp, 1, 0, 5, 11); if (Rig.In(bar, 24, 47, 72, 75) || drop) r.Steps("acid", bar, E + 12, Acid, 1.04, 1, 6, 9, 14);
            if (Rig.In(bar, 40, 46, 56, 64) || tune) r.Clock(bar, p, E + 48, Tune[c]); if (drop) foreach (int q in Stab) r.Chord("stabs", bar + q / 16.0, .05, E + 24, Chords[c], .62);
            if (bar % 2 == 0) {
                if (Rig.In(bar, 16, 46) || drop) foreach (int q in Blows) r.Chord("stabs", bar + q / 16.0, .1, E + 24, Chords[c], 1); // the tune with the notes taken out
                if (Rig.In(bar, 64, 72)) foreach (int q in Blows) { r.Hit("toms", b + q / 4.0, .3, 85, 1); r.Hit("snare", b + q / 4.0, .3, 0, .9); r.Hit("knock", b + q / 4.0, .3, 0, 1); }
                if (Rig.In(bar, 24, 46, 64, 74) || drop) r.Chord("pad", bar, 2, E + 24, Chords[c], .9); if (Rig.In(bar, 64, 74) || tune) r.Chord("choir", bar, 2, E + 36, Chords[c], .9);
                if (Rig.In(bar, 48, 64, 76, 88)) { r.Hit("siren", b, 3.9, E + 36, .9); r.Hit("siren", b + 4, 3.9, E + 42, .9); } // up a tritone and back, like the alarm it is
            }
        }
        for (int i = 0; i < 4; i++) foreach (int from in new int[] { 88, 96, 104 }) { r.Tune("lead", from + i * 2, E + (from == 88 ? 36 : 48), Tune[i], 1, 1); r.Tune("caller", from + i * 2, E + 36, Tune[i], 1, 1); }
        for (int bar = 72; bar < 75; bar++) foreach (int q in new int[] { 0, 3, 6, 8 }) { r.Hit("toms", bar * 4 + q / 4.0, .3, 85 + q * 6, 1); r.Hit("knock", bar * 4 + q / 4.0, .3, 0, 1); }
        // Four blows, a gap, four blows, and the gap is all that is left
        foreach (int bar in new int[] { 112, 114 }) foreach (int q in Blows) { double at = bar * 4 + q / 4.0; r.Hit("kick", at, .5, E + 7, 1); r.Hit("snare", at, .3, 0, 1); r.Hit("clap", at, .3, 0, 1); r.Hit("knock", at, .3, 0, 1); r.Hit("toms", at, .3, 85, 1); foreach (int n in new int[] { 0, 3, 7, 12 }) r.Hit("stabs", at, .3, E + 24 + n, 1); }
        // The engaged tone is the alarm
        for (int q = 0; q < 28; q++) r.Phone.Add(new Song.Tone(q, .5, 480, 620, .8)); r.Dial(r.Phone, "7014", 28, .5, .3, 1); for (int bar = 40; bar < 46; bar++) for (int q = 0; q < 4; q++) r.Blips.Add(new Song.Tone(bar * 4 + q + .5, .25, 480, 620, 1)); for (int bar = 64; bar < 75; bar++) for (int q = 0; q < 4; q++) r.Blips.Add(new Song.Tone(bar * 4 + q, .5, 480, 620, 1));
        r.SnareRoll(46, 2, .15, .95); r.SnareRoll(72, 3, .06, .9); r.Marks("rise", 16, E + 48, 1, 44); r.Marks("rise", 20, E + 48, 1, 70); r.Marks("boom", 4, E + 7, 1, 8, 48, 76, 88); r.Marks("boom", 4, E + 7, .6, 24, 64, 104); r.Marks("suck", 3, 0, 1, 8, 16, 24, 32, 40, 56, 64, 96, 104);
        s.MasterLow = Env.Sweep("0 170, 4 170, 7 900, 8 19000"); s.MasterCut = new Env("0 0, 75.5 0, 75.505 -60, 75.997 -60, 75.997 0"); s.MasterEq = "l 85 -.5 0.7; p 260 -1 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.Ride = new Env("0 -4, 8 -4, 8 -3.4, 24 -2.4, 46 -3.5, 48 -3.5, 48 -.6, 64 -.3, 64 -4, 74 -3.4, 76 -3, 76 -.5, 88 -.5, 88 0, 116 0");

        r.PutDrums("10 -5, 16 -2, 46 0, 88 1", "16 -3, 48 0", 7, 3.6, .7);
        r.Put("bass", "", 0, delegate { return s.RollBass(r["bass"], new Env("4 .5, 8 .9, 24 1.2, 46 1.7, 48 1.2, 64 1.4, 76 1.3, 112 1.5")); });
        r.Put("knock", "64 0, 111 0, 112 -3", 0, delegate { return s.Knock(r["knock"]); });
        r.Put("pluck", "4 0, 24 -4, 64 -3, 88 -7", 0, delegate { return s.Pluck(r["pluck"], new Env("4 500, 16 900, 40 600, 64 400, 74 1700, 88 800")); });
        r.Put("clock", "40 -6, 46 0, 88 -1", 0, delegate { return s.Tine(r["clock"], 3.01, 1.8, 14, 8); });
        r.Put("acid", "24 -8, 32 -2, 46 0, 48 .5, 72 -14, 75 -2, 76 .5, 88 -2.5", 0, delegate { return s.Acid(r["acid"], new Env("24 .1, 32 .4, 46 1, 48 .5, 56 1, 63 .6, 72 .1, 75 .7, 76 .7, 87 1, 88 .5, 104 .9, 112 1")); });
        r.Put("stabs", "16 -8, 24 -4, 46 -2, 48 .5, 88 -1.5, 111 -1.5, 112 1", 0, delegate { return s.Stabs(r["stabs"], 7, 6000); });
        r.Put("pad", "24 -8, 46 0, 48 -5, 64 -5, 64 2, 74 5, 76 -4, 88 0", 0, delegate { return s.Pad(r["pad"], Env.Sweep("24 400, 46 2600, 48 1100, 64 500, 74 3000, 76 1200, 88 1900, 112 2600"), .15, .25, .9); });
        r.Put("choir", "64 -4, 74 3, 88 0", 0, delegate { return s.Choir(r["choir"], new Env("64 .05, 74 .8, 88 .9"), .3, .3); });
        Strip si = r.Put("siren", "48 -8, 56 -2, 63 0, 76 -3, 87 1", 0, delegate { return s.Lead(r["siren"], .32, new Env("48 .3, 63 .9, 76 .5, 87 1"), .2, 3); }); si.Eq = "H 400 0 0.7; p 3000 -3 1.0"; si.Lufs = -28; si.Hall = .3; si.Pump = .4;
        r.Put("caller", "88 -2, 104 -1", 0, delegate { return s.Caller(r["caller"], .04, new Env("88 .6, 112 1")); });
        r.Put("lead", "", .5, delegate { return s.Lead(r["lead"], .028, new Env("88 .55, 104 .8, 112 1"), .7, 3); });
        r.Put("phone", "0 -5, 4 -5, 7 -3, 8 -5", 0, delegate { return s.Line(r.Phone, null, .04, 0, 7.6); });
        s.Render(System.IO.Path.Combine(dir, "08_hostile.wav"), -10.5);
    }
}
