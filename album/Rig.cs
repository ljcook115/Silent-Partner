// The album's house setup: Closing's instruments with their tone and levels, plus shorthand for writing parts.
// Songs name a part ("bass", "lead2"), fill it with notes, then Put it on the desk.
using System;
using System.Collections.Generic;

public class Rig {
    public const int R = -99;   // a rest
    public readonly Song S; public readonly List<Song.Tone> Phone = new List<Song.Tone>(), Blips = new List<Song.Tone>();
    readonly Dictionary<string, List<Note>> parts = new Dictionary<string, List<Note>>();
    static readonly double[] TuneAt = { 0, 6, 12, 16 }, TuneLen = { 5.7, 5.7, 3.8, 10 }; // sixteenths over two bars, then the hole
    public Rig(Song s) { S = s; }
    public List<Note> this[string part] { get { if (!parts.ContainsKey(part)) parts[part] = new List<Note>(); return parts[part]; } }

    // Is this bar inside any of the from-to pairs?
    public static bool In(int bar, params int[] spans) { for (int i = 0; i < spans.Length; i += 2) if (bar >= spans[i] && bar < spans[i + 1]) return true; return false; }
    public void Hit(string part, double beat, double len, double pitch, double vel) { this[part].Add(new Note(beat, len, pitch, vel)); }
    // A pattern in sixteenths. The steps listed at the end are accented.
    public void Steps(string part, int bar, double root, int[] pat, double len, params int[] loud) { for (int q = 0; q < pat.Length; q++) if (pat[q] != R) Hit(part, bar * 4 + q / 4.0, len / 4, root + pat[q], Array.IndexOf(loud, q) >= 0 ? 1 : .6); }
    public void Roll(string part, int bar, int root, int[] pat, int until) { for (int q = 0; q < until; q++) if (pat[q % pat.Length] != R) Hit(part, bar * 4 + q / 4.0, .2, root + pat[q % pat.Length], (q % 4 == 2 ? 1 : .62) * (.75 + .25 * Math.Sin((bar * 16 + q) * Math.PI / 32))); }
    public void Four(string part, int bar, double pitch, int until) { for (int q = 0; q < until; q += 4) Hit(part, bar * 4 + q / 4.0, .5, pitch, 1); }
    public void Tops(int bar, bool open) { for (int q = 0; q < 16; q++) { bool o = open && q % 4 == 2; Hit("hats", bar * 4 + q / 4.0 + (q % 2 == 1 ? .012 : 0), .1, o ? 1 : 0, o ? .9 : q % 4 == 0 ? .2 : .34 + .14 * Math.Sin((bar * 16 + q) * 1.7)); } }
    public void Shaker(int bar) { for (int q = 0; q < 16; q++) Hit("hats", bar * 4 + q / 4.0, .1, 3, q % 4 == 2 ? .5 : q % 2 == 0 ? .2 : .32); }
    public void Ride(int bar) { for (int q = 0; q < 8; q++) Hit("ride", bar * 4 + q / 2.0, .5, 2, q % 2 == 1 ? 1 : .55); }
    public void Claps(int bar) { Hit("clap", bar * 4 + 1, .2, 0, 1); Hit("clap", bar * 4 + 3, .2, 0, 1); if (bar % 4 == 3) Hit("clap", bar * 4 + 3.75, .2, 0, .45); }
    public void Toms(int bar) { Hit("toms", bar * 4 + 1.75, .2, 110, .8); Hit("toms", bar * 4 + 3.5, .2, 150, .9); if (bar % 2 == 1) Hit("toms", bar * 4 + 2.75, .2, 125, .7); }
    public void SnareRoll(double fromBar, double bars, double from, double to) { int n = (int)(bars * 16); for (int q = 0; q < n; q++) Hit("snare", fromBar * 4 + q / 4.0, .1, 0, from + (to - from) * q / n); }
    public void Chord(string part, double bar, double bars, int root, int[] chord, double vel) { foreach (int n in chord) Hit(part, bar * 4, bars * 4 - .1, root + n, vel); }
    // One phrase of the tune: four notes and a hole. Stretch 2 plays it at half speed.
    public void Tune(string part, double bar, int root, int[] phrase, double vel, double stretch) { for (int i = 0; i < 4; i++) Hit(part, bar * 4 + TuneAt[i] / 4 * stretch, TuneLen[i] / 4 * stretch, root + phrase[i], vel * (i == 3 ? 1 : .85)); }
    // The tune as a machine: four notes and a rest, five steps long against sixteen.
    public void Clock(int bar, int inPhrase, int root, int[] phrase) { for (int q = 0; q < 16; q++) { int k = (inPhrase * 16 + q) % 5; if (k < 4) Hit("clock", bar * 4 + q / 4.0, .2, root + phrase[k], k == 0 ? .9 : .6); } }
    public void Dial(List<Song.Tone> to, string number, double beat, double gap, double len, double vel) { for (int i = 0; i < number.Length; i++) { double[] d = Song.Digit(number[i]); to.Add(new Song.Tone(beat + i * gap, len, d[0], d[1], vel)); } }
    public void Marks(string part, double len, double pitch, double vel, params double[] bars) { foreach (double b in bars) Hit(part, b * 4, len, pitch, vel); }

