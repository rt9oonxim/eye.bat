//>nul 2>nul||@goto :batch
/*
:batch
@echo off
cls
title ASCII eye
rem Builds the C# code below with the compiler that ships with Windows, then runs it.
setlocal
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Could not find the .NET Framework 4 compiler that normally comes with Windows.
  pause
  exit /b 1
)
set "EXE=%TEMP%\ascii_eye_%RANDOM%.exe"
echo Opening the eye...
"%CSC%" /nologo /optimize+ /out:"%EXE%" "%~f0"
if errorlevel 1 (
  echo The eye could not be built. The message above says why.
  pause
  exit /b 1
)
"%EXE%"
if errorlevel 1 pause
del "%EXE%" >nul 2>nul
exit /b
*/
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

static class Eye
{
    [StructLayout(LayoutKind.Sequential)] struct PT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct RC { public int L, T, R, B; }
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out int m);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, int m);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out PT p);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RC r);

    const string RAMP = " .:;+=vzxoasXS#8";
    static double T, O = 1, P = 1, GX, GY;
    static double[] K = { 1, .09, .21 };

    static double Fr(double v) { return v - Math.Floor(v); }
    static double H(double x, double y)
    {
        x = Fr(x * 123.34); y = Fr(y * 456.21);
        double d = x * (x + 45.32) + y * (y + 45.32);
        return Fr((x + d) * (y + d));
    }
    static double Mix(double a, double b, double t) { return a + (b - a) * t; }
    static double SS(double a, double b, double v)
    {
        double t = Math.Max(0, Math.Min(1, (v - a) / (b - a)));
        return t * t * (3 - 2 * t);
    }
    static double N(double x, double y)
    {
        double i = Math.Floor(x), j = Math.Floor(y), f = x - i, g = y - j;
        f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g);
        return Mix(Mix(H(i, j), H(i + 1, j), f), Mix(H(i, j + 1), H(i + 1, j + 1), f), g);
    }
    static double FB(double x, double y)
    {
        return N(x, y) * .55 + N(x * 2.1 + 7, y * 2.1 + 7) * .3 + N(x * 4.3 + 3, y * 4.3 + 3) * .15;
    }

    // Light (return value) and colour (c) at one point of the picture.
    static double Shade(double px, double py, double idx, double idy, double[] c)
    {
        const double ca = .99156, sa = -.12963;
        double x = ca * px + sa * py, y = -sa * px + ca * py;
        double cx = Math.Max(-1, Math.Min(1, x)), q = 1 - cx * cx;
        double up = .56 * Math.Pow(Math.Max(0, 1 - Math.Pow(Math.Abs(cx + .12 * q), 2.3)), .8);
        double lo = -.43 * Math.Pow(Math.Max(0, 1 - Math.Pow(Math.Abs(cx - .14 * q), 2.1)), .85);
        double mid = -.2 * q, top = Mix(mid, up, O), bot = Mix(mid, lo, O);
        double ins = Math.Min(top - y, y - bot);
        if (Math.Abs(x) > .985) ins = .98 - Math.Abs(x);
        double grain = FB(idx * .35, idy * .35), L = 0, red = 0;
        c[0] = .93; c[1] = .92; c[2] = .95;
        if (ins > 0)
        {
            double ex = GX * .44, ey = GY * .25, dx = x - ex, dy = y - ey;
            double gl = Math.Sqrt(GX * GX + GY * GY);
            if (gl > .001)
            {
                double ux = GX / gl, uy = GY / gl, s0 = (dx * ux + dy * uy) * gl * .16;
                dx += ux * s0; dy += uy * s0;
            }
            double r = Math.Sqrt(dx * dx + dy * dy), I = .52, pr = .205 * P;
            if (r < pr) L = 0;
            else if (r < I)
            {
                double k = (r - pr) / (I - pr), s = Math.Atan2(dy, dx) / 6.28318 * 19, si = Math.Floor(s);
                double sf = Math.Abs(s - si - .5) * 2, len = .62 + .33 * H(si, 3), w = .85 * (1 - k / len);
                double spike = k <= len ? 1 - SS(w - .12, w + .16, sf) : 0;
                red = Math.Min(1, spike + (1 - SS(0, .22, k)) * .5);
                L = (.8 + .2 * grain) * Mix(1, .86, spike) * (SS(0, .05, k) * .35 + .65);
            }
            else if (r < I + .036) L = 0;
            else
            {
                double e = Math.Abs(x), v = FB(x * 9 + 4, y * 16 + 4);
                red = SS(.55, .95, e + (v - .5) * .75);
                L = (.74 + .26 * grain - .4 * SS(.7, 1, e)) * Mix(1, .5 + .7 * v, red);
            }
            L *= (SS(0, .05, ins) * .6 + .4) * (1 - .35 * (1 - SS(0, .16, top - y)));
            double hx = x - ex * .8, hy = y - ey * .8;
            double a1 = Math.Sqrt((hx + .1) * (hx + .1) + (hy - .09) * (hy - .09));
            double a2 = Math.Sqrt((hx - .1) * (hx - .1) + (hy + .12) * (hy + .12));
            double sp = Math.Max(1 - SS(.025, .055, a1), (1 - SS(.01, .034, a2)) * .8);
            for (int i = 0; i < 3; i++) c[i] = Mix(Mix(c[i], K[i], red), 1, sp);
            return Math.Max(L, sp);
        }
        double o = -ins, f = FB(x * 7 + 11, y * 13 + 11), b = FB(x * 2.3 + 2, y * 2.3 + 2);
        double place = SS(.2, .75, -y - x * .45) + SS(.45, .95, y * .7 + x * .75) + .28 * SS(.7, 1.1, y);
        L = SS(.62, .66, f + place * .18 - .1 + (b - .5) * .25) * SS(.07, .14, o)
            * (1 - SS(.95, 1.5, Math.Sqrt(x * x * .49 + y * y))) * (.65 + .35 * grain);
        c[0] = .8; c[1] = .78; c[2] = .86;
        if (L < .1 && H(idx + .7, idy + .7) > .72)
        {
            L = .24 * SS(.05, .2, o) * (1 - SS(.6, 1.7, Math.Sqrt(x * x + y * y))) * (.5 + b);
            for (int i = 0; i < 3; i++) c[i] = K[i] * .8;
        }
        return L;
    }

    static byte[] Frame(int W, int HT)
    {
        // A console character is about twice as tall as it is wide.
        double S = Math.Min(W * .47, HT * 2 * .8);
        string[] rows = new string[HT];
        Parallel.For(0, HT, delegate(int j)
        {
            StringBuilder sb = new StringBuilder(W * 4);
            sb.Append("\x1b[").Append(j + 1).Append(";1H");
            double[] c = new double[3];
            int last = -1;
            for (int i = 0; i < W; i++)
            {
                double L = 0, r = 0, g = 0, b = 0;
                for (int n = 0; n < 4; n++)
                {
                    double x = (i + .25 + .5 * (n & 1) - W * .5) / S;
                    double y = -(j + .25 + .5 * (n >> 1) - HT * .5) * 2 / S;
                    double l = Shade(x, y, i, j, c);
                    L += l; r += c[0] * l; g += c[1] * l; b += c[2] * l;
                }
                if (L > .001) { r /= L; g /= L; b /= L; }
                L /= 4;
                double tick = Math.Floor(T * 7 + H(i, j) * 7);
                double jit = L > .05 ? (H(i + tick * .013, j + tick * .013) - .5) * .3 : 0;
                int gi = (int)(Math.Max(0, Math.Min(1, L + jit)) * 15.99);
                if (gi == 0) { sb.Append(' '); continue; }
                double m = Math.Min(1, .35 + .8 * L) * 15;
                int q = (int)(r * m + .5) << 8 | (int)(g * m + .5) << 4 | (int)(b * m + .5);
                if (q != last)
                {
                    sb.Append("\x1b[38;2;").Append((q >> 8) * 17).Append(';').Append((q >> 4 & 15) * 17)
                      .Append(';').Append((q & 15) * 17).Append('m');
                    last = q;
                }
                sb.Append(RAMP[gi]);
            }
            rows[j] = sb.ToString();
        });
        return Encoding.ASCII.GetBytes(string.Concat(rows));
    }

    static int Main(string[] a)
    {
        Stream o = Console.OpenStandardOutput();
        if (a.Length == 5 && a[0] == "still")
        {
            System.Globalization.CultureInfo inv = System.Globalization.CultureInfo.InvariantCulture;
            GX = double.Parse(a[3], inv); GY = double.Parse(a[4], inv);
            byte[] s = Frame(int.Parse(a[1]), int.Parse(a[2]));
            o.Write(s, 0, s.Length);
            return 0;
        }
        IntPtr hout = IntPtr.Zero, win = IntPtr.Zero;
        int old = 0;
        bool vt = false, mouse = true;
        try
        {
            hout = GetStdHandle(-11);
            GetConsoleMode(hout, out old);
            vt = SetConsoleMode(hout, old | 5);
            win = GetForegroundWindow();
        }
        catch (TypeLoadException) { mouse = false; vt = true; }
        if (!vt)
        {
            Console.WriteLine("This needs a Windows 10 or 11 Command Prompt window.");
            return 1;
        }
        Action<string> put = delegate(string s) { byte[] b = Encoding.ASCII.GetBytes(s); o.Write(b, 0, b.Length); o.Flush(); };
        bool run = true;
        Console.CancelKeyPress += delegate(object s, ConsoleCancelEventArgs e) { e.Cancel = true; run = false; };
        put("\x1b[?1049h\x1b[?25l\x1b[0m\x1b[2J");
        try
        {
            double[][] cols = {
                new double[] { 1, .09, .21 }, new double[] { .12, .55, 1 }, new double[] { .09, .84, .42 },
                new double[] { 1, .68, .07 }, new double[] { .63, .29, 1 } };
            double[] want = cols[0];
            Random rnd = new Random();
            double vx = 0, vy = 0, ax = 0, ay = 0, look = 0, moved = -9, blinkAt = -9, nextBlink = 3;
            bool wide = false, first = true;
            PT lp = new PT();
            int W = 0, HT = 0;
            Stopwatch sw = Stopwatch.StartNew();
            while (run)
            {
                double now = sw.Elapsed.TotalSeconds, dt = Math.Min(.05, now - T);
                T = now;
                int w = Math.Max(10, Console.WindowWidth), h = Math.Max(5, Console.WindowHeight);
                if (w != W || h != HT) { W = w; HT = h; put("\x1b[0m\x1b[2J"); }
                while (Console.KeyAvailable)
                {
                    ConsoleKeyInfo k = Console.ReadKey(true);
                    if (k.Key == ConsoleKey.Escape || k.KeyChar == 'q' || k.KeyChar == 'Q') run = false;
                    else if (k.KeyChar == ' ') blinkAt = now;
                    else if (k.KeyChar == 'w' || k.KeyChar == 'W') wide = !wide;
                    else if (k.KeyChar >= '1' && k.KeyChar <= '5') { want = cols[k.KeyChar - '1']; blinkAt = now; }
                }
                if (mouse)
                {
                    PT p; RC r;
                    if (GetCursorPos(out p))
                    {
                        if (!first && (p.X != lp.X || p.Y != lp.Y)) moved = now;
                        first = false; lp = p;
                        if (now - moved < 2.5 && GetWindowRect(win, out r) && r.R > r.L)
                        {
                            double s = Math.Max(200, (r.R - r.L) * .5);
                            ax = (p.X - (r.L + r.R) * .5) / s; ay = -(p.Y - (r.T + r.B) * .5) / s * 1.5;
                            double l = Math.Sqrt(ax * ax + ay * ay);
                            if (l > 1) { ax /= l; ay /= l; }
                        }
                    }
                }
                if (now - moved > 2.5 && now > look)
                {
                    double t = rnd.NextDouble() * 6.283, d = rnd.NextDouble() < .25 ? 0 : .45 + rnd.NextDouble() * .55;
                    ax = Math.Cos(t) * d; ay = Math.Sin(t) * d; look = now + .7 + rnd.NextDouble() * 1.6;
                }
                vx += ((ax - GX) * 170 - vx * 22) * dt; GX += vx * dt;
                vy += ((ay - GY) * 170 - vy * 22) * dt; GY += vy * dt;
                if (now > nextBlink) { blinkAt = now; nextBlink = now + 3 + rnd.NextDouble() * 4; }
                double q = now - blinkAt;
                double z = q < .09 ? 1 - q / .09 : q < .13 ? 0 : q < .32 ? (q - .13) / .19 : 1;
                O = z * z * (3 - 2 * z);
                P += ((wide ? 1.4 : 1 + .06 * Math.Sin(now * 1.7)) - P) * Math.Min(1, dt * 7);
                for (int i = 0; i < 3; i++) K[i] += (want[i] - K[i]) * Math.Min(1, dt * 9);
                byte[] f = Frame(W, HT);
                o.Write(f, 0, f.Length); o.Flush();
                int rest = 33 - (int)((sw.Elapsed.TotalSeconds - now) * 1000);
                if (rest > 0) Thread.Sleep(rest);
            }
        }
        finally
        {
            put("\x1b[0m\x1b[?25h\x1b[?1049l");
            if (mouse) SetConsoleMode(hout, old);
        }
        return 0;
    }
}
