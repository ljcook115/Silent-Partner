// Track 2, "Please Hold". The lift between floors. F major, 80 bpm. Polite hold music on a wearing tape.
// The next floor is playing at 120, three beats to the hold music's two, and gets closer until the doors open on it.
using System;
public static class PleaseHold {
    internal const int F = 29, R = Rig.R;
    internal static readonly int[][] Major = { new int[] { 0, 4, 7, 11 }, new int[] { 4, 7, 11, 14 }, new int[] { 5, 9, 12, 16 }, new int[] { 2, 5, 9, 12 } }, MajorTune = { new int[] { 4, 7, 9, 2 }, new int[] { 4, 7, 11, 7 }, new int[] { 4, 9, 11, 7 }, new int[] { 5, 9, 7, 2 } };
    internal static readonly int[][] Minor = { new int[] { 0, 3, 7, 10 }, new int[] { 3, 7, 10, 14 }, new int[] { -4, 3, 7, 12 }, new int[] { 1, 5, 8, 12 } }, MinorTune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 1 } };
    internal static readonly int[] Low = { 0, 4, 5, 7 }, LowMinor = { 0, 3, -4, 1 }, Bass = { R, 0, 0, 0, R, 0, 0, 3, R, 0, 0, 0, R, -2, 0, 5 };

    // The hold music itself, sweet or sour, with the "you are on hold" pip sitting in the hole.
    internal static void Music(Rig r, int from, int to, bool sour) {
        for (int bar = from; bar < to; bar++) {
            int c = bar % 8 / 2; double b = bar * 4; int[] ch = sour ? Minor[c] : Major[c]; int low = (sour ? LowMinor : Low)[c];
            foreach (int q in new int[] { 0, 3, 6, 10, 12 }) foreach (int n in ch) r.Hit("comp", b + q / 4.0, .45, F + 24 + n, q == 0 ? .5 : .38);
            r.Hit("comp", b, 1.4, F + 12 + low, .8); r.Hit("comp", b + 1.5, .4, F + 12 + low + 7, .6); r.Hit("comp", b + 2, 1.4, F + 12 + low + 7, .7);
            for (int q = 0; q < 8; q++) r.Hit("brush", b + q / 2.0, .1, 3, q % 2 == 1 ? .7 : .4); foreach (int q in new int[] { 3, 6, 12 }) r.Hit("brush", b + q / 4.0, .1, 0, .35);
            if (bar % 2 == 0) { r.Tune("tune", bar, F + 36, sour ? MinorTune[c] : MajorTune[c], .9, 1); r.Phone.Add(new Song.Tone(b + 7, .45, 440, 440, .5)); } // the "you are on hold" pip sits in the hole
            if (sour && bar % 2 == 0) { r.Chord("pad", bar, 2, F + 24, new int[] { MinorTune[c][0], ch[0], ch[2] }, .9); r.Tune("murmur", bar, F + 36, MinorTune[c], 1, 1); }
        }
    }
    internal const string Phone = "H 380 0 0.7; H 330 0 0.7; L 3000 0 0.7; L 3600 0 0.7; p 1300 3 0.9";   // what a phone line leaves of it
    internal static Buf Tape(Rig r, Env wow, Env drop) {
        Song s = r.S; Buf a = s.Tine(r["tune"], 1, 1.1, 4, 1.3), b = s.Tine(r["comp"], 1, .7, 6, 2.6), c = s.Hats(r["brush"]); for (int i = 0; i < s.N; i++) { a.L[i] += b.L[i] * .55 + c.L[i] * .35; a.R[i] += b.R[i] * .55 + c.R[i] * .35; }
        return s.Tape(a, wow, drop);
    }

    public static void Render(string dir) {
        Song s = new Song(80, 43, 2.8); Rig r = new Rig(s); s.HallTime = 2.4;
        Music(r, 0, 24, false); Music(r, 24, 40, true);
        // The next floor: its own tempo, heard through the shaft
        for (int n = 0; n < 42 && 16 * 4 + n * 8 / 3.0 < 43 * 4; n++) { double at = 16 * 4 + n * 8 / 3.0, step = 1 / 6.0; if (n == 40) break; for (int q = 0; q < 16; q++) { double t = at + q * step; if (t >= 42.66 * 4) break; if (q % 4 == 0) r.Hit("kick", t, .3, F, 1); if (n >= 8 && Bass[q] != R) r.Hit("bass", t, .13, F + Bass[q], q % 4 == 2 ? 1 : .62); if (n >= 24) r.Hit("hats", t, .08, q % 4 == 2 ? 1 : 0, q % 4 == 2 ? .9 : .35); if (n >= 24 && q % 8 == 4) r.Hit("clap", t, .1, 0, 1); if (n >= 32 && Array.IndexOf(new int[] { 0, 3, 6, 11 }, q) >= 0) foreach (int x in new int[] { 0, 3, 7 }) r.Hit("stabs", t, .1, F + 24 + x, q == 0 ? 1 : .8); } }
        // Floors going by, then arriving
        for (int i = 0; i < 5; i++) r.Hit("ding", (8 + i * 8) * 4 - .5, 3, F + 59, .55); r.Hit("ding", 40 * 4, 4, F + 59, 1); r.Hit("ding", 40 * 4 + .55, 4, F + 55, 1); r.Hit("handset", .4, 1, 0, .8); r.Hit("handset", 40 * 4 - .3, 1, 0, .9); r.Hit("handset", 42.9 * 4, 1, 0, 1); r.Marks("suck", 3, 0, 1, 40);
        s.MasterLow = Env.Sweep("0 110, 16 110, 24 170, 32 300, 39.5 480, 40 700, 40.6 19000"); s.MasterCut = new Env("0 0, 42.66 0, 42.665 -60"); s.MasterEq = "l 85 -1 0.7; h 3500 1.5 0.6";
        s.Ride = new Env("0 0, 16 -14, 20 -8, 32 -4, 39.9 -3, 40 -2, 40.6 0");

        r.PutDrums("", "", 6.6, 3.1, .6);
        r.Put("bass", "", 0, delegate { return s.RollBass(r["bass"], new Env("16 1.1")); }); r.Put("stabs", "", 0, delegate { return s.Stabs(r["stabs"], 9, 5200); });
        Strip h = r.Put("hold", "0 0, 24 0, 32 -2, 39 -9, 40 -20", 0, delegate { return Tape(r, new Env("0 .04, 8 .12, 16 .3, 24 .6, 32 1, 40 1.3"), new Env("0 0, 8 .05, 16 .3, 24 .6, 32 1, 40 1.6")); });
        h.Eq = Phone; h.Lufs = -22.5; h.Post = true; h.Hall = .06; h.Width = .4;
        r.Put("murmur", "24 -4, 32 3, 39 5", 0, delegate { return s.Tape(s.Caller(r["murmur"], .08, new Env("24 .05, 40 .4")), new Env("24 .3, 40 .8"), new Env("24 0, 40 .3")); }).Post = true;
        Strip p = r.Put("pad", "24 -10, 32 0, 40 2", 0, delegate { return s.Pad(r["pad"], Env.Sweep("24 300, 40 1300"), .8, .5, .8); }); p.Post = true; p.Pump = 0;
        r.Put("phone", "0 -8, 24 -6, 40 -6", 0, delegate { return s.Line(r.Phone, null, .06, .1, 39.9); });
        Strip air = r.Put("air", "0 -10, 4 0, 24 2, 39 5, 40.5 -60", 0, delegate { return s.Air(0, 41, new Env("0 180, 24 260, 40 420")); }); air.Post = true;
        Strip d = r.Put("ding", "", 0, delegate { return s.Tine(r["ding"], 2, .4, 4, 1.3); }); d.Lufs = -26; d.Hall = .4; d.Post = true;
        s.Render(System.IO.Path.Combine(dir, "02_please_hold.wav"), -14);
    }
}
