// Track 3, "Closing". F minor, 128 bpm. Bass, pluck, acid and chords are the game's closing loops from tools/make_audio.ps1.
// The tune is new: four notes and a hole. It never touches F.
using System;
using System.Collections.Generic;

public static class Closing {
    internal const int F = 29, R = -99;           // F1; a rest
    internal static readonly int[] Bass = { R, 0, 0, 0, R, 0, 0, 3, R, 0, 0, 0, R, -2, 0, 5 }, BassAlt = { R, 0, 0, 0, R, 0, 3, 3, R, 5, 5, 3, R, -2, -2, 1 };
    internal static readonly int[] Arp = { 0, R, R, 7, R, R, 3, R, R, 10, R, R, 7, R, 12, R }, Acid = { 0, 0, 12, 0, 3, 0, 12, 10, 0, 0, 15, 0, 12, 0, 1, 3 }, Stab = { 0, 3, 6, 11 };
    internal static readonly int[][] Chords = { new int[] { 0, 3, 7 }, new int[] { -2, 3, 7 }, new int[] { -4, 0, 8 }, new int[] { 1, 5, 8 } }; // two bars each
    internal static readonly int[][] Tune = { new int[] { 3, 7, 8, 2 }, new int[] { 3, 7, 10, 7 }, new int[] { 3, 8, 10, 7 }, new int[] { 5, 8, 7, 1 } };
    internal static readonly double[] TuneAt = { 0, 6, 12, 16 }, TuneLen = { 5.7, 5.7, 3.8, 10 }; // sixteenths

    // When the bass follows the chords: where its root, 3, 5, -2 and 1 go over each chord.
    static int Follow(int chord, int n) {
        int[][] to = { new int[] { 0, 3, 5, -2, 1 }, new int[] { -2, 3, 7, -5, -4 }, new int[] { -4, 3, 8, -5, -5 }, new int[] { 1, 5, 8, -4, 1 } };
        return to[chord][n == 0 ? 0 : n == 3 ? 1 : n == 5 ? 2 : n == -2 ? 3 : 4];
    }
    // Small gaps in the beat at the end of a phrase.
    static bool Hole(int bar, int q) { return (bar == 15 || bar == 31 || bar == 47) && q >= 8 || (bar == 23 || bar == 39) && q >= 12; }
    static bool In(int bar, int from, int to) { return bar >= from && bar < to; }
    static List<Note> Theme(int bar, int octave, double vel, params int[] phrases) {
        List<Note> l = new List<Note>(); foreach (int p in phrases) { for (int i = 0; i < 4; i++) l.Add(new Note(bar * 4 + TuneAt[i] / 4, TuneLen[i] / 4, F + octave * 12 + Tune[p][i], vel * (i == 3 ? 1 : .85))); bar += 2; } return l;
    }

