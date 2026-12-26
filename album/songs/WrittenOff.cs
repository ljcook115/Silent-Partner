// Track 9, "Written Off". Death. F minor, under a minute. A bar of the floor's music is stopped by hand, the heart goes on for a little,
// and the tune plays backwards. The three rising tones are what a telephone exchange plays for a number that is no longer in service.
public static class WrittenOff {
    internal const int F = 29, R = Rig.R;
    internal static readonly int[] Bass = { R, 0, 0, 0, R, 0, 0, 3, R, 0, 0, 0, R, -2, 0, 5 }, Acid = { 0, 0, 12, 0, 3, 0, 12, 10, 0, 0, 15, 0, 12, 0, 1, 3 };

    public static void Render(string dir) { Render(dir, false); }
    // In the game the floor's own music is what gets stopped, so that version starts at the first heartbeat and is quieter.
    public static void Render(string dir, bool game) {
        Song s = new Song(64, 12, 2); s.HallTime = 4.5; Rig r = new Rig(s);
        if (!game) for (int q = 0; q < 48; q++) { double t = q / 8.0; int k = q % 16; if (k % 4 == 0) r.Hit("kick", t, .25, F, 1); if (Bass[k] != R) r.Hit("bass", t, .1, F + Bass[k], k % 4 == 2 ? 1 : .62); r.Hit("acid", t, .13, F + 12 + Acid[k], k == 3 || k == 6 || k == 11 || k == 14 ? 1 : .6); r.Hit("hats", t, .05, k % 4 == 2 ? 1 : 0, k % 4 == 2 ? .9 : .35); if (k % 8 == 4) r.Hit("clap", t, .1, 0, 1); if (k == 0 || k == 3 || k == 6 || k == 11) foreach (int n in new int[] { 0, 3, 7 }) r.Hit("stabs", t, .1, F + 24 + n, 1); }
        double at = 5.4, gap = 1.05; for (int i = 0; i < 11; i++) { r.Hit("pulse", at, .5, F, 1 - i * .05); r.Hit("pulse", at + .3 + i * .012, .5, F, .6 - i * .03); at += gap; gap *= 1.13; }
        // Written forwards here, turned round below: what you hear is G, D flat, C, A flat
        r.Tune("back", 2, F + 36, new int[] { 3, 7, 8, 2 }, .9, 2); r.Tune("back", 2, F + 48, new int[] { 3, 7, 8, 2 }, .4, 2); r.Tune("back", 6, F + 36, new int[] { 3, 7, 8, 2 }, .7, 1);
        r.Chord("choir", 2, 4, F + 24, new int[] { 0, 7, 12, 15 }, .8); r.Chord("choir", 6, 3.4, F + 24, new int[] { -4, 3, 7, 12 }, .7); r.Hit("low", 6, 16, F + 12, 1); r.Hit("low", 24, 14, F + 8, .8);
        double[] sit = { 913.8, 1370.6, 1776.7 }; for (int i = 0; i < 3; i++) r.Phone.Add(new Song.Tone(38 + i * .4, .36, sit[i], sit[i], .32)); r.Phone.Add(new Song.Tone(40.6, 5, 415.3, 415.3, .24)); r.Hit("handset", 45.6, 1, 0, 1);
        if (!game) s.StopBar = .5; s.StopBeats = 3.4; s.MasterEq = "h 3500 2 0.6; h 9000 1.5 0.7";

        if (game) s.SkipBars = 1.33; else { r.PutDrums("", "", 6.6, 3.1, .5); r.Put("bass", "", 0, delegate { return s.RollBass(r["bass"], new Env("0 1.2")); }); r.Put("acid", "", 0, delegate { return s.Acid(r["acid"], new Env("0 .9")); }); r.Put("stabs", "", 0, delegate { return s.Stabs(r["stabs"], 9, 5200); }); }
        Strip p = r.Put("heart", "", -1, delegate { return s.Kick(r["pulse"], 7, 2, 0); }); p.Post = true; p.Room = 0; p.Hall = .06;
        Strip b = r.Put("piano", "", 0, delegate { return s.Tape(s.Backwards(s.Piano(r["back"], .3), 2, 8), new Env("2 .1, 8 .9"), new Env("0 0, 8 .5")); }); b.Post = true; b.Hall = .55; b.Room = 0;
        Strip c = r.Put("choir", "1.5 -8, 4 0, 9 -4", 1, delegate { return s.Choir(r["choir"], new Env("2 .05, 6 .25, 9 .02"), 2.2, 1.2); }); c.Post = true; c.Pump = 0;
        Strip l = r.Put("sub", "", 0, delegate { return s.Pad(r["low"], new Env("0 150"), 1.5, 1.2, .7); }); l.Post = true;
        r.Put("phone", "", -1, delegate { return s.Line(r.Phone, null, .05, 9, 11.4); });
        s.Render(System.IO.Path.Combine(dir, game ? "written_off.wav" : "09_written_off.wav"), game ? -19 : -14);
    }
}
