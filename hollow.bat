//>nul 2>nul||@goto :batch
/*
:batch
@echo off
cls
title HOLLOW
rem Builds the C# code below with the compiler that ships with Windows, then runs it.
setlocal
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Could not find the .NET Framework 4 compiler that normally comes with Windows.
  pause
  exit /b 1
)
set "EXE=%TEMP%\hollow_%RANDOM%.exe"
echo Something is waking up...
"%CSC%" /nologo /optimize+ /out:"%EXE%" "%~f0"
if errorlevel 1 (
  echo HOLLOW could not be built. The message above says why.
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

static class Hollow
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
    static double T, GX, GY;                       // time, where it looks
    static double[] K = { 1, .07, .1 };            // glow colour

    // ---------- small maths ----------
    static double Fr(double v) { return v - Math.Floor(v); }
    static double Cl(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
    static double Mix(double a, double b, double t) { return a + (b - a) * t; }
    static double Len(double x, double y) { return Math.Sqrt(x * x + y * y); }
    static double Len(double x, double y, double z) { return Math.Sqrt(x * x + y * y + z * z); }
    static double SS(double a, double b, double v) { double t = Cl((v - a) / (b - a)); return t * t * (3 - 2 * t); }
    static double H(double x, double y)
    {
        x = Fr(x * 123.34); y = Fr(y * 456.21);
        double d = x * (x + 45.32) + y * (y + 45.32);
        return Fr((x + d) * (y + d));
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
    static void Tint(double[] c, double r, double g, double b) { c[0] = r; c[1] = g; c[2] = b; }
    static void Glow(double[] c, double t) { for (int i = 0; i < 3; i++) c[i] = Mix(c[i], K[i], t); }

    // ---------- the creature: a horned skull built from distance fields ----------
    static double Yaw, Pitch, Jaw, OffX, OffY, Size = .55, EyeOn = 1, Dim = 1;
    static double cy = 1, sy, cp = 1, sp, cj = 1, sj;

    static double Ell(double x, double y, double z, double a, double b, double c)
    {
        double k = Len(x / a, y / b, z / c), m = Len(x / (a * a), y / (b * b), z / (c * c));
        return m < 1e-6 ? -Math.Min(a, Math.Min(b, c)) : k * (k - 1) / m;
    }
    static double SMin(double a, double b, double k)
    {
        double h = Math.Max(k - Math.Abs(a - b), 0) / k;
        return Math.Min(a, b) - h * h * k * .25;
    }
    static double SMax(double a, double b, double k) { return -SMin(-a, -b, k); }
    static double Bone(double x, double y, double z, double ax, double ay, double az,
                       double bx, double by, double bz, double r0, double r1)
    {
        double px = x - ax, py = y - ay, pz = z - az, dx = bx - ax, dy = by - ay, dz = bz - az;
        double h = Cl((px * dx + py * dy + pz * dz) / (dx * dx + dy * dy + dz * dz));
        return Len(px - dx * h, py - dy * h, pz - dz * h) - Mix(r0, r1, h);
    }
    // One row of fangs on a curve; dir -1 hangs down, +1 points up.
    static double Teeth(double x, double y, double z, double baseY, int dir, double wide)
    {
        double t = Math.Atan2(x / wide, (z - .3) / .34), n = Math.Round(t / .33);
        n = Math.Max(-4, Math.Min(4, n));
        double a = n * .33, ln = Math.Abs(n) == (dir < 0 ? 1 : 2) ? .27 : .14;
        double h = Cl((y - baseY) * dir / ln);
        return (Len(x - Math.Sin(a) * wide, y - baseY - dir * ln * h, z - .3 - Math.Cos(a) * .34) - .05 * (1 - h * .9)) * .8;
    }
    static double Map(double x, double y, double z)
    {
        double ax = Math.Abs(x);
        double d = Ell(x, y - .35, z + .1, .6, .58, .74);
        d = SMin(d, Ell(x, y + .35, z - .3, .35, .62, .42), .22);
        d = SMin(d, Ell(ax - .36, y + .1, z - .38, .2, .11, .25), .1);
        d = SMin(d, Ell(ax - .24, y - .25 + (ax - .24) * -.5, z - .55, .26, .08, .17), .08);
        d = SMax(d, -Ell(ax - .235, y - .05 - (ax - .235) * .5, z - .72, .165, .14, .27), .05);
        d = SMax(d, -Ell(ax - .06, y + .38, z - .76, .055, .15, .18), .03);
        d = SMax(d, -(y + .74), .04);
        d = Math.Min(d, Teeth(x, y, z, -.73, -1, .27));
        // jaw swings on a hinge
        double jy = y + .35, jz = z + .1, qy = cj * jy + sj * jz - .35, qz = -sj * jy + cj * jz - .1;
        double j = Ell(x, qy + .98, qz - .27, .32, .15, .42);
        j = SMax(j, -Ell(x, qy + .84, qz - .2, .22, .17, .36), .04);
        j = SMin(j, Bone(ax, qy, qz, .4, -.38, -.1, .25, -.95, .15, .06, .08), .08);
        j = Math.Min(j, Teeth(x, qy, qz, -.9, 1, .25));
        d = Math.Min(d, j);
        if (y < .3) return Math.Min(d, .62 - y);
        double a = Bone(ax, y, z, .32, .72, -.1, .82, 1.15, -.25, .085, .065);
        a = SMin(a, Bone(ax, y, z, .82, 1.15, -.25, 1.12, 1.9, 0, .065, .02), .05);
        a = SMin(a, Bone(ax, y, z, .82, 1.15, -.25, 1.42, 1.38, .1, .055, .015), .05);
        a = SMin(a, Bone(ax, y, z, .95, 1.47, -.15, .66, 1.98, .1, .05, .015), .05);
        if (x < 0) a = SMin(a, Bone(ax, y, z, .56, .93, -.17, .46, 1.4, .15, .05, .015), .05);
        return SMin(d, a, .06);
    }
    static void Pose()
    {
        cy = Math.Cos(Yaw); sy = Math.Sin(Yaw); cp = Math.Cos(Pitch); sp = Math.Sin(Pitch);
        cj = Math.Cos(Jaw); sj = Math.Sin(Jaw);
    }
    static void ToHead(double x, double y, double z, out double a, out double b, out double c)
    {
        double t = sy * x + cy * z; a = cy * x - sy * z;
        b = cp * y - sp * t; c = sp * y + cp * t;
    }
    static double Creature(double sx, double syy, int i, int j, double[] c)
    {
        double X = (sx - OffX) / Size, Y = (syy - OffY) / Size + .45;
        // smoke behind it
        double m = FB(sx * 1.6 + Math.Sin(T * .2), syy * 1.9 - T * .35), m2 = FB(sx * 3 - T * .1 + 9, syy * 3 - T * .6);
        double back = SS(.42, .85, m) * (.25 + .35 * m2) * (1 - SS(.6, 2.2, Len(X * .6, Y - .4)));
        double L = back * .75;
        Tint(c, .3, .28, .34); Glow(c, .75);
        if (H(i + 3, Math.Floor(j + T * 5)) > .9965) { L = .5; Tint(c, 1, .7, .4); Glow(c, .6); }

        double rx = X, ry = Y - .45, rz = -5.5, rl = Len(rx, ry, rz);
        rx /= rl; ry /= rl; rz /= rl;
        double ox, oy, oz, dx, dy, dz;
        ToHead(0, .45, 5.5, out ox, out oy, out oz);
        ToHead(rx, ry, rz, out dx, out dy, out dz);
        // skip rays that miss the ball around the head
        double by = oy - .45, bb = ox * dx + by * dy + oz * dz, cc = ox * ox + by * by + oz * oz - 4.2, disc = bb * bb - cc;
        if (disc > 0)
        {
            double t = -bb - Math.Sqrt(disc), end = -bb + Math.Sqrt(disc);
            bool hit = false;
            for (int n = 0; n < 60 && t < end; n++)
            {
                double d = Map(ox + dx * t, oy + dy * t, oz + dz * t);
                if (d < .006) { hit = true; break; }
                t += d * .9;
            }
            if (hit)
            {
                double x = ox + dx * t, y = oy + dy * t, z = oz + dz * t, e = .012;
                double a = Map(x + e, y - e, z - e), b = Map(x - e, y - e, z + e), f = Map(x - e, y + e, z - e), g = Map(x + e, y + e, z + e);
                double nx = a - b - f + g, ny = -a - b + f + g, nz = -a + b - f + g, nl = Len(nx, ny, nz) + 1e-9;
                nx /= nl; ny /= nl; nz /= nl;
                double ao = Cl(Map(x + nx * .16, y + ny * .16, z + nz * .16) / .16);
                double view = Cl(-(nx * dx + ny * dy + nz * dz));
                double lx, ly, lz, kx, ky, kz;
                ToHead(-.52, .62, .59, out lx, out ly, out lz);
                ToHead(.8, -.35, -.2, out kx, out ky, out kz);
                double key = Cl(nx * lx + ny * ly + nz * lz), rim = Cl(nx * kx + ny * ky + nz * kz + .15);
                double crack = FB(x * 7 + 20, y * 7 + z * 5);
                double bone = (.1 + 1.0 * key) * ao * ao * (.62 + .6 * crack);
                bone *= 1 - .7 * SS(.045, .0, Math.Abs(N(x * 3.1 + 5, y * 3.1 + z * 2) - .5));
                double fire = (rim * .85 + Math.Pow(1 - view, 3) * .35) * (.35 + .65 * ao);
                double gore = SS(-.55, -.95, y) * SS(.35, .75, FB(x * 5, y * 3 + 4)) * .8;
                bone = Math.Pow(Cl(bone * 1.15), 1.25) * 1.15; fire *= .8;
                double qx = Math.Abs(x);
                double pit = SS(.05, -.03, Ell(qx - .235, y - .05 - (qx - .235) * .5, z - .66, .19, .165, .3));
                pit = Math.Max(pit, SS(.03, -.02, Ell(qx - .06, y + .38, z - .74, .06, .16, .2)));
                pit = Math.Max(pit, SS(.02, -.05, Ell(x, y + .95, z - .1, .24, .2 + Jaw * .5, .36)));
                bone *= 1 - .95 * pit; fire *= 1 - .75 * pit;
                L = Cl(bone + fire * .75);
                Tint(c, .95, .9, .82);
                Glow(c, Cl(fire / (bone + fire + .05) * 1.15 + gore + (1 - ao) * .5));
                L *= Dim;
            }
        }
        // eyes burning deep in the sockets
        for (int s = -1; s <= 1; s += 2)
        {
            double hx = s * .235, hy = .05, hz = .56;
            double b = cp * hy + sp * hz, q = -sp * hy + cp * hz, a = cy * hx + sy * q, w = -sy * hx + cy * q;
            double k = 5.5 / (5.5 - w);
            double r = Len(X - a * k, Y - (.45 + (b - .45) * k));
            double g = (Math.Exp(-r * r * 300) * 1.4 + Math.Exp(-r * 11) * .35) * EyeOn * SS(-.1, .25, w);
            if (g > .02)
            {
                double u = Cl(g / (L + g) * 1.2);
                Glow(c, u);
                double hot = SS(.75, 1.3, g); for (int n = 0; n < 3; n++) c[n] = Mix(c[n], 1, hot);
                L = Cl(L + g);
            }
        }
        return L;
    }

    // ---------- the hallway ----------
    static double Cam, Power = 1, Dist = 5.6;
    static double Seg(double x, double y, double ax, double ay, double bx, double by)
    {
        double px = x - ax, py = y - ay, dx = bx - ax, dy = by - ay, h = Cl((px * dx + py * dy) / (dx * dx + dy * dy));
        return Len(px - dx * h, py - dy * h);
    }
    static double Lamp(double n)
    {
        double r = H(n, 7), v = r < .25 ? .12 : 1;
        if (Flicker && r > .7) v *= .55 + .45 * N(T * 5, n * 3);
        return v * Power;
    }
    static double Hall(double x, double y, int i, int j, double[] c)
    {
        double rx = x * .72 + GX * .16 + Math.Sin(T * .9) * .012, ry = y * .72 + GY * .08 + Math.Sin(T * 1.8) * .012;
        double tx = 1 / Math.Max(1e-4, Math.Abs(rx)), ty = .8 / Math.Max(1e-4, Math.Abs(ry)), t = Math.Min(tx, ty);
        bool wall = tx < ty;
        double hx = rx * t, hy = ry * t, z = t + Cam, lit = 0, n0 = Math.Floor(z / 4);
        for (int k = -1; k <= 1; k++)
        {
            double dz = z - (n0 + k) * 4 - 2, dy = .8 - hy;
            lit += Lamp(n0 + k) / (.55 + dz * dz * .9 + dy * dy * .5 + hx * hx * .2);
        }
        double tex;
        Tint(c, .82, .85, .78);
        if (wall)
        {
            double side = rx > 0 ? 5 : 11, dr = Math.Abs(Fr(z / 4 + (rx > 0 ? .5 : .1)) * 4 - 2);
            tex = .55 + .16 * Math.Sin(z * 22) + .3 * (FB(z * 2 + side, hy * 4) - .4);
            if (hy < -.62) tex = .3;
            if (dr < .52 && hy < .42) tex = dr > .43 || hy > .34 ? .85 : .12 + .08 * Math.Abs(Math.Sin(hy * 9));
            double gore = SS(.68, .78, FB(z * 1.1 + side, hy * .7 + 3) + .08 * N(z * 9, 2)) * SS(-.9, .3, .35 - Math.Abs(hy + .1));
            Glow(c, gore * .95); tex = Mix(tex, .5, gore);
        }
        else if (ry < 0)
        {
            tex = ((int)(Math.Floor(hx * 3) + Math.Floor(z * 3)) & 1) == 0 ? .5 : .24;
            tex *= .7 + .6 * FB(hx * 3, z * 3);
            Glow(c, SS(.58, .7, FB(hx * 1.4 + 5, z * .8)) * .9);
        }
        else
        {
            double dz = Math.Abs(Fr(z / 4) * 4 - 2);
            tex = .28;
            if (Math.Abs(hx) < .3 && dz < .4) { double v = Lamp(n0); lit = 2 + v; tex = .08 + .35 * v; }
        }
        double L = Cl(tex * (lit * .9 + .03) * Math.Exp(-t * .06) * 1.25);
        double haze = SS(1.8, 8.5, t);
        L = Mix(L, .92 * Math.Max(Power, .04), haze); c[0] = Mix(c[0], .86, haze); c[1] = Mix(c[1], .88, haze); c[2] = Mix(c[2], .82, haze);
        // who is that at the end
        if (t > Dist)
        {
            double sway = Math.Sin(T * 1.1) * .02, fx = rx * Dist - sway * (1 + ry * Dist), fy = ry * Dist, ax = Math.Abs(fx);
            double d = Seg(ax, fy, .02, .2, .05, -.25) - .1;
            d = Math.Min(d, Seg(ax, fy, .07, -.25, .06, -.8) - .035);
            d = Math.Min(d, Math.Min(Seg(ax, fy, .12, .25, .2, -.12), Seg(ax, fy, .2, -.12, .17, -.52)) - .025);
            d = Math.Min(d, Len(fx, (fy - .44) * .7) - .085);
            d = Math.Min(d, Math.Min(Seg(ax, fy, .05, .52, .2, .64), Seg(ax, fy, .2, .64, .22, .79)) - .016);
            d = Math.Min(d, Seg(ax, fy, .15, .6, .3, .66) - .013);
            if (d < 0) L = .01; else if (d < .03) L *= .6;
            double r = Len(ax - .036, fy - .45), g = Math.Exp(-r * r * 5200 / Dist) * 1.6 + Math.Exp(-r * 45 / Math.Sqrt(Dist)) * .3;
            if (g > .04) { Glow(c, Cl(g * 3)); L = Cl(L + g); }
        }
        return L;
    }

    // ---------- the swarm of eyes ----------
    static double Shut, Stare;
    static double Swarm(double x, double y, int i, int j, double[] c)
    {
        double[] sc = { .72, 1.3, 2.3 };
        for (int l = 0; l < 3; l++)
        {
            double s = sc[l], px = x * s + l * 3.7 + 20, py = y * s * 1.35 + l * 5.3 + 20, ix = Math.Floor(px), iy = Math.Floor(py);
            double h1 = H(ix + l * 17, iy + 3), h2 = H(ix + 5, iy + l * 13), h3 = H(ix + 9 + l, iy + 21);
            if (h1 < (l == 0 ? .5 : .35)) continue;
            double ux = px - ix - .5 - (h2 - .5) * .14, uy = (py - iy - .5 - (h3 - .5) * .3) / 1.35;
            double tl = (h2 - .5) * .9, ca = Math.Cos(tl), sa = Math.Sin(tl), ex = ca * ux + sa * uy, ey = -sa * ux + ca * uy;
            double w = .4, u = ex / w;
            if (u * u / 1.3 + ey * ey / .075 < 1 && Math.Abs(u) >= 1) return 0;
            if (Math.Abs(u) >= 1) continue;
            double cyc = Fr(T * (.05 + .05 * h3) + h2), open = SS(0, .06, cyc) * (1 - SS(.8, .86, cyc));
            double bl = Fr(T * .23 + h3 * 7); if (bl < .035) open *= Math.Abs(bl / .0175 - 1);
            open = Math.Max(open, Stare) * (1 - Shut);
            double q = 1 - u * u, top = (.25 + .05 * Stare) * Math.Pow(q, .8) * open, bot = -.19 * q * open;
            if (ey > top || ey < bot || open < .05) { if (u * u / 1.3 + ey * ey / .075 < 1) return 0; continue; }
            double wx = (ix + .5 - l * 3.7 - 20) / s, wy = (iy + .5 - l * 5.3 - 20) / s / 1.35;
            double lx = GX * 1.9 - wx, ly = GY - wy, ll = Len(lx, ly) + .35;
            double gx = ex - (ca * lx + sa * ly) / ll * .14, gy = ey - (-sa * lx + ca * ly) / ll * .06, r = Len(gx, gy);
            double edge = SS(0, .03, Math.Min(top - ey, ey - bot)) * .6 + .4, depth = l == 0 ? 1 : l == 1 ? .8 : .6;
            Tint(c, .9, .86, .8);
            double L;
            if (r < .165)
            {
                double slit = .03 * Math.Sqrt(Math.Max(0, 1 - gy * gy / .022)) * (1.3 - .7 * Stare);
                if (Math.Abs(gx) < slit) L = 0;
                else if (r > .143) L = .1;
                else
                {
                    double fib = N(Math.Atan2(gy, gx) * 7, h1 * 50);
                    L = .6 + .4 * fib; Glow(c, 1);
                    double hot = SS(.06, .0, Math.Abs(gx) - slit) * .55; c[1] = Mix(c[1], .85, hot); c[0] = Mix(c[0], 1, hot);
                }
                if (Len(gx + .045, gy - .045) < .02) { L = 1; Tint(c, 1, 1, 1); }
            }
            else
            {
                double v = N(ex * 26 + h1 * 90, ey * 40);
                L = .85 + .2 * v - .5 * u * u; Glow(c, SS(.35, 1, Math.Abs(u) * .8 + v * .4) * .85);
            }
            return Cl(L * edge * depth);
        }
        double m = FB(x * 2 + 3, y * 2.4 - T * .12);
        Tint(c, .25, .22, .3); Glow(c, .6);
        return SS(.55, .95, m) * .2;
    }

    // ---------- drawing ----------
    delegate double Shader(double x, double y, int i, int j, double[] c);
    static char[,] Txt; static int[,] TCol; static int W, HT;
    static double Shake, Noise, Fade = 1;

    static int Rgb(double r, double g, double b, double m)
    {
        return (int)(Cl(r * m) * 15 + .5) << 8 | (int)(Cl(g * m) * 15 + .5) << 4 | (int)(Cl(b * m) * 15 + .5);
    }
    static int Kc(double m) { return Rgb(K[0], K[1], K[2], m); }
    static void Put(int x, int y, string s, int col)
    {
        if (y < 0 || y >= HT) return;
        for (int i = 0; i < s.Length; i++) if (x + i >= 0 && x + i < W) { Txt[y, x + i] = s[i]; TCol[y, x + i] = col; }
    }
    static void Mid(int y, string s, int col) { Put((W - s.Length) / 2, y, s, col); }

    static byte[] Frame(Shader f, int maxS)
    {
        string[] rows = new string[HT];
        int ns = W * HT > 9000 ? Math.Min(maxS, 2) : maxS;
        double kx = (H(Math.Floor(T * 24), 1) - .5) * Shake, ky = (H(Math.Floor(T * 24), 2) - .5) * Shake;
        Parallel.For(0, HT, delegate(int j)
        {
            StringBuilder sb = new StringBuilder(W * 4);
            sb.Append("\x1b[").Append(j + 1).Append(";1H");
            double[] c = new double[3];
            int last = -1;
            double tear = Noise > 0 && H(Math.Floor(j / 2.0), Math.Floor(T * 12)) > 1 - Noise * .5 ? (H(j / 2, Math.Floor(T * 12) + 5) - .5) * .5 : 0;
            for (int i = 0; i < W; i++)
            {
                char ch; int q;
                if (Txt[j, i] != 0) { ch = Txt[j, i]; q = TCol[j, i]; }
                else
                {
                    double L = 0, r = 0, g = 0, b = 0;
                    for (int n = 0; n < ns; n++)
                    {
                        double ox = ns == 1 ? .5 : .25 + .5 * (n & 1), oy = ns == 1 ? .5 : ns == 2 ? .25 + .5 * n : .25 + .5 * (n >> 1);
                        double l = f((i + ox - W * .5) / HT + kx + tear, -(j + oy - HT * .5) * 2 / HT + ky, i, j, c);
                        L += l; r += c[0] * l; g += c[1] * l; b += c[2] * l;
                    }
                    if (L > .001) { r /= L; g /= L; b /= L; }
                    L = L / ns * Fade;
                    double tick = Math.Floor(T * 7 + H(i, j) * 7);
                    double jit = L > .05 ? (H(i + tick * .013, j + tick * .013) - .5) * .22 : 0;
                    int gi = (int)(Cl(L + jit) * 15.99);
                    ch = RAMP[gi]; q = Rgb(r, g, b, Math.Min(1, .28 + .85 * L));
                }
                if (ch == ' ') { sb.Append(' '); continue; }
                if (q != last)
                {
                    sb.Append("\x1b[38;2;").Append((q >> 8) * 17).Append(';').Append((q >> 4 & 15) * 17)
                      .Append(';').Append((q & 15) * 17).Append('m');
                    last = q;
                }
                sb.Append(ch);
            }
            rows[j] = sb.ToString();
        });
        return Encoding.ASCII.GetBytes(string.Concat(rows));
    }

    // ---------- menu ----------
    static readonly string[] LH = { "##..##", "##..##", "##..##", "######", "##..##", "##..##", "##..##" };
    static readonly string[] LO = { ".####.", "##..##", "##..##", "##..##", "##..##", "##..##", ".####." };
    static readonly string[] LL = { "##....", "##....", "##....", "##....", "##....", "##....", "######" };
    static readonly string[] LW = { "##...##", "##...##", "##...##", "##.#.##", "#######", "###.###", "##...##" };
    static readonly string[] MAIN = { "FACE IT", "THE HALLWAY", "THEY SEE YOU", "SETTINGS", "CONTROLS", "LEAVE" };
    static readonly string[] SUB = {
        "it turns its head to follow you", "it only moves when the lights go out", "more of them open every minute",
        "colour, sound, scares", "what the keys do", "if it lets you" };
    static readonly string[] CNAME = { "BLOOD", "FROST", "VENOM", "EMBER", "SPIRIT" };
    static readonly double[][] COLS = {
        new double[] { 1, .07, .1 }, new double[] { .15, .62, 1 }, new double[] { .25, 1, .2 },
        new double[] { 1, .5, .05 }, new double[] { .72, .25, 1 } };
    static int Page, Sel, SetSel, ColI, Scene;      // Page 0 menu, 1 settings, 2 controls, 3 scene, 4 leaving
    static bool Sound = true, Scares = true, Flicker = true;

    static void Title(int x, int y)
    {
        string[][] w = { LH, LO, LL, LL, LO, LW };
        for (int l = 0; l < 6; l++)
        {
            int wd = w[l][0].Length;
            for (int cx = 0; cx < wd; cx++)
            {
                for (int r = 0; r < 7; r++)
                    if (w[l][r][cx] == '#')
                        Put(x + cx, y + r, H(x + cx, r + Math.Floor(T * 3 + H(cx, r) * 9)) > .93 ? "%" : "#", Kc(1.05 - r * .07));
                if (w[l][6][cx] != '#') continue;
                double h = H(x + cx, 4);                 // blood running down
                if (h < .5) continue;
                double run = Fr(T * (.03 + .05 * h) + h * 5) * 6;
                for (int r = 0; r < (int)run && r < 4; r++) Put(x + cx, y + 7 + r, r == (int)run - 1 ? "." : "|", Kc(.75 - r * .15));
            }
            x += wd + 1;
        }
    }
    static void Row(int x, int y, bool on, string s, int width)
    {
        string t = (on ? (Fr(T * 1.2) < .5 ? " >> " : " >  ") : "    ") + s;
        Put(x, y, t.PadRight(width), on ? Rgb(1, 1, 1, 1) : Rgb(.62, .58, .6, 1));
        if (on) Put(x, y, t.Substring(0, 4), Kc(1));
    }
    static void DrawText()
    {
        int grey = Rgb(.5, .46, .5, 1), white = Rgb(1, 1, 1, 1);
        bool big = HT >= 25 && W >= 60;
        int x = W >= 90 ? Math.Max(4, W / 2 - (int)(HT * 1.75)) : 3, y = big ? Math.Max(2, HT / 2 - 13) : 1;
        if (Page < 3)
        {
            if (big) { Title(x + 2, y); y += 12; } else { Put(x + 2, y, "H O L L O W", Kc(1)); y += 2; }
        }
        if (Page == 0)
        {
            for (int i = 0; i < MAIN.Length; i++) Row(x, y + i, i == Sel, (i + 1) + "  " + MAIN[i], 24);
            Put(x + 4, y + 7, SUB[Sel], Kc(.8));
            Put(x + 4, y + 9, "Up/Down choose   Enter open", grey);
            if (big) Put(x + 4, y + 10, "Flashing light and sudden scares: see Settings", grey);
        }
        else if (Page == 1)
        {
            string[] v = { "Colour        < " + CNAME[ColI] + " >", "Sound         < " + (Sound ? "ON" : "OFF") + " >",
                "Jump scares   < " + (Scares ? "ON" : "OFF") + " >", "Flicker       < " + (Flicker ? "ON" : "OFF") + " >", "Back" };
            for (int i = 0; i < 5; i++) Row(x, y + i, i == SetSel, v[i], 34);
            Put(x + 4, y + 7, "Left/Right change   Esc back", grey);
        }
        else if (Page == 2)
        {
            string[] v = { "MOUSE    it watches wherever you go", "SPACE    provoke it", "1 to 5   change colour in a scene",
                "ESC      back to this menu", "CTRL and scroll down for more detail" };
            for (int i = 0; i < v.Length; i++) Put(x + 4, y + i, v[i].PadRight(38), i == 4 ? Kc(.9) : white);
            Put(x + 4, y + 7, "Enter or Esc to go back", grey);
        }
        else if (Page == 3)
        {
            string[] k = { "SPACE scream", "SPACE cut the lights", "SPACE wake them all" };
            if (Hint > 0) Mid(HT - 1, "  " + k[Scene] + "   ESC menu  ", grey);
        }
        else Mid(HT / 2, "  it knows where you live now  ", Kc(1));
    }

    // ---------- sound, made from scratch ----------
    static System.Media.SoundPlayer drone, scream;
    static System.Media.SoundPlayer Wav(double sec, Func<double, double> f)
    {
        int rate = 22050, n = (int)(sec * rate);
        MemoryStream ms = new MemoryStream();
        BinaryWriter b = new BinaryWriter(ms);
        b.Write(Encoding.ASCII.GetBytes("RIFF")); b.Write(36 + n * 2); b.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
        b.Write(16); b.Write((short)1); b.Write((short)1); b.Write(rate); b.Write(rate * 2); b.Write((short)2); b.Write((short)16);
        b.Write(Encoding.ASCII.GetBytes("data")); b.Write(n * 2);
        for (int i = 0; i < n; i++) b.Write((short)(Math.Max(-1, Math.Min(1, f(i / (double)rate))) * 32000));
        b.Flush(); ms.Position = 0;
        System.Media.SoundPlayer p = new System.Media.SoundPlayer(ms);
        p.Load();
        return p;
    }
    static void MakeSound()
    {
        const double A = 6.283185307;
        drone = Wav(8, delegate(double t)
        {
            double v = Math.Sin(A * 55 * t) * .16 + Math.Sin(A * 58.25 * t) * .13 + Math.Sin(A * 110.5 * t) * .06
                + Math.Sin(A * 116.5 * t + Math.Sin(A * .25 * t) * 3) * .05 + Math.Sin(A * 233 * t) * .02 * (1 + Math.Sin(A * .125 * t));
            double b = t % 1.6;                          // heartbeat, five to a loop
            v += Math.Sin(A * 62 * b) * Math.Exp(-b * 13) * .5;
            if (b > .28) v += Math.Sin(A * 54 * (b - .28)) * Math.Exp(-(b - .28) * 13) * .35;
            return v;
        });
        Random r = new Random(6);
        double ph = 0, lp = 0;
        scream = Wav(1.7, delegate(double t)
        {
            double fq = 760 - 330 * t + 60 * Math.Sin(t * 47) + 40 * Math.Sin(t * 131);
            ph += fq / 22050;
            lp += (r.NextDouble() * 2 - 1 - lp) * .45;
            double s = (Fr(ph) - .5) + (Fr(ph * 1.414) - .5) + (Fr(ph * .505) - .5);
            return Math.Tanh(s * 1.1 + lp * 1.2) * .42 * Math.Min(1, t * 40) * SS(1.7, .7, t);
        });
    }
    static void Play(bool loud)
    {
        try
        {
            if (drone == null) return;
            if (!Sound) { drone.Stop(); return; }
            if (loud) scream.Play(); else drone.PlayLooping();
        }
        catch (Exception) { drone = null; }
    }

    static double screamAt = -9, Hint, darkAt = -9, nextDark, wakeAt = -9, sceneAt, leaveAt;
    static bool screaming, moved;
    static readonly Random Rnd = new Random();

    static void Scream() { if (T - screamAt > 1.8) { screamAt = T; screaming = true; Play(true); } }
    static void Open(int s)
    {
        Page = 3; Scene = s; sceneAt = T; Hint = 1; Dist = 5.6; Cam = 0; nextDark = T + 5; darkAt = -9; screamAt = -9; wakeAt = -9;
    }

    static Shader Step(double dt, out int samples)
    {
        if (screaming && T - screamAt > 1.75) { screaming = false; Play(false); }
        double q = T - screamAt, env = q < 1.7 ? SS(0, .1, q) * (1 - SS(1, 1.7, q)) : 0;
        Shake = env * .06; Noise = env; Fade = Page == 3 ? SS(0, .7, T - sceneAt) : 1;
        Hint = Page == 3 && T - sceneAt < 8 ? 1 : 0;
        Yaw = GX * .6 + Math.Sin(T * .5) * .05; Pitch = GY * .3 + Math.Sin(T * .8) * .03;
        Jaw = .07 + .05 * Math.Sin(T * .9) + env * .5;
        EyeOn = (Flicker ? .85 + .15 * N(T * 6, 1) : 1) * (Fr(T * .19) < .025 ? .1 : 1) * (1 + env * .6);
        double half = W / (double)HT;
        Dim = 1; OffY = 0; samples = 2;
        if (Page != 3)
        {
            bool side = W >= 90;
            OffX = side ? Math.Min(half * .5, 1.0) : 0; Size = Math.Min(.52, half * .33); Dim = side ? 1 : .45;
            if (Page == 4) { OffX = 0; Size = .5 + (T - leaveAt) * .5; OffY = -.1 * (T - leaveAt); Fade = 1 - SS(1.1, 1.7, T - leaveAt); }
            Pose(); return Creature;
        }
        OffX = 0;
        if (Scene == 0)
        {
            Size = Math.Min(.53, half * .42) * (1 + env * .6); OffY = env * .5 - .02;
            Pose(); return Creature;
        }
        if (Scene == 1)
        {
            if (env > 0) { Size = .5 + env * .5; OffY = env * .62; Yaw = 0; Pitch = 0; Pose(); return Creature; }
            Cam += dt * .45;
            if (T > nextDark) { darkAt = T; nextDark = T + 4 + Rnd.NextDouble() * 4; moved = false; }
            double d = T - darkAt;
            Power = d < 1.1 ? 1 - SS(0, .08, d) + SS(.85, 1.1, d) : 1;
            if (d > .4 && d < 1.1 && !moved)
            {
                moved = true;
                Dist *= .76;
                if (Dist < 1.45) { Dist = 5.6; if (Scares) Scream(); }
            }
            samples = 4;
            return Hall;
        }
        double w = T - wakeAt;
        Shut = w < 1.3 ? SS(0, .12, w) * (1 - SS(1.05, 1.2, w)) : 0;
        Stare = w > 1 && w < 6 ? 1 - SS(4.5, 6, w) : 0;
        samples = 4;
        return Swarm;
    }

    static bool Key(ConsoleKeyInfo k)
    {
        bool up = k.Key == ConsoleKey.UpArrow || k.Key == ConsoleKey.W, dn = k.Key == ConsoleKey.DownArrow || k.Key == ConsoleKey.S;
        bool ok = k.Key == ConsoleKey.Enter || k.Key == ConsoleKey.Spacebar, esc = k.Key == ConsoleKey.Escape;
        int num = k.KeyChar >= '1' && k.KeyChar <= '6' ? k.KeyChar - '1' : -1;
        if (Page == 0)
        {
            if (up) Sel = (Sel + 5) % 6;
            if (dn) Sel = (Sel + 1) % 6;
            if (num >= 0) { Sel = num; ok = true; }
            if (esc) Sel = 5;
            if (!ok) return true;
            if (Sel < 3) Open(Sel);
            else if (Sel == 3) { Page = 1; SetSel = 0; }
            else if (Sel == 4) Page = 2;
            else { Page = 4; leaveAt = T; if (Scares) Scream(); }
        }
        else if (Page == 1)
        {
            if (up) SetSel = (SetSel + 4) % 5;
            if (dn) SetSel = (SetSel + 1) % 5;
            bool lf = k.Key == ConsoleKey.LeftArrow || k.Key == ConsoleKey.A, rt = k.Key == ConsoleKey.RightArrow || k.Key == ConsoleKey.D;
            if (esc || (ok && SetSel == 4)) { Page = 0; return true; }
            if (!lf && !rt && !ok) return true;
            if (SetSel == 0) ColI = (ColI + (lf ? 4 : 1)) % 5;
            else if (SetSel == 1) { Sound = !Sound; Play(false); }
            else if (SetSel == 2) Scares = !Scares;
            else if (SetSel == 3) Flicker = !Flicker;
        }
        else if (Page == 2) { if (ok || esc) Page = 0; }
        else if (Page == 3)
        {
            if (esc) { Page = 0; if (screaming) { screaming = false; screamAt = -9; Play(false); } }
            else if (num >= 0 && num < 5) ColI = num;
            else if (k.Key == ConsoleKey.Spacebar)
            {
                if (Scene == 0) Scream();
                else if (Scene == 1) { if (T - darkAt > 1.3) nextDark = T; }
                else if (T - wakeAt > 1.5) wakeAt = T;
            }
        }
        return true;
    }

    static int Main(string[] a)
    {
        Stream o = Console.OpenStandardOutput();
        if (a.Length == 9 && a[0] == "still")     // still page scene w h lookX lookY time event
        {
            System.Globalization.CultureInfo inv = System.Globalization.CultureInfo.InvariantCulture;
            int pg = int.Parse(a[1]), sc = int.Parse(a[2]), smp; double ev = double.Parse(a[8], inv);
            W = int.Parse(a[3]); HT = int.Parse(a[4]); GX = double.Parse(a[5], inv); GY = double.Parse(a[6], inv); T = double.Parse(a[7], inv);
            Txt = new char[HT, W]; TCol = new int[HT, W]; Page = pg; Scene = sc; sceneAt = T - 3; nextDark = 1e9;
            if (sc == 1) Dist = ev; else if (ev > 0) { screamAt = T - ev; wakeAt = T - ev; }
            Shader sh = Step(0, out smp); DrawText();
            byte[] s = Frame(sh, smp); o.Write(s, 0, s.Length);
            return 0;
        }
        IntPtr hout = IntPtr.Zero, hin = IntPtr.Zero, win = IntPtr.Zero;
        int old = 0, oldIn = 0;
        bool vt = false, mouse = true;
        try
        {
            hout = GetStdHandle(-11); hin = GetStdHandle(-10);
            GetConsoleMode(hout, out old); GetConsoleMode(hin, out oldIn);
            vt = SetConsoleMode(hout, old | 5);
            SetConsoleMode(hin, (oldIn & ~0x40) | 0x80);   // stop clicks from freezing the window
            win = GetForegroundWindow();
        }
        catch (TypeLoadException) { mouse = false; vt = true; }
        if (!vt) { Console.WriteLine("HOLLOW needs a Windows 10 or 11 Command Prompt window."); return 1; }
        try { MakeSound(); } catch (Exception) { drone = null; }
        Action<string> put = delegate(string s) { byte[] b = Encoding.ASCII.GetBytes(s); o.Write(b, 0, b.Length); o.Flush(); };
        bool run = true;
        Console.CancelKeyPress += delegate(object s, ConsoleCancelEventArgs e) { e.Cancel = true; run = false; };
        put("\x1b[?1049h\x1b[?25l\x1b[0m\x1b[2J");
        try
        {
            double vx = 0, vy = 0, ax = 0, ay = 0, look = 0, moveAt = -9;
            bool first = true;
            PT lp = new PT();
            Stopwatch sw = Stopwatch.StartNew();
            Play(false);
            while (run)
            {
                double now = sw.Elapsed.TotalSeconds, dt = Math.Min(.05, now - T);
                T = now;
                int w = Math.Max(20, Console.WindowWidth), h = Math.Max(8, Console.WindowHeight);
                if (w != W || h != HT) { W = w; HT = h; Txt = new char[h, w]; TCol = new int[h, w]; put("\x1b[0m\x1b[2J"); }
                while (Console.KeyAvailable) Key(Console.ReadKey(true));
                if (Page == 4 && T - leaveAt > 1.8) break;
                PT p; RC r;
                if (mouse && GetCursorPos(out p))
                {
                    if (!first && (p.X != lp.X || p.Y != lp.Y)) moveAt = now;
                    first = false; lp = p;
                    if (now - moveAt < 2.5 && GetWindowRect(win, out r) && r.R > r.L)
                    {
                        double s = Math.Max(200, (r.R - r.L) * .5);
                        ax = (p.X - (r.L + r.R) * .5) / s; ay = -(p.Y - (r.T + r.B) * .5) / s * 1.5;
                        double l = Len(ax, ay);
                        if (l > 1) { ax /= l; ay /= l; }
                    }
                }
                if (now - moveAt > 2.5 && now > look)
                {
                    double t = Rnd.NextDouble() * 6.283, d = Rnd.NextDouble() < .4 ? 0 : .3 + Rnd.NextDouble() * .6;
                    ax = Math.Cos(t) * d; ay = Math.Sin(t) * d; look = now + 1.2 + Rnd.NextDouble() * 2.5;
                }
                vx += ((ax - GX) * 60 - vx * 13) * dt; GX += vx * dt;
                vy += ((ay - GY) * 60 - vy * 13) * dt; GY += vy * dt;
                for (int i = 0; i < 3; i++) K[i] += (COLS[ColI][i] - K[i]) * Math.Min(1, dt * 8);
                int smp;
                Shader f = Step(dt, out smp);
                Array.Clear(Txt, 0, Txt.Length);
                DrawText();
                byte[] fr = Frame(f, smp);
                o.Write(fr, 0, fr.Length); o.Flush();
                int rest = 33 - (int)((sw.Elapsed.TotalSeconds - now) * 1000);
                if (rest > 0) Thread.Sleep(rest);
            }
        }
        finally
        {
            Sound = false; Play(false);
            put("\x1b[0m\x1b[?25h\x1b[?1049l");
            if (mouse) { SetConsoleMode(hout, old); SetConsoleMode(hin, oldIn); }
        }
        return 0;
    }
}