    static Strip House(string part) {
        switch (part) {
            case "kick": return new Strip { Eq = "H 32 0 0.7; l 52 -3 0.7; p 105 2 1.0; p 320 -3 1.0; h 2500 4 0.7", Lufs = -19.5 };
            case "heart": return new Strip { Eq = "H 32 0 0.7; L 900 0 0.7", Lufs = -24, Room = .2 };
            case "bass": return new Strip { Eq = "H 30 0 0.7; p 52 -3 1.0; p 130 2.5 0.8; p 330 -2.5 1.0; h 1200 5 0.7", Lufs = -20.5, Pump = .95 };
            case "growl": return new Strip { Eq = "H 30 0 0.7; p 55 -2 1.0; p 120 2 0.8; p 320 -2 1.0; h 3500 -2 0.7", Lufs = -21, Pump = .8, Width = .8 };
            case "sub": return new Strip { Eq = "H 30 0 0.7; L 180 0 0.7", Lufs = -27 };
            case "hats": return new Strip { Eq = "H 3000 0 0.7; p 8500 -2 1.0", Lufs = -26, Pump = .15 };
            case "ride": return new Strip { Eq = "H 2500 0 0.7; p 7000 -2 1.0", Lufs = -30, Pump = .3, Room = .1 };
            case "clap": return new Strip { Eq = "H 170 0 0.7; p 450 -2 1.0; p 3000 -1.5 1.0; h 6000 1 0.7", Lufs = -23, Room = .5, Hall = .06 };
            case "toms": return new Strip { Eq = "H 80 0 0.7; h 3000 3 0.7", Lufs = -29, Room = .4, Echo = .12 };
            case "snare": return new Strip { Eq = "H 160 0 0.7; p 500 -3 1.0", Lufs = -26.5, Room = .5, Hall = .12 };
            case "knock": return new Strip { Eq = "H 60 0 0.7; p 900 1 1.0", Lufs = -23, Room = .5, Hall = .25 };
            case "ticker": return new Strip { Eq = "H 700 0 0.7; p 3400 -2 1.0", Lufs = -29, Room = .35, Hall = .06 };
            case "pluck": return new Strip { Eq = "H 130 0 0.7; p 300 -3 0.9; h 2500 4 0.7", Lufs = -25.5, Pump = .4, Hall = .3, Echo = .5 };
            case "clock": return new Strip { Eq = "H 500 0 0.7; p 3000 -2 1.0", Lufs = -29, Pump = .5, Hall = .25, Echo = .35, Width = 1.5 };
            case "acid": return new Strip { Eq = "H 180 0 0.7; p 350 -2 0.9; p 3000 -2 1.2; h 5000 2 0.7", Lufs = -24.5, Pump = .55, Echo = .1, Hall = .05 };
            case "stabs": return new Strip { Eq = "H 180 0 0.7; p 350 -2.5 0.9; h 5000 3 0.7", Lufs = -24, Room = .3, Hall = .14, Echo = .08, Pump = .25 };
            case "pad": return new Strip { Eq = "H 170 0 0.7; p 320 -3 0.9", Lufs = -29, Pump = .75, Hall = .3, Width = 1.3 };
            case "choir": return new Strip { Eq = "H 250 0 0.7; p 500 -2 1.0", Lufs = -30, Pump = .5, Hall = .55, Width = 1.3 };
            case "keys": return new Strip { Eq = "H 120 0 0.7; p 400 -2 1.0; h 4000 2 0.7", Lufs = -23.5, Hall = .35, Echo = .22 };
            case "piano": return new Strip { Eq = "H 70 0 0.7; p 300 -2 0.9; h 3500 2 0.7", Lufs = -23, Hall = .3, Room = .12 };
            case "caller": return new Strip { Eq = "H 260 0 0.7; p 900 -1.5 1.0; p 2600 2 0.9; h 7000 3 0.7", Lufs = -20.5, Hall = .32, Echo = .28, Pump = .2 };
            case "murmur": return new Strip { Eq = "H 520 0 0.8; H 520 0 0.6; L 2600 0 0.8", Lufs = -30, Hall = .5, Echo = .5, Pan = -.3 };
            case "lead": return new Strip { Eq = "H 240 0 0.7; p 350 -2 0.9; p 3200 -1 1.2; h 6000 2 0.7", Lufs = -21.5, Hall = .22, Echo = .26, Pump = .25 };
            case "fall": return new Strip { Eq = "H 200 0 0.7; p 3000 -2 1.0", Lufs = -29, Hall = .35, Pump = .4, Width = 1.3 };
            case "air": return new Strip { Eq = "H 200 0 0.7", Lufs = -33, Hall = .1, Width = 1.4 };
            case "lungs": return new Strip { Eq = "H 160 0 0.7; h 5000 -4 0.7", Lufs = -29, Room = .25, Hall = .12 };
            case "rise": return new Strip { Eq = "H 250 0 0.7", Lufs = -27, Hall = .2 };
            case "boom": return new Strip { Eq = "H 28 0 0.7; p 300 -3 1.0", Lufs = -23, Hall = .25 };
            case "suck": return new Strip { Lufs = -30, Hall = .15 };
            case "phone": return new Strip { Lufs = -28.5, Post = true, Hall = .07 };
            case "blips": return new Strip { Lufs = -31, Echo = .35, Hall = .2, Pan = .25 };
            case "handset": return new Strip { Eq = "H 180 0 0.7; L 4000 0 0.7", Lufs = -29, Post = true, Hall = .08 };
            default: return new Strip();
        }
    }
    // Puts a part on the desk with the house tone. Gain is dB over bars, "" to leave it alone. Lift is dB above the usual level.
    // The strip comes back so a song can change a send or two.
    public Strip Put(string part, string gain, double lift, Func<Buf> make) {
        Strip s = House(part.TrimEnd('1', '2', '3', '4')); if (gain != "") s.Gain = new Env(gain); s.Lufs += lift; S.Add(part, s, make); return s;
    }
    // Drums and fixtures every track shares, for whichever of them have notes. Gains as in Put.
    public void PutDrums(string hats, string clap, double fade, double drive, double rumble) {
        Song s = S; List<Note> pushes = new List<Note>(this["kick"]); foreach (Note h in this["heart"]) pushes.Add(new Note(h.At, h.Len, 0, h.Vel * .6)); s.Duck(pushes);
        Put("kick", "", 0, delegate { return s.Kick(this["kick"], fade, drive, rumble); });
        if (this["heart"].Count > 0) Put("heart", "", 0, delegate { return s.Kick(this["heart"], 6, 2.2, 0); });
        if (this["hats"].Count > 0) Put("hats", hats, 0, delegate { return s.Hats(this["hats"]); });
        if (this["ride"].Count > 0) Put("ride", "", 0, delegate { return s.Hats(this["ride"]); });
        if (this["clap"].Count > 0) Put("clap", clap, 0, delegate { return s.Claps(this["clap"]); });
        if (this["toms"].Count > 0) Put("toms", "", 0, delegate { return s.Toms(this["toms"]); });
        if (this["snare"].Count > 0) Put("snare", "", 0, delegate { return s.Snare(this["snare"]); });
        if (this["rise"].Count > 0) Put("rise", "", 0, delegate { return s.Rise(this["rise"]); });
        if (this["boom"].Count > 0) Put("boom", "", 0, delegate { return s.Impact(this["boom"]); });
        if (this["suck"].Count > 0) Put("suck", "", 0, delegate { return s.Suck(this["suck"]); });
        if (this["handset"].Count > 0) Put("handset", "", 0, delegate { return s.Handset(this["handset"]); });
        if (Blips.Count > 0) Put("blips", "", 0, delegate { return s.Line(Blips, null, 0, 0, 0); });
    }
}