    public static void Render(string dir) {
        Song s = new Song(128, 114, 2.5);
        List<Note> kick = new List<Note>(), heart = new List<Note>(), bass = new List<Note>(), hats = new List<Note>(), ride = new List<Note>(), clap = new List<Note>(), toms = new List<Note>(), snare = new List<Note>();
        List<Note> pluck = new List<Note>(), clock = new List<Note>(), acid = new List<Note>(), stab = new List<Note>(), pad = new List<Note>(), choir = new List<Note>(), keys = new List<Note>(), lead = new List<Note>(), caller = new List<Note>(), sub = new List<Note>();
        List<Song.Tone> line = new List<Song.Tone>(), blips = new List<Song.Tone>(); string number = "7014";

        for (int bar = 0; bar < 112; bar++) {
            int p = bar % 8, chord = p / 2; double b = bar * 4; bool drop = In(bar, 56, 72) || In(bar, 88, 104), follow = In(bar, 40, 48) || In(bar, 88, 104), fill = p == 7;
            // Drums
            if ((In(bar, 4, 54) || In(bar, 56, 72) || In(bar, 88, 110)) && bar != 7) for (int q = 0; q < 16; q++) { bool hit = q % 4 == 0; if (fill && drop) { if (q == 12) hit = false; if (q == 10 || q == 14) hit = true; } if (hit && !Hole(bar, q)) kick.Add(new Note(b + q / 4.0, .5, F, 1)); }
            if (In(bar, 80, 86)) { heart.Add(new Note(b, .5, F, 1)); heart.Add(new Note(b + .5, .5, F, .55)); }
            if (In(bar, 16, 55) || drop || In(bar, 104, 108)) for (int q = 0; q < 16; q++) {
                bool open = q % 4 == 2 && !In(bar, 16, 20) && !In(bar, 48, 52); int step = bar * 16 + q;
                hats.Add(new Note(b + q / 4.0 + (q % 2 == 1 ? .012 : 0), .1, open ? 1 : 0, open ? .9 : q % 4 == 0 ? .2 : .34 + .14 * Math.Sin(step * 1.7)));
            }
            if (In(bar, 32, 48) || In(bar, 92, 104)) for (int q = 0; q < 16; q++) hats.Add(new Note(b + q / 4.0, .1, 3, q % 4 == 2 ? .5 : q % 2 == 0 ? .2 : .32));
            if (In(bar, 88, 104) || In(bar, 64, 72)) for (int q = 0; q < 8; q++) ride.Add(new Note(b + q / 2.0, .5, 2, q % 2 == 1 ? 1 : .55));
            if (In(bar, 24, 54) || drop || In(bar, 104, 108)) {
                clap.Add(new Note(b + 1, .2, 0, 1)); clap.Add(new Note(b + 3, .2, 0, 1)); if (p == 3 || p == 7) clap.Add(new Note(b + 3.75, .2, 0, .45));
                toms.Add(new Note(b + 1.75, .2, 110, .8)); toms.Add(new Note(b + 3.5, .2, 150, .9)); if (bar % 2 == 1) toms.Add(new Note(b + 2.75, .2, 125, .7));
            }
            if (fill && (drop || In(bar, 16, 48))) for (int q = 12; q < 16; q++) snare.Add(new Note(b + q / 4.0, .1, 0, .3 + (q - 12) * .16));
            // The game's own lines
            if (In(bar, 4, 54) && bar != 7 || drop || In(bar, 104, 111)) { int[] pat = bar % 4 == 3 ? BassAlt : Bass; for (int q = 0; q < 16; q++) if (pat[q] != R && !Hole(bar, q)) bass.Add(new Note(b + q / 4.0, .2, F + (follow ? Follow(chord, pat[q]) : pat[q]), (q % 4 == 2 ? 1 : .62) * (.75 + .25 * Math.Sin((bar * 16 + q) * Math.PI / 32)))); }
            if (In(bar, 4, 86) || In(bar, 88, 112)) for (int q = 0; q < 16; q++) if (Arp[q] != R) pluck.Add(new Note(b + q / 4.0, .25, F + 24 + Arp[q], q == 0 ? 1 : .8));
            if (In(bar, 48, 72) || In(bar, 80, 86) || In(bar, 88, 104)) for (int q = 0; q < 16; q++) if (!(fill && q >= 14)) acid.Add(new Note(b + q / 4.0, .26, F + 12 + Acid[q], q == 3 || q == 6 || q == 11 || q == 14 ? 1 : .6));
            if (drop || In(bar, 44, 54)) foreach (int q in Stab) foreach (int n in Chords[chord]) stab.Add(new Note(b + q / 4.0, .25, F + 24 + n, (q == 0 ? 1 : .8) * (drop ? 1 : .6)));
            // The tune as a machine: four notes and a rest, five steps long against sixteen
            if (In(bar, 24, 32) || In(bar, 40, 54) || drop || In(bar, 104, 110)) for (int q = 0; q < 16; q++) { int k = (p * 16 + q) % 5; if (k < 4) clock.Add(new Note(b + q / 4.0, .2, F + 48 + Tune[chord][k], k == 0 ? .9 : .6)); }
            // Harmony
            if (bar % 2 == 0 && (In(bar, 24, 86) || In(bar, 88, 106))) {
                foreach (int n in Chords[chord]) { pad.Add(new Note(b, 7.9, F + 24 + n, .9)); if (In(bar, 72, 104)) choir.Add(new Note(b, 7.9, F + 36 + n, .9)); }
                pad.Add(new Note(b, 7.9, F + 36 + Chords[chord][1], .6)); if (In(bar, 72, 86)) sub.Add(new Note(b, 7.6, F + 12 + Follow(chord, 0), 1));
            }
            if (bar % 2 == 0 && In(bar, 72, 86)) { double roll = 0; foreach (int n in new int[] { Chords[chord][0] - 12, Chords[chord][0], Chords[chord][1], Chords[chord][2], Chords[chord][1] + 12 }) { keys.Add(new Note(b + roll, 7, F + 24 + n, .42)); roll += .035; } }
        }

        // The tune
        caller.AddRange(Theme(32, 3, 1, 0, 1, 2, 3)); caller.AddRange(Theme(40, 3, 1, 0, 1, 2, 3)); caller.AddRange(Theme(80, 3, .8, 0, 1, 2)); caller.AddRange(Theme(88, 3, 1, 0, 1, 2, 3)); caller.AddRange(Theme(96, 3, 1, 0, 1, 2, 3));
        keys.AddRange(Theme(72, 3, .95, 0, 1, 2, 3)); keys.AddRange(Theme(80, 4, .5, 0, 1, 2));
        lead.AddRange(Theme(86, 3, 1, 0)); lead.AddRange(Theme(88, 3, .95, 0, 1, 2, 3)); lead.AddRange(Theme(96, 4, 1, 0, 1, 2, 3));
        for (int bar = 64; bar < 72; bar += 2) { int[] t = Tune[(bar - 64) / 2]; double[] at = { 0, .75, 1.5, 2 }, len = { .6, .6, .4, 1.1 }; for (int rep = 0; rep < 2; rep++) for (int i = 0; i < 4; i++) lead.Add(new Note((bar + rep) * 4 + at[i], len[i], F + 36 + t[i], i == 3 ? 1 : .8)); }

        List<Note> murmur = new List<Note>(); foreach (int b in new int[] { 12, 20, 28 }) murmur.AddRange(Theme(b, 3, 1, 0)); // someone on the line, before we can hear them properly

        // The phone. Dial tone, four digits, one ring; later a digit in each hole the tune leaves; at the end the engaged tone.
        List<Note> handset = new List<Note> { new Note(.5, 1, 0, 1), new Note(29.5, 1, 0, .8), new Note(450.2, 1, 0, 1) };
        line.Add(new Song.Tone(.8, 10.2, 349.23, 440, .8)); for (int i = 0; i < 4; i++) { double[] d = Song.Digit(number[i]); line.Add(new Song.Tone(11 + i, .42, d[0], d[1], 1)); }
        line.Add(new Song.Tone(20, 4.2, 440, 480, .75)); for (int i = 0; i < 4; i++) line.Add(new Song.Tone(440 + i * 2, 1, 480, 620, .8));
        foreach (int from in new int[] { 40, 96 }) for (int i = 0; i < 4; i++) { double[] d = Song.Digit(number[i]); blips.Add(new Song.Tone((from + i * 2) * 4 + 7, .4, d[0], d[1], 1)); }

        for (int q = 0; q < 32; q++) snare.Add(new Note(54 * 4 + q / 4.0, .1, 0, .18 + q / 32.0 * .75)); for (int q = 0; q < 32; q++) if (q >= 16 || q % 2 == 0) snare.Add(new Note(84 * 4 + q / 4.0, .1, 0, .12 + q / 32.0 * .7));
        List<Note> rise = new List<Note> { new Note(28 * 4, 16, F + 48, .5), new Note(52 * 4, 16, F + 48, 1), new Note(80 * 4, 24, F + 48, 1) };
        List<Note> boom = new List<Note>(), suck = new List<Note>(); foreach (int b in new int[] { 8, 16, 32, 56, 72, 86, 88, 104 }) boom.Add(new Note(b * 4, 4, F, b == 56 || b == 88 ? 1 : .6)); foreach (int b in new int[] { 8, 16, 24, 32, 40, 48, 64, 72, 96, 104 }) suck.Add(new Note(b * 4, 3, 0, 1));

        // The track is first heard through the floor. The lift doors open over bars 8 to 16, and close again at the end.
        s.MasterLow = Env.Sweep("0 150, 4 150, 7 210, 8 300, 14 2600, 16 19000, 106 19000, 111 380, 113 200");
        s.Ride = new Env("0 -5, 4 -7, 8 -5, 16 -4, 24 -3.5, 32 -2.2, 48 -2.5, 54 -4, 56 -4, 56 -.4, 72 0, 72 -4.5, 80 -4.5, 86 -2, 88 -2, 88 0, 104 0, 104 -2.5, 111 -4");
        s.MasterEq = "l 85 -1 0.7; p 260 -1 0.8; h 3500 2 0.6; h 9000 1.5 0.7";
        s.MasterCut = new Env("0 0, 87.62 0, 87.625 -60, 87.997 -60, 87.997 0"); // where the fifth note belongs
        List<Note> pushes = new List<Note>(kick); foreach (Note h in heart) pushes.Add(new Note(h.At, h.Len, 0, h.Vel * .6)); s.Duck(pushes);

        s.Add("kick", new Strip { Eq = "H 32 0 0.7; l 52 -3 0.7; p 105 2 1.0; p 320 -3 1.0; h 2500 4 0.7", Lufs = -19.5 }, delegate { return s.Kick(kick, 6.6, 3.1, .8); });
        s.Add("heart", new Strip { Eq = "H 32 0 0.7; L 900 0 0.7", Lufs = -24, Room = .2 }, delegate { return s.Kick(heart, 6, 2.2, 0); });
        s.Add("bass", new Strip { Eq = "H 30 0 0.7; p 52 -3 1.0; p 130 2.5 0.8; p 330 -2.5 1.0; h 1200 5 0.7", Lufs = -20.5, Pump = .95 }, delegate { return s.RollBass(bass, new Env("8 .8, 31 1.1, 48 .9, 54 1.5, 56 1.15, 72 1.3, 88 1.25, 104 1.4, 111 .5")); });
        s.Add("hats", new Strip { Eq = "H 3000 0 0.7; p 8500 -2 1.0", Lufs = -26, Gain = new Env("16 -7, 20 -2, 32 -1, 54 0, 88 0, 88 1, 104 0, 108 -10"), Pump = .15 }, delegate { return s.Hats(hats); });
        s.Add("ride", new Strip { Eq = "H 2500 0 0.7; p 7000 -2 1.0", Lufs = -30, Pump = .3, Room = .1 }, delegate { return s.Hats(ride); });
        s.Add("clap", new Strip { Eq = "H 170 0 0.7; p 450 -2 1.0; p 3000 -1.5 1.0; h 6000 1 0.7", Lufs = -23, Room = .5, Hall = .06, Gain = new Env("24 -3, 32 -1.5, 56 0") }, delegate { return s.Claps(clap); });
        s.Add("toms", new Strip { Eq = "H 80 0 0.7; h 3000 3 0.7", Lufs = -29, Room = .4, Echo = .12 }, delegate { return s.Toms(toms); });
        s.Add("snare", new Strip { Eq = "H 160 0 0.7; p 500 -3 1.0", Lufs = -26.5, Room = .5, Hall = .12 }, delegate { return s.Snare(snare); });
        s.Add("pluck", new Strip { Eq = "H 130 0 0.7; p 300 -3 0.9; h 2500 4 0.7", Lufs = -25.5, Pump = .4, Hall = .3, Echo = .5, Gain = new Env("4 0, 32 0, 32 -5, 48 -5, 54 0, 56 -5, 72 -5, 72 -2, 86 1, 88 -5, 104 -5, 104 0, 112 0") }, delegate { return s.Pluck(pluck, new Env("4 420, 24 760, 32 480, 54 1300, 56 700, 72 500, 86 1900, 88 800, 104 700, 112 380")); });
        s.Add("clock", new Strip { Eq = "H 500 0 0.7; p 3000 -2 1.0", Lufs = -29, Pump = .5, Hall = .25, Echo = .35, Width = 1.5, Gain = new Env("24 -12, 30 0, 56 0, 56 -2, 72 -2, 88 -1, 104 0, 110 -20") }, delegate { return s.Tine(clock, 3.01, 1.5, 13, 7); });
        s.Add("acid", new Strip { Eq = "H 180 0 0.7; p 350 -2 0.9; p 3000 -2 1.2; h 5000 2 0.7", Lufs = -24.5, Pump = .55, Echo = .1, Hall = .05, Gain = new Env("48 -14, 54 -1, 56 0, 72 0, 80 -20, 86 -4, 88 -1.5, 96 -1.5, 104 0") }, delegate { return s.Acid(acid, new Env("48 .08, 54 .7, 56 .35, 60 1, 64 .4, 71 1, 72 .9, 80 .06, 86 .55, 88 .5, 92 1, 96 .55, 102 1, 104 .7")); });
        s.Add("stabs", new Strip { Eq = "H 180 0 0.7; p 350 -2.5 0.9; h 5000 3 0.7", Lufs = -24, Room = .3, Hall = .14, Echo = .08, Pump = .25, Gain = new Env("44 -5, 56 -5, 56 0, 72 0, 88 -1.5") }, delegate { return s.Stabs(stab, 8, 5200); });
        s.Add("pad", new Strip { Eq = "H 170 0 0.7; p 320 -3 0.9", Lufs = -29, Pump = .75, Hall = .3, Width = 1.3, Gain = new Env("24 -8, 32 -1, 48 -1, 56 -4, 72 -4, 72 3, 86 5, 88 0, 104 0, 107 -14") }, delegate { return s.Pad(pad, Env.Sweep("24 420, 32 900, 48 900, 54 2200, 56 1100, 72 1100, 72 600, 80 1000, 86 4200, 88 1900, 104 2300, 107 500"), .25, .3, .8); });
        s.Add("sub", new Strip { Eq = "H 30 0 0.7; L 180 0 0.7", Lufs = -27 }, delegate { return s.Pad(sub, new Env("0 160"), .3, .2, .7); });
        s.Add("choir", new Strip { Eq = "H 250 0 0.7; p 500 -2 1.0", Lufs = -30, Pump = .5, Hall = .55, Width = 1.3, Gain = new Env("72 -8, 80 0, 86 4, 88 0") }, delegate { return s.Choir(choir, new Env("72 .1, 80 .3, 86 1, 88 .8, 104 .9"), .5, .5); });
        s.Add("keys", new Strip { Eq = "H 120 0 0.7; p 400 -2 1.0; h 4000 2 0.7", Lufs = -23.5, Hall = .35, Echo = .22 }, delegate { return s.Tine(keys, 1, 1.5, 3, 1.1); });
        s.Add("caller", new Strip { Eq = "H 260 0 0.7; p 900 -1.5 1.0; p 2600 2 0.9; h 7000 3 0.7", Lufs = -20.5, Hall = .32, Echo = .28, Pump = .2, Gain = new Env("32 0, 80 0, 80 -2, 88 -2, 88 -1.5") }, delegate { return s.Caller(caller, .045, new Env("32 .35, 40 .5, 48 .75, 80 .15, 86 .6, 88 .8, 104 1")); });
        s.Add("murmur", new Strip { Eq = "H 520 0 0.8; H 520 0 0.6; L 2600 0 0.8", Lufs = -30, Hall = .5, Echo = .5, Pan = -.3 }, delegate { return s.Caller(murmur, .06, new Env("0 .2")); });
        s.Add("lead", new Strip { Eq = "H 240 0 0.7; p 350 -2 0.9; p 3200 -1 1.2; h 6000 2 0.7", Lufs = -21.5, Hall = .22, Echo = .26, Pump = .25, Gain = new Env("64 -3, 72 -3, 86 0, 88 0, 96 -1") }, delegate { return s.Lead(lead, .03, new Env("64 .35, 71 .8, 86 .9, 88 .55, 96 .75, 104 1"), .7, 2.4); });
        s.Add("rise", new Strip { Eq = "H 250 0 0.7", Lufs = -27, Hall = .2 }, delegate { return s.Rise(rise); });
        s.Add("boom", new Strip { Eq = "H 28 0 0.7; p 300 -3 1.0", Lufs = -23, Hall = .25 }, delegate { return s.Impact(boom); });
        s.Add("suck", new Strip { Lufs = -30, Hall = .15 }, delegate { return s.Suck(suck); });
        s.Add("phone", new Strip { Lufs = -28.5, Post = true, Hall = .07, Gain = new Env("0 0, 5 0, 5 -3, 7 -3, 110 -2, 111 -4, 112 -8") }, delegate { return s.Line(line, new Env("0 0, 1.3 0, 2.5 -24.7, 3 -24.7, 3.001 0"), .05, .2, 7.38); });
        s.Add("blips", new Strip { Lufs = -31, Echo = .35, Hall = .2, Pan = .25 }, delegate { return s.Line(blips, null, 0, 0, 0); });
        s.Add("handset", new Strip { Eq = "H 180 0 0.7; L 4000 0 0.7", Lufs = -29, Post = true, Hall = .08 }, delegate { return s.Handset(handset); });
        s.Render(System.IO.Path.Combine(dir, "03_closing.wav"), -11);
    }
}
