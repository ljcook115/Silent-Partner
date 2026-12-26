// Equaliser bands and loudness measurement (ITU BS.1770 weighting) shared by the synthesiser and check_audio.ps1.
using System;
using System.IO;

public class Biquad {
    double b0, b1, b2, a1, a2, x1, x2, y1, y2;
    Biquad(double B0, double B1, double B2, double A0, double A1, double A2) { b0 = B0 / A0; b1 = B1 / A0; b2 = B2 / A0; a1 = A1 / A0; a2 = A2 / A0; }
    public double Run(double x) { double y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; return y; }
    // type: 'p' peak, 'h' high shelf, 'l' low shelf, 'H' high-pass, 'L' low-pass
    public static Biquad Make(char type, double f, double gain, double q) {
        double A = Math.Pow(10, gain / 40), w = 2 * Math.PI * f / Meter.SR, c = Math.Cos(w), s = Math.Sin(w), al = s / (2 * q), r = 2 * Math.Sqrt(A) * al;
        switch (type) {
            case 'p': return new Biquad(1 + al * A, -2 * c, 1 - al * A, 1 + al / A, -2 * c, 1 - al / A);
            case 'h': return new Biquad(A * ((A + 1) + (A - 1) * c + r), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - r), (A + 1) - (A - 1) * c + r, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - r);
            case 'l': return new Biquad(A * ((A + 1) - (A - 1) * c + r), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - r), (A + 1) + (A - 1) * c + r, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - r);
            case 'H': return new Biquad((1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + al, -2 * c, 1 - al);
            default: return new Biquad((1 - c) / 2, 1 - c, (1 - c) / 2, 1 + al, -2 * c, 1 - al);
        }
    }
}

public static class Meter {
    public const int SR = 44100;
    // Bands written as "p 320 -3 1.0; H 40 0 0.7": type, frequency, gain in dB, Q
    public static void Eq(double[] x, string bands) {
        if (string.IsNullOrEmpty(bands)) return;
        foreach (string b in bands.Split(';')) {
            string[] t = b.Trim().Split(' '); System.Globalization.CultureInfo k = System.Globalization.CultureInfo.InvariantCulture;
            Biquad f = Biquad.Make(t[0][0], double.Parse(t[1], k), double.Parse(t[2], k), double.Parse(t[3], k)); for (int i = 0; i < x.Length; i++) x[i] = f.Run(x[i]);
        }
    }
    // Loudest 400 ms (short sounds), or the average over everything (music). Channels add up.
    public static double Lufs(bool average, params double[][] ch) {
        int n = ch[0].Length, win = (int)(SR * .4), hop = SR / 20; double[] sq = new double[n + win];
        foreach (double[] x in ch) {
            Biquad a = Biquad.Make('h', 1681.97, 3.99984, .70718), b = Biquad.Make('H', 38.1355, 0, .50033);
            for (int i = 0; i < n; i++) { double y = b.Run(a.Run(x[i])); sq[i] += y * y; }
        }
        double best = 0, sum = 0; for (int i = 0; i < n; i++) sum += sq[i]; if (average) return -.691 + 10 * Math.Log10(sum / n + 1e-12);
        for (int o = 0; o < n; o += hop) { double s = 0; for (int i = o; i < o + win; i++) s += sq[i]; best = Math.Max(best, s / win); }
        return -.691 + 10 * Math.Log10(best + 1e-12);
    }
    public static double Peak(params double[][] ch) { double m = 0; foreach (double[] x in ch) foreach (double v in x) m = Math.Max(m, Math.Abs(v)); return m; }
    // Energy share in dB for: under 60, 60-150, 150-500, 500-2k, 2k-6k, over 6k Hz
    public static double[] Bands(double[] x) {
        double[] f = { 20, 60, 150, 500, 2000, 6000, 18000 }, r = new double[6]; double all = 1e-15;
        for (int b = 0; b < 6; b++) {
            Biquad h1 = Biquad.Make('H', f[b], 0, .54), h2 = Biquad.Make('H', f[b], 0, 1.31), l1 = Biquad.Make('L', f[b + 1], 0, .54), l2 = Biquad.Make('L', f[b + 1], 0, 1.31);
            foreach (double v in x) { double y = l2.Run(l1.Run(h2.Run(h1.Run(v)))); r[b] += y * y; } all += r[b];
        }
        for (int b = 0; b < 6; b++) r[b] = 10 * Math.Log10(r[b] / all + 1e-9); return r;
    }
    public static double[][] Load(string path) {
        byte[] d = File.ReadAllBytes(path); int ch = BitConverter.ToInt16(d, 22), at = 12; while (BitConverter.ToInt32(d, at) != 0x61746164) at += 8 + BitConverter.ToInt32(d, at + 4);
        int n = BitConverter.ToInt32(d, at + 4) / 2 / ch; double[][] x = new double[ch][]; for (int c = 0; c < ch; c++) { x[c] = new double[n]; for (int i = 0; i < n; i++) x[c][i] = BitConverter.ToInt16(d, at + 8 + (i * ch + c) * 2) / 32768.0; } return x;
    }
    static string Row(string name, bool avg, double[][] x) {
        double[] m = new double[x[0].Length]; foreach (double[] c in x) for (int i = 0; i < m.Length; i++) m[i] += c[i] / x.Length; double[] b = Bands(m);
        return string.Format("{0,-20} {1,6:0.0} LUFS  peak {2,5:0.0} dB  | {3,4:0} {4,4:0} {5,4:0} {6,4:0} {7,4:0} {8,4:0}", name, Lufs(avg, x.Length == 1 ? new double[][] { x[0], x[0] } : x), 20 * Math.Log10(Peak(x) + 1e-9), b[0], b[1], b[2], b[3], b[4], b[5]);
    }
    public static string Describe(string path, bool music) { return Row(Path.GetFileNameWithoutExtension(path), music, Load(path)); }
    // One line for a whole music state: stems summed at the given levels, shorter ones going round again. Missing stems are skipped.
    public static string Mixdown(string dir, string track, string label, string[] stems, double[] db) {
        double[][] sum = null;
        int most = 0; for (int s = 0; s < stems.Length; s++) if (db[s] >= -50 && File.Exists(Path.Combine(dir, track + "_" + stems[s] + ".wav"))) most = Math.Max(most, Load(Path.Combine(dir, track + "_" + stems[s] + ".wav"))[0].Length);
        for (int s = 0; s < stems.Length; s++) {
            string file = Path.Combine(dir, track + "_" + stems[s] + ".wav"); if (db[s] < -50 || !File.Exists(file)) continue; double[][] x = Load(file); double g = Math.Pow(10, db[s] / 20);
            if (sum == null) sum = new double[][] { new double[most], new double[most] }; for (int c = 0; c < 2; c++) for (int i = 0; i < sum[c].Length; i++) sum[c][i] += x[c % x.Length][i % x[0].Length] * g;
        }
        return Row(track + " " + label, true, sum);
    }
}
