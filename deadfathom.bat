//>nul 2>nul||@goto :batch
/*
:batch
@echo off
cls
title DEADFATHOM
rem Builds the C# code below with the compiler that ships with Windows, then runs it.
setlocal
set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
if not exist "%CSC%" (
  echo Could not find the .NET Framework 4 compiler that normally comes with Windows.
  pause
  exit /b 1
)
set "EXE=%TEMP%\deadfathom_%RANDOM%.exe"
echo Flooding the airlock...
"%CSC%" /nologo /optimize+ /nowarn:0649 /out:"%EXE%" "%~f0"
if errorlevel 1 (
  echo DEADFATHOM could not be built. The message above says why.
  pause
  exit /b 1
)
"%EXE%"
if errorlevel 1 pause
del "%EXE%" >nul 2>nul
exit /b
*/
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;

// ======================================================================
//  LEVELS.  Edit these to make your own!
//  # steel  % pipes  & coral  O porthole  ~ water  l lamp  P start
//  D door   K amber door   J blue door   S secret wall   X exit hatch
//  A lurcher  F drifter  C crusher  W warden (boss)  T pressure tank
//  + health  a suit  r rivets  s shells  c cells  3 scattergun  4 arc coil
//  k amber valve   j blue valve
// ======================================================================
static class Maps
{
    public static readonly string[] Name = { "INTAKE", "PUMP HALLS", "CORAL THROAT", "THE WARDEN" };
    public static readonly string[] Intro = {
        "Station Nine stopped answering eleven days ago.|You are the only diver close enough to look.||Find the amber valve. Reach the hatch.",
        "The pumps are still running.|Something has been feeding on the crew.||The blue valve opens the way to the amber one.",
        "The reef has grown straight through the hull.|It is warm. It is breathing.||You will need both valves.",
        "Every light in the station leads here.|It has been waiting for someone to bring it a way up.||Do not let it leave." };
    public static readonly string[][] Grid = {
      new string[] {
        "##############################",
        "#P..l...#......#%%%%%%%%%%%%%#",
        "#.......D..A...#.....l.......#",
        "#..r....#..l...D..~~~~~~..A..#",
        "#.......#......#..~~~~~~.....#",
        "####D####..+...#..~~T~~~..F..#",
        "#......##......#.............#",
        "#..l...#####D###%%%%%%D%%%%%%#",
        "#.A....#.......#O....l......O#",
        "#....r.#...l...#....A........#",
        "#......D.......D.........3...#",
        "#.T....#....A..#O...........O#",
        "###S####...s...######K########",
        "&aa++c&#.......#.....l.......#",
        "&..s...###D#####...C.....r...#",
        "&&&&&&&#.......#.............#",
        "#k..A..D...l...#..T..A....+..#",
        "#..l...#.......#.............#",
        "#....F.#...A...#......l......#",
        "####################X#########" },
      new string[] {
        "##################################",
        "#P....#%%%%%%%%%%%%%%%%#.........#",
        "#..l..#....~~~~~~~~....#..A...l..#",
        "#.....D....~~~~~~~~..A.D......r..#",
        "#.r...#..l.~~~~~~~~.l..#.T.......#",
        "###D###....~~F~~~~~....#....C....#",
        "#.....#................#........+#",
        "#..A..#%%%%%D%%%%%%D%%%#####D#####",
        "#.l...#........#.......#.........#",
        "#.....D....A...#..l..s.#..l......#",
        "#..s..#..l.....#.F.....O.....F...#",
        "#.....#........D.......O.........#",
        "################...T...#....j....#",
        "#......#.......#.......###########",
        "#..l...#..4....#####D###.........#",
        "#..C...S....c..#.......#..l..A...#",
        "X......#.......#..l....D.........#",
        "#...c..###D#####.....A.#..+...r..#",
        "#......K..........~~~~.#.........#",
        "#..A...#..l....A..~~~~.####D######",
        "########..........~~~~.#....l....#",
        "#k..~~~J..T.......~~~~.D...F..C..#",
        "#.l.~F~#.......+.......#.s.......#",
        "#...~~~#...............#...a.....#",
        "##################################" },
      new string[] {
        "&&&&&&&&&&&&&&&&&&&&&&&&&&&&&&&&&&",
        "&P...&&&....A...&&&&....~~~~..&&&&",
        "&..l..&&..l.....&&&....~~F~~~..&&&",
        "&..s........&&......l..~~~~~~...&&",
        "&&...&&&...&&&&..A&&...~~~~~..C.&&",
        "&&&&&&&&&..&&&&&..&&&...~~~......&",
        "&&..+.&&&...&&&&..&&&&&......l..r&",
        "&...~~~..A...&&&..&&&&&&&&&.&&&&&&",
        "&.F~~~~~..l...&&..##########..&&&&",
        "&..~~~~~....C.&&..#....l...#...&&&",
        "&&..~~~..&&&..&...#.k......D.A..&&",
        "&&&.....&&&&&.....#...F..A.#....&&",
        "&&&&&&.&&&&&&&..T.#........#..l.&&",
        "&&a.&&..&&&&&&&...##########....&&",
        "&&..S....l..&&&&......&&&&&....&&&",
        "&&+c&&......F&&&&..l.....A....&&&&",
        "&&&&&&&..A....&&&&.....&&&&..s.&&&",
        "##########K#######..T..&&&&&&&&&&&",
        "#...l....#.......O#D###%%%%%%%%%%%",
        "#..C.....D..l....O#...l.~~~~....j%",
        "#........#....A...#.....~F~~..A..%",
        "#...T..c.O........#..+..~~~~..l..%",
        "#........O..r....O#..............%",
        "####J#############%%%%%%%%%%%%%%%%",
        "#....l....X#######################",
        "#..s..+...########################",
        "##################################" },
      new string[] {
        "##########################",
        "#P..l.#..................#",
        "#..s..#..l............l..#",
        "#..c..D.....~~~~~~~~.....#",
        "#..+..#....~~~~~~~~~~....#",
        "#..a..#....~~##~~##~~..s.#",
        "#######.c..~~##~~##~~....#",
        "#++rr#......~~~~~~~~.....X",
        "#s..cS......~~~W~~~~..+..#",
        "#rr.a#......~~~~~~~~.....#",
        "######..+..~~##~~##~~....#",
        "#.....l....~~##~~##~~..c.#",
        "#..r.......~~~~~~~~~~....#",
        "#...........~~~~~~~~.....#",
        "#.....l..............l...#",
        "#..T..........T.......T..#",
        "##########################" } };
}

// ======================================================================
//  PICTURES.  Everything is painted by code when the game starts.
// ======================================================================
class Tex
{
    public int W, H;
    public int[] P;                                  // 0xAARRGGBB, alpha 0 = clear, 254 = glows
    public Tex(int w, int h) { W = w; H = h; P = new int[w * h]; }
    public int At(double u, double v)
    {
        int x = (int)(u * W), y = (int)(v * H);
        if (x < 0) x = 0; if (y < 0) y = 0; if (x >= W) x = W - 1; if (y >= H) y = H - 1;
        return P[y * W + x];
    }
    static int B(double v) { return v < 0 ? 0 : v > 255 ? 255 : (int)v; }
    public void Set(int x, int y, int c, double m, bool glow)
    {
        if (x < 0 || y < 0 || x >= W || y >= H) return;
        P[y * W + x] = (glow ? 254 : 255) << 24 | B((c >> 16 & 255) * m) << 16 | B((c >> 8 & 255) * m) << 8 | B((c & 255) * m);
    }
    public void Blob(double cx, double cy, double rx, double ry, int c, bool glow)
    {
        for (int y = (int)(cy - ry) - 1; y <= cy + ry + 1; y++)
            for (int x = (int)(cx - rx) - 1; x <= cx + rx + 1; x++)
            {
                double dx = (x + .5 - cx) / rx, dy = (y + .5 - cy) / ry, d = dx * dx + dy * dy;
                if (d > 1) continue;
                double z = Math.Sqrt(1 - d), l = glow ? .75 + .5 * z : .3 + .85 * Math.Max(0, -dx * .4 - dy * .6 + z * .68);
                if (!glow) l *= .88 + .24 * Art.H(x, y);
                Set(x, y, c, l, glow);
            }
    }
    public void Limb(double x0, double y0, double x1, double y1, double w0, double w1, int c, bool glow)
    {
        double r = Math.Max(w0, w1) + 1, dx = x1 - x0, dy = y1 - y0, q = dx * dx + dy * dy + 1e-6, ln = Math.Sqrt(q);
        for (int y = (int)(Math.Min(y0, y1) - r); y <= Math.Max(y0, y1) + r; y++)
            for (int x = (int)(Math.Min(x0, x1) - r); x <= Math.Max(x0, x1) + r; x++)
            {
                double px = x + .5 - x0, py = y + .5 - y0, h = Math.Max(0, Math.Min(1, (px * dx + py * dy) / q));
                double ex = px - dx * h, ey = py - dy * h, w = w0 + (w1 - w0) * h, d = Math.Sqrt(ex * ex + ey * ey) / w;
                if (d > 1) continue;
                double z = Math.Sqrt(1 - d * d), l = glow ? 1.1 : .32 + .8 * Math.Max(0, (-ex * .5 - ey * .5) / w + z * .7);
                Set(x, y, c, l, glow);
            }
    }
    public void Box(int x, int y, int w, int h, int c, bool glow)
    {
        for (int j = 0; j < h; j++) for (int i = 0; i < w; i++)
            Set(x + i, y + j, c, glow ? 1 : (j == 0 || i == 0 ? 1.35 : j == h - 1 || i == w - 1 ? .55 : .9 + .2 * Art.H(x + i, y + j)), glow);
    }
    public void Fang(double x, double y, double w, double h, int c)     // h below 0 points up
    {
        int n = (int)Math.Abs(h);
        for (int j = 0; j <= n; j++)
        {
            double ww = w * (1 - j / (n + 1.0));
            for (int i = (int)(x - ww); i <= x + ww; i++) Set(i, (int)(y + (h > 0 ? j : -j)), c, 1.05 - .35 * j / (n + 1.0), false);
        }
    }
}

static class Art
{
    public static Tex[] Wall = new Tex[10];          // steel pipes coral porthole door amber blue exit floor ceiling
    public static Tex[][] Mob = new Tex[4][];        // [kind][walk, walk, attack]
    public static Tex[] Item = new Tex[128], Gun = new Tex[4];
    public static Tex Globe, Orb, Tank, Boom;

    public static double Fr(double v) { return v - Math.Floor(v); }
    public static double H(double x, double y)
    {
        x = Fr(x * .12334); y = Fr(y * .45621);
        double d = x * (x + 45.32) + y * (y + 45.32);
        return Fr((x + d) * (y + d) * 1.7);
    }
    static double N(double x, double y, int wrap)
    {
        double i = Math.Floor(x), j = Math.Floor(y), f = x - i, g = y - j;
        f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g);
        double i1 = (i + 1) % wrap, j1 = (j + 1) % wrap; i %= wrap; j %= wrap;
        double a = H(i + 7, j + 3), b = H(i1 + 7, j + 3), c = H(i + 7, j1 + 3), d = H(i1 + 7, j1 + 3);
        return (a + (b - a) * f) * (1 - g) + (c + (d - c) * f) * g;
    }
    static double FB(int x, int y) { return N(x / 16.0, y / 16.0, 4) * .5 + N(x / 8.0, y / 8.0, 8) * .3 + N(x / 4.0, y / 4.0, 16) * .2; }

    static Tex Steel(bool dark)
    {
        Tex t = new Tex(64, 64);
        for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++)
        {
            double m = .8 + .35 * FB(x, y); int px = x % 32, py = y % 32;
            if (px == 0 || py == 0) m *= .4; else if (px == 1 || py == 1) m *= 1.25;
            double rust = Math.Max(0, FB(x + 5, y / 2 + 9) - .52) * 4;
            int bx = px > 16 ? 32 - px : px, by = py > 16 ? 32 - py : py;
            if (Math.Abs(bx - 4) < 2 && Math.Abs(by - 4) < 2) m *= bx + by < 8 ? 1.5 : .7;
            if (rust > 1) rust = 1;
            double k = dark ? .6 : 1;
            t.P[y * 64 + x] = 255 << 24 | C((78 + 62 * rust) * m * k) << 16 | C((104 - 22 * rust) * m * k) << 8 | C((112 - 66 * rust) * m * k);
        }
        return t;
    }
    static int C(double v) { return v < 0 ? 0 : v > 255 ? 255 : (int)v; }

    static void Wheel(Tex t, double cx, double cy, double r, int c, bool glow)
    {
        for (int i = 0; i < 40; i++)
        {
            double a = i * .15708, b = a + .16;
            t.Limb(cx + Math.Cos(a) * r, cy + Math.Sin(a) * r, cx + Math.Cos(b) * r, cy + Math.Sin(b) * r, r * .17, r * .17, c, glow);
        }
        for (int i = 0; i < 3; i++)
        {
            double a = i * 1.0472 + .3;
            t.Limb(cx - Math.Cos(a) * r, cy - Math.Sin(a) * r, cx + Math.Cos(a) * r, cy + Math.Sin(a) * r, r * .1, r * .1, c, glow);
        }
        t.Blob(cx, cy, r * .28, r * .28, c, glow);
    }
    static Tex Door(int band)
    {
        Tex t = Steel(true);
        for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++)
        {
            bool edge = x < 5 || x > 58;
            if (edge) t.Set(x, y, 0x3a4448, x == 4 || x == 59 ? .5 : 1, false);
            if (y > 51 && !edge) t.Set(x, y, ((x + y) / 6 & 1) == 0 ? 0xc79a1e : 0x1b1b1b, .9, false);
            if (Math.Abs(x - 32) < 1) t.Set(x, y, 0x101416, 1, false);
        }
        Wheel(t, 32, 28, 11, band == 0 ? 0x8d9698 : band, false);
        if (band != 0) { t.Box(8, 5, 48, 5, band, true); t.Box(8, 46, 48, 3, band, true); }
        return t;
    }

    static Tex Lurcher(int f)
    {
        Tex t = new Tex(64, 64);
        int skin = 0x3f6a63, dk = 0x27443f; double s = f == 1 ? 3 : -3, up = f == 2 ? 1 : 0;
        t.Limb(25, 44, 20 - s, 54, 5, 4, dk, false); t.Limb(20 - s, 54, 17 + s, 62, 4, 2, dk, false);
        t.Limb(39, 44, 44 + s, 54, 5, 4, dk, false); t.Limb(44 + s, 54, 47 - s, 62, 4, 2, dk, false);
        t.Limb(16, 32, 8, 44 - up * 20, 4, 3, dk, false); t.Limb(48, 32, 56, 44 - up * 20, 4, 3, dk, false);
        for (int i = -1; i < 2; i++)
        {
            t.Limb(8, 44 - up * 20, 6 + i * 4, 52 - up * 34, 1.6, .7, 0xd8d2b8, false);
            t.Limb(56, 44 - up * 20, 58 + i * 4, 52 - up * 34, 1.6, .7, 0xd8d2b8, false);
        }
        for (int i = 0; i < 6; i++) t.Limb(18 + i * 5.5, 18 - (i % 2) * 2, 16 + i * 6, 9 - (i % 2) * 3, 1.5, .6, 0x7a4a3a, false);
        t.Blob(32, 32, 19, 18, skin, false);
        t.Blob(32, 38, 15, 5 + up * 5, 0x2a0608, false);
        for (int i = 0; i < 7; i++)
        {
            double x = 20 + i * 4, c = Math.Abs(i - 3);
            t.Fang(x, 34 - up * 4 + c * .8, 1.6, 6 + (i % 2) * 3, 0xe9e2c4);
            t.Fang(x + 1, 43 + up * 4 - c * .8, 1.4, -5, 0xd8cda6);
        }
        t.Blob(22, 24, 4, 4.5, 0xcfe6d8, true); t.Blob(42, 24, 4, 4.5, 0xcfe6d8, true);
        t.Blob(23, 25, 1.3, 2, 0x0a1210, false); t.Blob(41, 25, 1.3, 2, 0x0a1210, false);
        t.Limb(32, 15, 36, 6, 1.4, 1, dk, false); t.Limb(36, 6, 44, 6, 1, 1, dk, false);
        t.Blob(46, 9, 3.6, 3.6, 0xb8ff6a, true);
        return t;
    }
    static Tex Drifter(int f)
    {
        Tex t = new Tex(64, 64);
        for (int i = 0; i < 8; i++)
        {
            double x = 16 + i * 4.6, px = x, py = 28;
            for (int k = 1; k <= 7; k++)
            {
                double nx = x + Math.Sin(k * .9 + i * 1.3 + f * 1.6) * (1.2 + k * .55) + (f == 2 ? (i - 3.5) * k * .5 : 0), ny = 28 + k * 4.6;
                t.Limb(px, py, nx, ny, 2.2 - k * .22, 2 - k * .22, i % 2 == 0 ? 0x7a3f9c : 0xb05ec0, k == 7); px = nx; py = ny;
            }
        }
        t.Blob(32, 21, 20, 16, 0x6a3a98, false);
        t.Blob(32, 17, 13, 9, 0x9a5cc8, false);
        t.Blob(32, 21, 7 + (f == 2 ? 4 : 0), 6 + (f == 2 ? 3 : 0), 0xff7ad8, true);
        t.Blob(32, 21, 3, 5, 0x240820, false);
        for (int i = 0; i < 9; i++) t.Blob(14 + i * 4.5, 31 + Math.Sin(i * .78) * 3, 2, 2, 0xffb0ec, true);
        return t;
    }
    static Tex Crusher(int f)
    {
        Tex t = new Tex(80, 64);
        int sh = 0x9a4f2c, dk = 0x5e2d1c; double s = f == 1 ? 3 : -3, up = f == 2 ? 18 : 0;
        for (int i = 0; i < 3; i++) for (int k = -1; k < 2; k += 2)
        {
            double bx = 40 + k * (14 + i * 4), kx = 40 + k * (24 + i * 5), a = (i % 2 == 0 ? s : -s);
            t.Limb(bx, 42, kx, 40 + a, 3, 3, dk, false); t.Limb(kx, 40 + a, kx + k * 2, 62, 3, 1, dk, false);
        }
        t.Blob(40, 32, 27, 19, sh, false);
        for (int i = 0; i < 5; i++) t.Limb(20 + i * 10, 20 + Math.Abs(i - 2) * 3, 20 + i * 10, 11 + Math.Abs(i - 2) * 4, 3, .8, 0xd0a070, false);
        for (int i = 0; i < 9; i++) t.Blob(22 + i * 4.5, 28 + (i * 7 % 5), 2, 2, 0xc9c1a4, false);
        t.Blob(40, 44, 12, 5 + (f == 2 ? 3 : 0), 0x1c0605, false);
        for (int i = 0; i < 5; i++) { t.Fang(31 + i * 4.5, 40, 1.8, 6, 0xe0d2a8); }
        t.Limb(33, 30, 31, 22, 1.6, 1.6, dk, false); t.Limb(47, 30, 49, 22, 1.6, 1.6, dk, false);
        t.Blob(31, 21, 3.2, 3.2, 0xff5a20, true); t.Blob(49, 21, 3.2, 3.2, 0xff5a20, true);
        for (int k = -1; k < 2; k += 2)
        {
            double cx = 40 + k * 29, cy = 40 - up;
            t.Limb(40 + k * 20, 36, cx, cy, 5, 5, dk, false);
            t.Blob(cx, cy - 5, 9, 11, 0xb86036, false);
            t.Limb(cx - 5, cy - 12, cx - 3, cy - 22, 4, 1, 0xd88850, false); t.Limb(cx + 5, cy - 12, cx + 3, cy - 21, 3.5, 1, 0xd88850, false);
        }
        return t;
    }
    static Tex Warden(int f)
    {
        Tex t = new Tex(112, 112);
        int sk = 0x2f5560, dk = 0x1a323c; double w = f * 1.3, op = f == 2 ? 1 : 0;
        for (int i = 0; i < 9; i++)
        {
            double a = -.3 + i * .47, px = 56 + Math.Cos(a) * 24, py = 66 + Math.Sin(a) * 18;
            for (int k = 1; k <= 6; k++)
            {
                double b = a + Math.Sin(k * .8 + i + w) * .3, nx = 56 + Math.Cos(b) * (24 + k * 6.2), ny = Math.Min(109, 66 + Math.Sin(b) * (18 + k * 6));
                t.Limb(px, py, nx, ny, 7 - k * .9, 6.2 - k * .9, k % 2 == 0 ? dk : sk, false); px = nx; py = ny;
            }
            t.Blob(px, py, 2, 2, 0x58e0d0, true);
        }
        t.Blob(56, 50, 36, 40, sk, false);
        for (int i = 0; i < 40; i++) t.Blob(26 + H(i, 1) * 60, 14 + H(i, 2) * 66, 1.5 + H(i, 3) * 3, 1.5 + H(i, 3) * 2, H(i, 4) < .5 ? dk : 0x47727a, false);
        double mr = 19 + op * 5;
        t.Blob(56, 64, mr + 3, mr + 1, 0x74363c, false); t.Blob(56, 64, mr, mr - 2, 0x1a0306, false);
        for (int r = 0; r < 3; r++) for (int i = 0; i < 16 - r * 3; i++)
        {
            double a = i * 6.2832 / (16 - r * 3) + r * .3, q = mr - 1 - r * 5, e = q - 5.5;
            t.Limb(56 + Math.Cos(a) * q, 64 + Math.Sin(a) * (q - 2), 56 + Math.Cos(a) * e, 64 + Math.Sin(a) * (e - 1), 1.7, .5, r == 0 ? 0xefe4c0 : 0xb8a880, false);
        }
        t.Blob(56, 64, 4 + op * 3, 4 + op * 3, 0xff3f6a, true);
        for (int i = 0; i < 9; i++)
        {
            double a = 3.5 + i * .325, x = 56 + Math.Cos(a) * 27, y = 48 + Math.Sin(a) * 27, r = i == 4 ? 6 : 3 + (i % 2) * 1.3;
            t.Blob(x, y, r + 1.5, r + 1.5, dk, false); t.Blob(x, y, r, r, 0xffd24a, true); t.Blob(x, y + .5, r * .3, r * .75, 0x100806, false);
        }
        return t;
    }

    static Tex Pick(char c)
    {
        Tex t = new Tex(32, 32);
        if (c == '+') { t.Box(7, 12, 18, 18, 0xd8dcd8, false); t.Box(11, 9, 10, 3, 0x8a9290, false); t.Box(14, 15, 4, 12, 0x1fd070, true); t.Box(10, 19, 12, 4, 0x1fd070, true); }
        else if (c == 'a') { t.Blob(16, 20, 11, 11, 0x3c78b4, false); t.Blob(16, 12, 7, 6, 0xc89a3a, false); t.Blob(16, 12, 4, 4, 0x8fe4ff, true); t.Box(12, 21, 8, 6, 0xc89a3a, false); }
        else if (c == 'r') { t.Box(6, 18, 20, 12, 0x5b6a50, false); for (int i = 0; i < 4; i++) { t.Limb(9 + i * 4.6, 18, 9 + i * 4.6, 11, 1.7, 1.7, 0xc8ccd0, false); } t.Box(9, 22, 14, 3, 0xffd23a, true); }
        else if (c == 's') { for (int i = 0; i < 4; i++) { t.Box(6 + i * 5, 14, 4, 16, 0xb8402c, false); t.Box(6 + i * 5, 25, 4, 5, 0xe0b040, false); } }
        else if (c == 'c') { t.Box(8, 14, 16, 16, 0x2c4c60, false); t.Box(11, 17, 10, 10, 0x4af0ff, true); t.Box(12, 11, 8, 3, 0x9aa4a8, false); }
        else if (c == 'k' || c == 'j') Wheel(t, 16, 18, 9.5, c == 'k' ? 0xffb020 : 0x3a9cff, true);
        else if (c == '3') { t.Limb(3, 20, 24, 18, 2.6, 2.6, 0x8a949a, false); t.Limb(3, 24, 22, 23, 2.6, 2.6, 0x707a80, false); t.Limb(22, 21, 29, 28, 3, 2.5, 0x8a5a30, false); }
        else { t.Limb(5, 20, 22, 20, 3, 4, 0x5a6a70, false); for (int i = 0; i < 4; i++) t.Limb(7 + i * 4, 15, 7 + i * 4, 25, 1.2, 1.2, 0x4af0ff, true); t.Limb(22, 21, 28, 28, 3, 2.5, 0x3a4448, false); }
        return t;
    }

    static Tex Hands(int k)
    {
        Tex t = new Tex(72, 60);
        int gl = 0xb06a24, cuff = 0x9aa2a4, mt = 0x6d7a80, lt = 0x9fb0b6;
        if (k == 0)
        {
            t.Limb(46, 44, 26, 12, 3.4, 3, mt, false); t.Blob(23, 9, 8, 7, lt, false); t.Blob(19, 5, 4.4, 4, 0x000000, false);
            for (int y = 0; y < 10; y++) for (int x = 10; x < 26; x++) if ((x - 19) * (x - 19) + (y - 4) * (y - 4) < 17 || (x < 19 && y < 4)) t.P[y * 72 + x] = 0;
        }
        else if (k == 1)
        {
            t.Limb(36, 46, 36, 20, 7, 5.5, mt, false); t.Limb(36, 26, 36, 10, 3.6, 3.2, lt, false); t.Blob(36, 9, 2, 2, 0x080a0c, false);
            t.Limb(46, 44, 47, 24, 4, 4, 0xb8402c, false); t.Blob(47, 22, 3, 2, lt, false); t.Box(33, 28, 6, 4, 0xffd23a, true);
        }
        else if (k == 2)
        {
            t.Limb(31, 48, 32, 10, 6.4, 4.6, mt, false); t.Limb(42, 48, 41, 10, 6.4, 4.6, mt, false);
            t.Blob(32, 8, 3, 2.4, 0x06080a, false); t.Blob(41, 8, 3, 2.4, 0x06080a, false);
            t.Box(26, 24, 21, 4, 0xc89a3a, false); t.Limb(30, 38, 43, 38, 6, 6, 0x7a4c28, false);
            t.Limb(8, 60, 28, 40, 8, 6, gl, false);
        }
        else
        {
            t.Limb(36, 50, 36, 18, 9, 7, 0x3c4a50, false);
            for (int i = 0; i < 5; i++) t.Limb(27 + i * .5, 40 - i * 5, 45 - i * .5, 40 - i * 5, 1.5, 1.5, 0x4af0ff, true);
            t.Limb(30, 18, 32, 5, 2, 1, lt, false); t.Limb(42, 18, 40, 5, 2, 1, lt, false); t.Blob(36, 7, 2.4, 2.4, 0xd8ffff, true);
        }
        t.Limb(62, 62, 46, 46, 10, 7.5, gl, false); t.Limb(66, 64, 58, 57, 11, 10.5, cuff, false);
        for (int i = 0; i < 4; i++) t.Blob(40 + i * 3.4, 43 + i * 2.6, 3.4, 3, 0xc87a2c, false);
        return t;
    }

    public static void Make()
    {
        Wall[0] = Steel(false);
        Tex p = new Tex(64, 64), co = new Tex(64, 64), fl = new Tex(64, 64), ce = new Tex(64, 64);
        for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++)
        {
            int px = x % 16; double a = (px - 7.5) / 7.5, z = Math.Sqrt(Math.Max(0, 1 - a * a)), m = .25 + z * .8 - a * .25;
            int which = x / 16; int col = which == 1 ? 0x8a4a34 : which == 3 ? 0x4d7a6a : 0x5c6c74;
            bool ring = (y + which * 23) % 40 < 6; if (ring) m *= (y + which * 23) % 40 == 0 ? .5 : 1.35;
            p.Set(x, y, col, m * (.75 + .5 * FB(x, y)), false);
            double n = FB(x, y), n2 = FB(63 - y, x), e = Math.Abs(n - .5) * 9;
            co.Set(x, y, n2 > .56 ? 0xa8485a : n2 > .47 ? 0x7a5a48 : 0x356a5c, (.35 + Math.Min(1, e) * .55) * (.6 + n), false);
            if (H(x / 3, y / 3) > .965) co.Set(x, y, 0x5affc8, .9, true);
            bool gr = x % 8 < 2 || y % 8 < 2;
            fl.Set(x, y, 0x4c5a5e, (gr ? 1 : .42) * (.65 + .6 * FB(x, y)), false);
            ce.Set(x, y, 0x3a464c, (x % 32 < 2 || y % 32 < 2 ? .4 : 1) * (.6 + .6 * FB(y, x)), false);
        }
        Wall[1] = p; Wall[2] = co; Wall[8] = fl; Wall[9] = ce;
        Tex o = Steel(false); o.Blob(32, 30, 22, 22, 0x8c7a4a, false); 
        for (int y = 0; y < 64; y++) for (int x = 0; x < 64; x++)
        {
            double d = Math.Sqrt((x - 32) * (x - 32) + (y - 30) * (y - 30));
            if (d < 17) o.Set(x, y, 0x1e7f9c, (.35 + .9 * Math.Max(0, 1 - y / 44.0)) * (.7 + .6 * FB(x * 2 % 64, y)), true);
        }
        Wall[3] = o; Wall[4] = Door(0); Wall[5] = Door(0xffb020); Wall[6] = Door(0x3a9cff);
        Tex ex = Steel(true); ex.Blob(32, 33, 27, 27, 0x4a565a, false); Wheel(ex, 32, 33, 17, 0x38ff8a, true); ex.Box(14, 1, 36, 4, 0x38ff8a, true);
        Wall[7] = ex;
        Mob[0] = new Tex[] { Lurcher(0), Lurcher(1), Lurcher(2) };
        Mob[1] = new Tex[] { Drifter(0), Drifter(1), Drifter(2) };
        Mob[2] = new Tex[] { Crusher(0), Crusher(1), Crusher(2) };
        Mob[3] = new Tex[] { Warden(0), Warden(1), Warden(2) };
        foreach (char c in "+arsc34kj") Item[c] = Pick(c);
        for (int i = 0; i < 4; i++) Gun[i] = Hands(i);
        Globe = new Tex(16, 16); Globe.Blob(8, 8, 7.5, 7.5, 0xe04ac0, true); Globe.Blob(8, 8, 4, 4, 0xffe0ff, true);
        Orb = new Tex(16, 16); Orb.Blob(8, 8, 7.5, 7.5, 0xffa020, true); Orb.Blob(8, 8, 4, 4, 0xfff4c0, true);
        Tank = new Tex(32, 40); Tank.Box(6, 6, 20, 34, 0xa83426, false);
        for (int x = 6; x < 26; x++) for (int y = 6; y < 40; y++) { double a = (x - 13) / 13.0; Tank.Set(x, y, y > 18 && y < 26 ? 0xe8c040 : 0xa83426, 1.15 - a * a * 1.1, false); }
        Tank.Blob(16, 6, 10, 4, 0xc04a38, false); Tank.Limb(16, 5, 16, 1, 2, 2, 0x9aa4a8, false); Tank.Box(14, 20, 4, 4, 0x201008, false);
        Boom = new Tex(48, 48);
        for (int y = 0; y < 48; y++) for (int x = 0; x < 48; x++)
        {
            double dx = x - 23.5, dy = y - 23.5, a = Math.Atan2(dy, dx), d = Math.Sqrt(dx * dx + dy * dy) / (17 + 6 * H(Math.Floor(a * 3), 5));
            if (d < 1) Boom.Set(x, y, d < .35 ? 0xfff8d0 : d < .65 ? 0xffc040 : 0xe8601c, .8 + .4 * H(x, y), true);
        }
    }
}

// ======================================================================
//  SOUND.  All effects and music are synthesised; a small mixer plays them.
// ======================================================================
static class Snd
{
    [StructLayout(LayoutKind.Sequential)]
    struct Fmt { public ushort tag, ch; public uint rate, avg; public ushort align, bits, extra; }
    [StructLayout(LayoutKind.Sequential)]
    struct Hdr { public IntPtr data; public uint len, rec; public IntPtr user; public uint flags, loops; public IntPtr next, res; }
    [DllImport("winmm.dll")] static extern int waveOutOpen(out IntPtr h, IntPtr dev, ref Fmt f, IntPtr cb, IntPtr inst, uint fl);
    [DllImport("winmm.dll")] static extern int waveOutPrepareHeader(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutUnprepareHeader(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutWrite(IntPtr h, IntPtr hdr, int size);
    [DllImport("winmm.dll")] static extern int waveOutReset(IntPtr h);
    [DllImport("winmm.dll")] static extern int waveOutClose(IntPtr h);

    const int RATE = 22050, BUF = 1024, NB = 4;
    public static bool On = true, Music = true;
    public static double Heat;                       // 0 calm, 1 fighting
    class Voice { public float[] s; public int p; public float v; }
    static readonly List<Voice> voices = new List<Voice>();
    static readonly Dictionary<string, float[]> fx = new Dictionary<string, float[]>();
    static float[] calm, beat;
    static volatile bool run; static Thread th;
    static readonly Random R = new Random(4);

    static float[] Make(double sec, Func<double, double> f)
    {
        float[] s = new float[(int)(sec * RATE)];
        for (int i = 0; i < s.Length; i++)
        {
            double v = f(i / (double)RATE) * Math.Min(1, (s.Length - i) / 200.0);
            s[i] = (float)Math.Max(-1, Math.Min(1, v));
        }
        return s;
    }
    static double No() { return R.NextDouble() * 2 - 1; }
    static double Sq(double p) { return Art.Fr(p) < .5 ? 1 : -1; }

    public static void Build()
    {
        const double A = 6.283185307; double p = 0, lp = 0;
        fx["rivet"] = Make(.22, delegate(double t) { return (No() * Math.Exp(-t * 55) + Math.Sin(A * (260 * t - 380 * t * t)) * Math.Exp(-t * 22)) * .55; });
        lp = 0; fx["scatter"] = Make(.6, delegate(double t) { lp += (No() - lp) * (.5 * Math.Exp(-t * 7) + .04); return (lp * 1.9 * Math.Exp(-t * 7) + Math.Sin(A * (90 * t - 50 * t * t)) * Math.Exp(-t * 11) * .7) * .85; });
        fx["arc"] = Make(.13, delegate(double t) { return (Sq(t * (900 + 500 * Math.Sin(t * 260))) * .3 + No() * .3) * .5; });
        fx["swing"] = Make(.2, delegate(double t) { lp += (No() - lp) * .25; return lp * Math.Sin(t / .2 * 3.14) * .7; });
        fx["clang"] = Make(.35, delegate(double t) { return (Math.Sin(A * 523 * t) + Math.Sin(A * 787 * t) + Math.Sin(A * 1190 * t)) * .16 * Math.Exp(-t * 14); });
        fx["hurt"] = Make(.3, delegate(double t) { p += (210 - 260 * t) / RATE; return (Art.Fr(p) - .5) * .8 * Math.Exp(-t * 7); });
        p = 0; fx["wake0"] = Make(.6, delegate(double t) { p += (120 + 60 * Math.Sin(t * 40) - 70 * t) / RATE; return Math.Tanh((Art.Fr(p) - .5) * 3) * .45 * Math.Sin(Math.Min(1, t / .6) * 3.14); });
        p = 0; fx["wake1"] = Make(.8, delegate(double t) { p += (620 + 180 * Math.Sin(t * 21) + 240 * t) / RATE; return Math.Sin(A * p) * .3 * Math.Sin(t / .8 * 3.14); });
        p = 0; fx["wake2"] = Make(.8, delegate(double t) { p += (62 + 14 * Math.Sin(t * 55)) / RATE; return Math.Tanh((Art.Fr(p) - .5) * 5 + No() * .4) * .55 * Math.Sin(t / .8 * 3.14); });
        p = 0; fx["wake3"] = Make(2.2, delegate(double t) { p += (48 + 22 * Math.Sin(t * 9) + 30 * t) / RATE; return Math.Tanh((Art.Fr(p) + Art.Fr(p * 1.51) - 1) * 3 + No() * .3) * .75 * Math.Sin(t / 2.2 * 3.14); });
        p = 0; fx["die"] = Make(.6, delegate(double t) { p += (260 * Math.Exp(-t * 4) + 40) / RATE; return ((Art.Fr(p) - .5) + No() * .25) * Math.Exp(-t * 5) * .8; });
        fx["spit"] = Make(.3, delegate(double t) { return Math.Sin(A * (700 * t - 900 * t * t)) * Math.Exp(-t * 9) * .4; });
        lp = 0; fx["boom"] = Make(1.1, delegate(double t) { lp += (No() - lp) * (.35 * Math.Exp(-t * 3.5) + .02); return Math.Tanh(lp * 3.2 * Math.Exp(-t * 3) + Math.Sin(A * (60 * t - 18 * t * t)) * Math.Exp(-t * 4)) * .95; });
        lp = 0; fx["door"] = Make(.7, delegate(double t) { lp += (No() - lp) * .06; return (lp * 1.6 + Math.Sin(A * 46 * t) * .3) * Math.Sin(t / .7 * 3.14) * .8; });
        fx["item"] = Make(.22, delegate(double t) { return Math.Sin(A * (t < .08 ? 620 : 930) * t) * Math.Exp(-t * 9) * .4; });
        fx["key"] = Make(.6, delegate(double t) { return Math.Sin(A * (t < .12 ? 440 : t < .24 ? 554 : 740) * t) * Math.Exp(-(t % .12) * 5) * .4 * (1 - t / .6); });
        fx["no"] = Make(.25, delegate(double t) { return Sq(t * 110) * .22 * Math.Exp(-t * 6); });
        fx["tick"] = Make(.05, delegate(double t) { return Math.Sin(A * 500 * t) * Math.Exp(-t * 70) * .5; });
        lp = 0; fx["step"] = Make(.12, delegate(double t) { lp += (No() - lp) * .2; return lp * Math.Exp(-t * 28) * .5; });

        // music: sixteen beats at 112 bpm that loop, in two layers
        double q = 60 / 112.0 / 2, len = q * 32;
        double[] f0 = { 41, 41, 82, 41, 41, 49, 41, 61.5, 41, 41, 82, 41, 36.7, 36.7, 43.6, 38.9 };
        calm = Make(len, delegate(double t)
        {
            double w = A / len, v = Math.Sin(w * Math.Round(41 * len) * t) * .16 + Math.Sin(w * Math.Round(61.7 * len) * t + Math.Sin(w * 2 * t) * 2) * .09
                + Math.Sin(w * Math.Round(123 * len) * t + Math.Sin(w * 3 * t) * 3) * .04 * (1 + Math.Sin(w * t));
            double d = t % (q * 8); return v + Math.Sin(A * 1240 * d) * Math.Exp(-d * 5) * .035;      // sonar ping
        });
        double ph = 0, low = 0;
        beat = Make(len, delegate(double t)
        {
            int n = (int)(t / q); double d = t - n * q, fr = f0[(n / 1) % 16];
            ph += fr / RATE; double saw = Math.Tanh(((Art.Fr(ph) - .5) + (Art.Fr(ph * 1.007) - .5)) * 2.4);
            low += (saw - low) * (.08 + .3 * Math.Exp(-d * 14));
            double v = low * .34 * Math.Exp(-d * 3), k = t % (q * 2);
            v += Math.Sin(A * (48 * k + 6 * (1 - Math.Exp(-k * 30)))) * Math.Exp(-k * 12) * .55;
            double s = (t + q * 2) % (q * 4); v += No() * Math.Exp(-s * 20) * .2;
            return v + No() * Math.Exp(-d * 90) * .07;
        });
    }
    public static void Play(string n, double vol)
    {
        float[] s;
        if (!On || vol < .02 || !run || !fx.TryGetValue(n, out s)) return;
        lock (voices) { if (voices.Count > 15) voices.RemoveAt(0); voices.Add(new Voice { s = s, v = (float)Math.Min(1, vol) }); }
    }
    static void Mix(short[] o, ref int mp, ref double heat)
    {
        lock (voices)
        {
            for (int i = 0; i < o.Length; i++)
            {
                double v = 0; heat += (Heat - heat) * .00004;
                if (On && Music) { v = calm[mp] + beat[mp] * heat * .8; if (++mp >= calm.Length) mp = 0; }
                for (int k = voices.Count - 1; k >= 0; k--)
                {
                    Voice c = voices[k]; v += c.s[c.p] * c.v * .8;
                    if (++c.p >= c.s.Length) voices.RemoveAt(k);
                }
                o[i] = (short)(Math.Tanh(v) * 30000);
            }
        }
    }
    public static void Start()
    {
        Build(); run = true;
        th = new Thread(Loop); th.IsBackground = true; th.Priority = ThreadPriority.AboveNormal; th.Start();
    }
    static void Loop()
    {
        IntPtr h = IntPtr.Zero;
        try
        {
            Fmt f = new Fmt { tag = 1, ch = 1, rate = RATE, avg = RATE * 2, align = 2, bits = 16 };
            if (waveOutOpen(out h, new IntPtr(-1), ref f, IntPtr.Zero, IntPtr.Zero, 0) != 0) { run = false; return; }
            int size = Marshal.SizeOf(typeof(Hdr)), fo = (int)Marshal.OffsetOf(typeof(Hdr), "flags");
            IntPtr[] hd = new IntPtr[NB]; IntPtr[] dt = new IntPtr[NB];
            short[] o = new short[BUF]; int mp = 0; double heat = 0;
            for (int i = 0; i < NB; i++)
            {
                dt[i] = Marshal.AllocHGlobal(BUF * 2); hd[i] = Marshal.AllocHGlobal(size);
                Marshal.StructureToPtr(new Hdr { data = dt[i], len = BUF * 2 }, hd[i], false);
                waveOutPrepareHeader(h, hd[i], size);
                Marshal.WriteInt32(hd[i], fo, Marshal.ReadInt32(hd[i], fo) | 1);           // ready to fill
            }
            while (run)
            {
                bool any = false;
                for (int i = 0; i < NB; i++)
                {
                    int fl = Marshal.ReadInt32(hd[i], fo);
                    if ((fl & 1) == 0) continue;
                    Mix(o, ref mp, ref heat); Marshal.Copy(o, 0, dt[i], BUF);
                    Marshal.WriteInt32(hd[i], fo, fl & ~1); waveOutWrite(h, hd[i], size); any = true;
                }
                if (!any) Thread.Sleep(5);
            }
            waveOutReset(h);
            for (int i = 0; i < NB; i++) { waveOutUnprepareHeader(h, hd[i], size); Marshal.FreeHGlobal(hd[i]); Marshal.FreeHGlobal(dt[i]); }
            waveOutClose(h);
        }
        catch (TypeLoadException) { run = false; }
    }
    public static void Stop() { run = false; if (th != null) th.Join(500); }
}

// ======================================================================
//  THE GAME
// ======================================================================
class Mob
{
    public int Kind, State;                          // 0 asleep, 1 hunting, 2 attacking, 3 dead, 4 charging
    public double X, Y, Hp, T, Cool, Hurt, Anim, DX, DY, Side = 1;
}
class Shot { public double X, Y, Z, DX, DY, Dmg, T; public bool Big; }
class Item { public char C; public double X, Y; public bool Gone; }
class Tank { public double X, Y, Hp = 20, Fuse = -1; }
class Bit { public double X, Y, Z, DX, DY, DZ, T; public int C; }
class Blast { public double X, Y, T, S; }

static partial class Game
{
    [StructLayout(LayoutKind.Sequential)] struct PT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct RC { public int L, T, R, B; }
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out int m);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, int m);
    [DllImport("kernel32.dll")] static extern uint GetConsoleOutputCP();
    [DllImport("kernel32.dll")] static extern bool SetConsoleOutputCP(uint cp);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out PT p);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RC r);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);

    static readonly Random Rnd = new Random();
    static double Rn(double a) { return (Rnd.NextDouble() * 2 - 1) * a; }
    static double Cl(double v) { return v < 0 ? 0 : v > 1 ? 1 : v; }
    static double Hyp(double a, double b) { return Math.Sqrt(a * a + b * b); }

    // ---------- world ----------
    static int Lv, MW, MH, Skill = 1;
    static char[,] M; static double[,] Open, Lit; static bool[,] Seen, Opening; static int[,] Flow;
    static List<Mob> Mobs = new List<Mob>(); static List<Shot> Shots = new List<Shot>(); static List<Item> Items = new List<Item>();
    static List<Tank> Tanks = new List<Tank>(); static List<Bit> Bits = new List<Bit>(); static List<Blast> Blasts = new List<Blast>();
    static double X, Y, A, VX, VY, Hp, Suit, Clock, LevelT, Now;
    static int[] Ammo = new int[4]; static bool[] Have = new bool[4]; static bool KeyA, KeyB;
    static int Gun, NextGun = -1; static double GunT, Swap, Kick, Flash, Pain, Glad, Quake, Bob, FlowT, DeadT, StepT;
    static int Kills, Secrets, AllSecrets, AllItems, Got; static bool ArcOn; static Mob Boss; static bool BossUp;
    static string Msg = ""; static double MsgT;
    static readonly double[] MHp = { 32, 46, 150, 1500 }, MSpd = { 2.5, 1.7, 1.6, 1.15 }, MRad = { .3, .32, .42, .85 }, MSize = { .85, .8, 1.0, 1.75 }, MWide = { 1, 1, 1.25, 1 };
    static readonly int[] Blood = { 0x7cffc0, 0xe070ff, 0xffa040, 0x40e0e0 };
    static readonly string[] GName = { "WRENCH", "RIVET GUN", "SCATTERGUN", "ARC COIL" }, AName = { "", "RIVETS", "SHELLS", "CELLS" };
    static readonly int[] AMax = { 0, 200, 60, 300 };

    static void Say(string s) { Msg = s; MsgT = 2.6; }
    static void NewGame() { Hp = 100; Suit = 0; Ammo = new int[] { 0, 50, 0, 0 }; Have = new bool[] { true, true, false, false }; Gun = 1; }
    static void Load(int n)
    {
        Lv = n; string[] g = Maps.Grid[n]; MH = g.Length; MW = g[0].Length;
        M = new char[MW, MH]; Open = new double[MW, MH]; Lit = new double[MW, MH]; Seen = new bool[MW, MH]; Opening = new bool[MW, MH]; Flow = new int[MW, MH];
        Mobs.Clear(); Shots.Clear(); Items.Clear(); Tanks.Clear(); Bits.Clear(); Blasts.Clear(); Boss = null; BossUp = false;
        KeyA = KeyB = false; Kills = Secrets = AllSecrets = AllItems = Got = 0; LevelT = 0; NextGun = -1; Swap = 0; GunT = 0; VX = VY = 0; Pain = Glad = Quake = Flash = Kick = 0; DeadT = 0;
        List<int[]> lamps = new List<int[]>();
        for (int y = 0; y < MH; y++) for (int x = 0; x < MW; x++)
        {
            char c = g[y][x]; double cx = x + .5, cy = y + .5; char near = '.';
            if (x > 0 && g[y][x - 1] == '~' || x < MW - 1 && g[y][x + 1] == '~') near = '~';
            if (IsWall(c)) { M[x, y] = c; if (c == 'S') AllSecrets++; continue; }
            M[x, y] = c == '~' ? '~' : near == '~' && c != '.' && c != 'l' ? '~' : '.';
            int k = "AFCW".IndexOf(c);
            if (c == 'P') { X = cx; Y = cy; }
            else if (c == 'l') lamps.Add(new int[] { x, y });
            else if (k >= 0) { Mob m = new Mob { Kind = k, X = cx, Y = cy, Hp = MHp[k], Anim = Rnd.NextDouble() * 9 }; if (k == 3) { Boss = m; } Mobs.Add(m); }
            else if (c == 'T') Tanks.Add(new Tank { X = cx, Y = cy });
            else if ("+arsc34kj".IndexOf(c) >= 0) { Items.Add(new Item { C = c, X = cx, Y = cy }); AllItems++; }
        }
        for (int y = 0; y < MH; y++) for (int x = 0; x < MW; x++)
        {
            if (IsWall(M[x, y])) continue;
            foreach (int[] l in lamps)
            {
                double d = (l[0] - x) * (l[0] - x) + (l[1] - y) * (l[1] - y);
                if (d < 50 && Sight(x + .5, y + .5, l[0] + .5, l[1] + .5)) Lit[x, y] += 1.0 / (1 + d * .22);
            }
            if (M[x, y] == '~') Lit[x, y] += .1;
        }
        double[,] w = (double[,])Lit.Clone();                 // walls borrow light from the floor beside them
        for (int y = 0; y < MH; y++) for (int x = 0; x < MW; x++) if (IsWall(M[x, y]))
            for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++)
                if (x + i >= 0 && y + j >= 0 && x + i < MW && y + j < MH) w[x, y] = Math.Max(w[x, y], Lit[x + i, y + j] * .9);
        Lit = w;
        A = 0; double best = -1;                               // face the longest view
        for (int i = 0; i < 4; i++)
        {
            double a = i * Math.PI / 2, d = 0; while (!Solid(X + Math.Cos(a) * d, Y + Math.Sin(a) * d) && d < 30) d += .5;
            if (d > best) { best = d; A = a; }
        }
        FlowT = 0;
    }
    static bool IsWall(char c) { return "#%&ODKJSX".IndexOf(c) >= 0; }
    static bool Solid(double x, double y)
    {
        int i = (int)x, j = (int)y; if (x < 0 || y < 0 || i >= MW || j >= MH) return true;
        return IsWall(M[i, j]) && Open[i, j] < .75;
    }
    static bool Sight(double x0, double y0, double x1, double y1)
    {
        double d = Hyp(x1 - x0, y1 - y0); int n = (int)(d * 8) + 1;
        for (int i = 1; i < n; i++) if (Solid(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n)) return false;
        return true;
    }
    static bool Fits(double x, double y, double r)
    {
        if (Solid(x - r, y - r) || Solid(x + r, y - r) || Solid(x - r, y + r) || Solid(x + r, y + r)) return false;
        foreach (Tank t in Tanks) if (Math.Abs(t.X - x) < r + .22 && Math.Abs(t.Y - y) < r + .22) return false;
        return true;
    }
    static bool Slide(ref double x, ref double y, double dx, double dy, double r)
    {
        bool a = true;
        int n = 1 + (int)(Hyp(dx, dy) / .2); dx /= n; dy /= n;
        for (int i = 0; i < n; i++) { if (Fits(x + dx, y, r)) x += dx; else a = false; if (Fits(x, y + dy, r)) y += dy; else a = false; }
        return a;
    }
    static void Paths()                                       // how far every tile is from the player
    {
        for (int y = 0; y < MH; y++) for (int x = 0; x < MW; x++) Flow[x, y] = 9999;
        Queue<int> q = new Queue<int>(); int px = (int)X, py = (int)Y; Flow[px, py] = 0; q.Enqueue(py * MW + px);
        while (q.Count > 0)
        {
            int c = q.Dequeue(), x = c % MW, y = c / MW, d = Flow[x, y] + 1;
            for (int k = 0; k < 4; k++)
            {
                int nx = x + (k == 0 ? 1 : k == 1 ? -1 : 0), ny = y + (k == 2 ? 1 : k == 3 ? -1 : 0);
                if (nx < 0 || ny < 0 || nx >= MW || ny >= MH || Flow[nx, ny] <= d) continue;
                char m = M[nx, ny]; if (IsWall(m) && Open[nx, ny] < .75 && m != 'D') continue;
                Flow[nx, ny] = d; q.Enqueue(ny * MW + nx);
            }
        }
    }
    static double Near(double x, double y) { return 1.0 / (1 + Hyp(x - X, y - Y) * .22); }
    static void Spray(double x, double y, double z, int c, int n, double f)
    {
        for (int i = 0; i < n && Bits.Count < 260; i++)
            Bits.Add(new Bit { X = x, Y = y, Z = z, DX = Rn(f), DY = Rn(f), DZ = Rnd.NextDouble() * f, C = c, T = .5 + Rnd.NextDouble() * .5 });
    }

    // ---------- fighting ----------
    static void HurtMob(Mob m, double d)
    {
        if (m.State == 3) return;
        m.Hp -= d; m.Hurt = .12; Spray(m.X, m.Y, m.Kind == 1 ? .55 : .45, Blood[m.Kind], 3 + (int)(d / 6), 1.6);
        if (m.State == 0) Wake(m);
        if (m.Hp <= 0)
        {
            m.State = 3; m.T = 0; Kills++; Snd.Play("die", Near(m.X, m.Y) * 1.2); Spray(m.X, m.Y, .5, Blood[m.Kind], 22, 2.6);
            char c = m.Kind == 0 ? 'r' : m.Kind == 1 ? (Have[3] ? 'c' : 'r') : 's';
            if (m.Kind < 3 && Rnd.NextDouble() < .45) Items.Add(new Item { C = c, X = m.X, Y = m.Y });
            if (m.Kind == 3)
            {
                Say("THE WARDEN IS DEAD. THE HATCH IS OPEN."); Quake = 1.2; Snd.Play("boom", 1); Snd.Play("wake3", 1);
                foreach (Mob o in Mobs) if (o.State != 3) { o.Hp = 0; o.State = 3; o.T = 0; Kills++; }
                Shots.Clear();
            }
        }
        else if (m.Kind < 2 && Rnd.NextDouble() < d / 40 && m.State != 2) m.Cool = Math.Max(m.Cool, .35);
    }
    static void Wake(Mob m)
    {
        if (m.State != 0) return;
        m.State = 1; m.Cool = .5 + Rnd.NextDouble() * .6; Snd.Play("wake" + m.Kind, m.Kind == 3 ? 1 : Near(m.X, m.Y) * 1.3);
        if (m.Kind == 3) { BossUp = true; Quake = 1; Say("THE WARDEN WAKES"); }
    }
    static void HurtMe(double d, double fx, double fy)
    {
        if (Page != 5 || Hp <= 0) return;
        d *= Skill == 0 ? .5 : Skill == 1 ? 1 : 1.5;
        double s = Math.Min(Suit, d * .5); Suit -= s; Hp -= d - s; Pain = Math.Min(1, Pain + .25 + d / 50); Quake = Math.Max(Quake, .25); Snd.Play("hurt", .9);
        double l = Hyp(X - fx, Y - fy) + .01; VX += (X - fx) / l * 1.6; VY += (Y - fy) / l * 1.6;
        if (Hp <= 0) { Hp = 0; DeadT = 0; Page = 7; Snd.Play("die", 1); Snd.Play("boom", .6); }
    }
    static void Explode(double x, double y, double r, double dmg)
    {
        Blasts.Add(new Blast { X = x, Y = y, S = r * .55 }); Snd.Play("boom", Near(x, y) * 1.7); Quake = Math.Max(Quake, 1.4 * Near(x, y)); Spray(x, y, .4, 0xffb040, 26, 4);
        foreach (Mob m in Mobs.ToArray()) { double d = Hyp(m.X - x, m.Y - y); if (d < r && m.State != 3 && Sight(x, y, m.X, m.Y)) HurtMob(m, dmg * (1 - d / r * .7)); }
        foreach (Tank t in Tanks) { double d = Hyp(t.X - x, t.Y - y); if (d < r && d > .01 && t.Fuse < 0) t.Fuse = .12 + d * .08; }
        double p = Hyp(X - x, Y - y); if (p < r && Sight(x, y, X, Y)) HurtMe(dmg * .45 * (1 - p / r), x, y);
    }
    static double WallDist(double a, double max)
    {
        double c = Math.Cos(a), s = Math.Sin(a), d = 0; while (d < max && !Solid(X + c * d, Y + s * d)) d += .03; return d;
    }
    static void Ray(double a, double range, double dmg, bool spark)
    {
        double c = Math.Cos(a), s = Math.Sin(a), best = WallDist(a, range); Mob hm = null; Tank ht = null; bool wall = best < range;
        foreach (Mob m in Mobs)
        {
            if (m.State == 3) continue; double rx = m.X - X, ry = m.Y - Y, d = rx * c + ry * s, o = Math.Abs(-rx * s + ry * c);
            if (d > .05 && d - MRad[m.Kind] * .5 < best && o < MRad[m.Kind] + .06) { best = d; hm = m; ht = null; }
        }
        foreach (Tank t in Tanks)
        {
            double rx = t.X - X, ry = t.Y - Y, d = rx * c + ry * s, o = Math.Abs(-rx * s + ry * c);
            if (d > .05 && d < best && o < .28) { best = d; ht = t; hm = null; }
        }
        if (hm != null) HurtMob(hm, dmg);
        else if (ht != null) { ht.Hp -= dmg; Spray(ht.X, ht.Y, .4, 0xffd080, 4, 1.5); if (ht.Hp <= 0 && ht.Fuse < 0) ht.Fuse = .05; }
        else if (wall && spark) Spray(X + c * (best - .08), Y + s * (best - .08), .5 + Rn(.08), 0xffd890, 4, 1.1);
        if (range < 2 && (hm != null || ht != null || wall)) Snd.Play("clang", .7);
    }
    static void Noise() { foreach (Mob m in Mobs) if (m.State == 0 && Flow[(int)m.X, (int)m.Y] < 11) Wake(m); }
    static void Fire()
    {
        if (GunT > 0 || Swap > 0) return;
        if (Gun > 0 && Ammo[Gun] <= 0) { Snd.Play("no", .8); GunT = .3; for (int i = 3; i >= 0; i--) if (Have[i] && (i == 0 || Ammo[i] > 0)) { NextGun = i; Swap = .4; break; } return; }
        if (Gun == 0) { GunT = .42; Kick = 1; Snd.Play("swing", .8); Ray(A, 1.35, 26, true); return; }
        Ammo[Gun]--; Flash = 1; Noise();
        if (Gun == 1) { GunT = .2; Kick = .7; Snd.Play("rivet", .8); Ray(A + Rn(.012), 40, 12, true); }
        else if (Gun == 2) { GunT = .85; Kick = 1.6; Quake = Math.Max(Quake, .3); Snd.Play("scatter", 1); for (int i = 0; i < 9; i++) Ray(A + Rn(.11), 24, 10, i % 2 == 0); }
        else { GunT = .07; Kick = .35; ArcOn = true; Snd.Play("arc", .6); Ray(A + Rn(.02), 14, 9, true); }
    }
    static void Use()
    {
        for (double d = .3; d < 1.5; d += .1)
        {
            int i = (int)(X + Math.Cos(A) * d), j = (int)(Y + Math.Sin(A) * d); if (i < 0 || j < 0 || i >= MW || j >= MH) return; char c = M[i, j];
            if (!IsWall(c) || Opening[i, j]) continue;
            if (c == 'K' && !KeyA) { Say("NEEDS THE AMBER VALVE"); Snd.Play("no", 1); }
            else if (c == 'J' && !KeyB) { Say("NEEDS THE BLUE VALVE"); Snd.Play("no", 1); }
            else if (c == 'X')
            {
                if (Boss != null && Boss.State != 3) { Say("THE HATCH WILL NOT MOVE WHILE IT LIVES"); Snd.Play("no", 1); }
                else { Snd.Play("door", 1); Snd.Play("key", .8); Page = Lv == Maps.Grid.Length - 1 ? 9 : 8; PageT = Now; }
            }
            else if (c == 'D' || c == 'K' || c == 'J' || c == 'S')
            {
                Opening[i, j] = true; Snd.Play("door", 1); if (c == 'S') { Secrets++; Say("SECRET FOUND"); Snd.Play("key", .8); }
            }
            return;
        }
    }
    static bool Take(char c)
    {
        if (c == '+') { if (Hp >= 100) return false; Hp = Math.Min(100, Hp + 25); Say("MEDICAL KIT"); }
        else if (c == 'a') { if (Suit >= 100) return false; Suit = Math.Min(100, Suit + 50); Say("SUIT PLATING"); }
        else if (c == 'k') { KeyA = true; Say("AMBER VALVE"); Snd.Play("key", 1); }
        else if (c == 'j') { KeyB = true; Say("BLUE VALVE"); Snd.Play("key", 1); }
        else if (c == '3' || c == '4')
        {
            int g = c - '1'; bool had = Have[g]; Have[g] = true; Ammo[g] = Math.Min(AMax[g], Ammo[g] + (g == 2 ? 10 : 70)); Say(GName[g] + "!"); Snd.Play("key", 1);
            if (!had) { NextGun = g; Swap = .4; }
        }
        else
        {
            int g = c == 'r' ? 1 : c == 's' ? 2 : 3; if (Ammo[g] >= AMax[g]) return false;
            Ammo[g] = Math.Min(AMax[g], Ammo[g] + (g == 1 ? 24 : g == 2 ? 8 : 45)); Say(AName[g]);
        }
        Snd.Play("item", .8); Glad = 1; return true;
    }

    // ---------- monsters ----------
    static void Think(Mob m, double dt)
    {
        int k = m.Kind; m.Hurt -= dt; m.T += dt;
        if (m.State == 3) return;
        double dx = X - m.X, dy = Y - m.Y, d = Hyp(dx, dy) + 1e-6; bool see = d < 18 && Sight(m.X, m.Y, X, Y);
        if (m.State == 0) { m.Anim += dt; if (see && d < (k == 3 ? 9 : 10)) Wake(m); return; }
        m.Cool -= dt; double sp = MSpd[k] * (Skill == 0 ? .85 : Skill == 2 ? 1.2 : 1), r = MRad[k] * .8, reach = MRad[k] + .85;
        if (m.State == 2)
        {
            if (m.T < (k == 3 ? .55 : .38)) return;
            m.State = 1; m.T = 0; Snd.Play(k == 1 || k == 3 ? "spit" : "swing", Near(m.X, m.Y) * 1.3);
            if (k == 0 || k == 2) { if (d < reach + .2) HurtMe(k == 0 ? 10 : 22, m.X, m.Y); m.Cool = k == 0 ? .6 : 1; }
            else if (k == 1) { Throw(m, 0, false); m.Cool = 1.5 + Rnd.NextDouble(); }
            else
            {
                bool rage = m.Hp < 750; int n = rage ? 4 : 2; for (int i = -n; i <= n; i++) Throw(m, i * .17, true); m.Cool = rage ? 1.2 : 1.9;
                if (d < 1.9) HurtMe(20, m.X, m.Y);
                int alive = 0; foreach (Mob o in Mobs) if (o.State != 3) alive++;
                if (alive < (rage ? 5 : 3) && Rnd.NextDouble() < .5)
                    for (int t = 0; t < 12; t++)
                    {
                        double a = Rnd.NextDouble() * 6.283, nx = m.X + Math.Cos(a) * 2, ny = m.Y + Math.Sin(a) * 2; if (!Fits(nx, ny, .35)) continue;
                        Mob b = new Mob { Kind = Rnd.Next(2), X = nx, Y = ny }; b.Hp = MHp[b.Kind]; b.State = 1; b.Cool = 1; Spray(nx, ny, .5, 0x58e0d0, 20, 2); NewMobs.Add(b); break;
                    }
            }
            return;
        }
        if (m.State == 4)
        {
            m.Anim += dt * 3; bool ok = Slide(ref m.X, ref m.Y, m.DX * 5.2 * dt, m.DY * 5.2 * dt, r);
            if (d < reach) { HurtMe(24, m.X, m.Y); m.State = 1; m.Cool = 1.2; } else if (!ok || m.T > 1) { m.State = 1; m.Cool = 1.4; }
            return;
        }
        if (m.Cool <= 0 && see)
        {
            if ((k == 0 || k == 2) && d < reach) { m.State = 2; m.T = 0; return; }
            if (k == 1 && d < 11 || k == 3 && d < 16) { m.State = 2; m.T = 0; return; }
            if (k == 2 && d > 2.5 && d < 7) { m.State = 4; m.T = 0; m.DX = dx / d; m.DY = dy / d; Snd.Play("wake2", Near(m.X, m.Y)); return; }
        }
        if (k < 2 && m.Cool > .3 && m.Hurt > 0) return;
        double gx = 0, gy = 0;
        if (see)
        {
            gx = dx / d; gy = dy / d;
            if (k == 1) { double w = d < 3 ? -1 : d > 5 ? 1 : 0; if (Rnd.NextDouble() < dt * .5) m.Side = -m.Side; double sx = -gy * m.Side, sy = gx * m.Side; gx = gx * w + sx * .8; gy = gy * w + sy * .8; }
            else if (d < MRad[k] + .55) gx = gy = 0;
        }
        else
        {
            int i = (int)m.X, j = (int)m.Y, bi = i, bj = j, b = Flow[i, j];
            for (int q = 0; q < 4; q++) { int nx = i + (q == 0 ? 1 : q == 1 ? -1 : 0), ny = j + (q == 2 ? 1 : q == 3 ? -1 : 0); if (nx >= 0 && ny >= 0 && nx < MW && ny < MH && Flow[nx, ny] < b) { b = Flow[nx, ny]; bi = nx; bj = ny; } }
            if (b > 40) return;
            if (M[bi, bj] == 'D' && !Opening[bi, bj]) { Opening[bi, bj] = true; Snd.Play("door", Near(bi, bj)); }
            gx = bi + .5 - m.X; gy = bj + .5 - m.Y; double l = Hyp(gx, gy) + 1e-6; gx /= l; gy /= l;
        }
        foreach (Mob o in Mobs)
        {
            if (o == m || o.State == 3) continue; double ex = m.X - o.X, ey = m.Y - o.Y, e = Hyp(ex, ey) + 1e-6, w = MRad[k] + MRad[o.Kind];
            if (e < w) { gx += ex / e * 1.2; gy += ey / e * 1.2; }
        }
        if (!Slide(ref m.X, ref m.Y, gx * sp * dt, gy * sp * dt, r) && k == 1) m.Side = -m.Side;
        m.Anim += dt * sp * 1.7;
    }
    static readonly List<Mob> NewMobs = new List<Mob>();
    static void Throw(Mob m, double off, bool big)
    {
        double a = Math.Atan2(Y - m.Y, X - m.X) + off, v = big ? 5.2 : 4.6;
        Shots.Add(new Shot { X = m.X + Math.Cos(a) * .4, Y = m.Y + Math.Sin(a) * .4, Z = .5, DX = Math.Cos(a) * v, DY = Math.Sin(a) * v, Dmg = big ? 13 : 11, Big = big });
    }

    static void Tick(double dt)
    {
        LevelT += dt; MsgT -= dt;
        double f = 0, s = 0, t = 0; bool run = Held(0x10);
        if (Held('W') || Held(0x26)) f++; if (Held('S') || Held(0x28)) f--; if (Held('D')) s++; if (Held('A')) s--;
        if (Held(0x27)) t++; if (Held(0x25)) t--;
        A += t * dt * 2.5 + MouseDX * .0011 * Sens; MouseDX = 0;
        double l = Hyp(f, s); if (l > 0) { f /= l; s /= l; }
        double sp = run ? 5.2 : 3.4, tx = (Math.Cos(A) * f - Math.Sin(A) * s) * sp, ty = (Math.Sin(A) * f + Math.Cos(A) * s) * sp, k = Math.Min(1, dt * 11);
        VX += (tx - VX) * k; VY += (ty - VY) * k; Slide(ref X, ref Y, VX * dt, VY * dt, .22);
        double v = Hyp(VX, VY); Bob += v * dt * 2.1; StepT += v * dt; if (StepT > 1.5) { StepT = 0; Snd.Play("step", M[(int)X, (int)Y] == '~' ? 1 : .45); }
        GunT -= dt; Kick *= Math.Exp(-dt * 11); Flash *= Math.Exp(-dt * 16); Pain *= Math.Exp(-dt * 2.6); Glad *= Math.Exp(-dt * 5); Quake *= Math.Exp(-dt * 5); if (GunT <= 0) ArcOn = false;
        if (Swap > 0) { double o = Swap; Swap -= dt; if (o > .2 && Swap <= .2 && NextGun >= 0) { Gun = NextGun; NextGun = -1; } }
        if (Held(0x20) || Held(1)) Fire();
        FlowT -= dt; if (FlowT <= 0) { Paths(); FlowT = .2; }
        for (int y = 0; y < MH; y++) for (int x = 0; x < MW; x++) if (Opening[x, y] && Open[x, y] < 1) Open[x, y] = Math.Min(1, Open[x, y] + dt * 1.7);
        double heat = 0;
        foreach (Mob m in Mobs) { Think(m, dt); if (m.State != 3 && m.State != 0) heat = 1; }
        if (NewMobs.Count > 0) { Mobs.AddRange(NewMobs); NewMobs.Clear(); }
        Snd.Heat = heat;
        for (int i = Shots.Count - 1; i >= 0; i--)
        {
            Shot b = Shots[i]; b.X += b.DX * dt; b.Y += b.DY * dt; b.T += dt; bool dead = b.T > 6 || Solid(b.X, b.Y);
            if (Hyp(b.X - X, b.Y - Y) < .32) { HurtMe(b.Dmg, b.X - b.DX, b.Y - b.DY); dead = true; if (Page != 5) return; }
            foreach (Tank q in Tanks) if (Hyp(b.X - q.X, b.Y - q.Y) < .3) { dead = true; q.Hp -= b.Dmg; if (q.Hp <= 0 && q.Fuse < 0) q.Fuse = .05; }
            if (dead) { Spray(b.X - b.DX * dt, b.Y - b.DY * dt, .5, b.Big ? 0xffb030 : 0xff70e0, 7, 1.4); Shots.RemoveAt(i); }
        }
        for (int i = Tanks.Count - 1; i >= 0; i--) { Tank q = Tanks[i]; if (q.Fuse < 0) continue; q.Fuse -= dt; if (q.Fuse <= 0) { Tanks.RemoveAt(i); Explode(q.X, q.Y, 2.9, 90); i = Math.Min(i, Tanks.Count); } }
        for (int i = Bits.Count - 1; i >= 0; i--) { Bit b = Bits[i]; b.T -= dt; b.DZ -= 3.4 * dt; b.X += b.DX * dt; b.Y += b.DY * dt; b.Z += b.DZ * dt; if (b.Z < .02) { b.Z = .02; b.DX = b.DY = b.DZ = 0; } if (b.T < 0) Bits.RemoveAt(i); }
        for (int i = Blasts.Count - 1; i >= 0; i--) { Blasts[i].T += dt * 2.6; if (Blasts[i].T > 1) Blasts.RemoveAt(i); }
        foreach (Item i in Items) if (!i.Gone && Hyp(i.X - X, i.Y - Y) < .55 && Take(i.C)) { i.Gone = true; Got++; }
    }

    // ---------- 3D view ----------
    static int W, HT, VH; static int[] Pix; static double[] ZB;
    const double FOV = .8;
    static int Shade(int c, double l, double dist)
    {
        double fog = Math.Exp(-dist * .085); if (c >> 24 == -2 || (c >> 24 & 255) == 254) { l = 1.1; fog = Math.Exp(-dist * .05); }
        int r = (int)((c >> 16 & 255) * l * fog + 3 * (1 - fog)), g = (int)((c >> 8 & 255) * l * fog + 15 * (1 - fog)), b = (int)((c & 255) * l * fog + 21 * (1 - fog));
        return (r > 255 ? 255 : r) << 16 | (g > 255 ? 255 : g) << 8 | (b > 255 ? 255 : b);
    }
    static int Blend(int a, int b, double t)
    {
        int q = (int)(t * 256); if (q <= 0) return a; if (q > 256) q = 256;
        return (((a >> 16 & 255) * (256 - q) + (b >> 16 & 255) * q) >> 8) << 16 | (((a >> 8 & 255) * (256 - q) + (b >> 8 & 255) * q) >> 8) << 8 | (((a & 255) * (256 - q) + (b & 255) * q) >> 8);
    }
    static double LightAt(double x, double y)
    {
        x -= .5; y -= .5; int i = (int)x, j = (int)y; if (i < 0) i = 0; if (j < 0) j = 0; if (i > MW - 2) i = MW - 2; if (j > MH - 2) j = MH - 2;
        double f = Cl(x - i), g = Cl(y - j);
        double v = (Lit[i, j] * (1 - f) + Lit[i + 1, j] * f) * (1 - g) + (Lit[i, j + 1] * (1 - f) + Lit[i + 1, j + 1] * f) * g;
        double fl = Art.H(i / 5, j / 5) > .72 && Flicker ? .55 + .45 * Math.Sin(Now * 3.1 + i) * Math.Sin(Now * 7.3) : 1;
        return v * fl;
    }
    static double Lamp(double px, double py, double side, double up, double dist)      // headlamp plus room light
    {
        double cone = Math.Exp(-(side * side * 2.2 + up * up * 1.6));
        return .3 + 1.9 * LightAt(px, py) + (1.15 + Flash * 1.6) * cone / (1 + dist * dist * .05);
    }
    static Tex WallTex(char c) { return Art.Wall[c == '%' ? 1 : c == '&' ? 2 : c == 'O' ? 3 : c == 'D' ? 4 : c == 'K' ? 5 : c == 'J' ? 6 : c == 'X' ? 7 : c == 'S' ? SecretTex : 0]; }
    static int SecretTex { get { return Lv == 0 ? 0 : Lv == 2 ? 2 : 0; } }

    static void World()
    {
        double fallen = Page == 7 ? Math.Min(1, DeadT * 1.6) : 0, eye = .5 + Math.Sin(Bob * 1.0) * .018 - fallen * .34;
        double qx = Quake * Math.Sin(Now * 71) * .02, sc = W / (2 * FOV), hor = VH * .5 + Quake * Math.Sin(Now * 53) * VH * .03;
        double an = A + qx, dx = Math.Cos(an), dy = Math.Sin(an), px = X, py = Y;
        Parallel.For(0, W, delegate(int sx)
        {
            double cam = (2 * (sx + .5) / W - 1) * FOV, rx = dx - dy * cam, ry = dy + dx * cam, side = cam / FOV;
            int mx = (int)px, my = (int)py, stx = rx < 0 ? -1 : 1, sty = ry < 0 ? -1 : 1;
            double ddx = Math.Abs(1 / (Math.Abs(rx) < 1e-9 ? 1e-9 : rx)), ddy = Math.Abs(1 / (Math.Abs(ry) < 1e-9 ? 1e-9 : ry));
            double tx = (rx < 0 ? px - mx : mx + 1 - px) * ddx, ty = (ry < 0 ? py - my : my + 1 - py) * ddy;
            double[] hd = new double[8], hu = new double[8], ho = new double[8], hs = new double[8]; char[] hc = new char[8]; int n = 0;
            bool xs = false; double d = 0; Seen[mx, my] = true;
            for (int it = 0; it < 80 && n < 8; it++)
            {
                if (tx < ty) { d = tx; tx += ddx; mx += stx; xs = true; } else { d = ty; ty += ddy; my += sty; xs = false; }
                if (mx < 0 || my < 0 || mx >= MW || my >= MH) { hd[n] = d; hc[n] = '#'; hs[n] = .5; n++; break; }
                Seen[mx, my] = true; char c = M[mx, my]; if (!IsWall(c)) continue;
                double u; bool door = c == 'D' || c == 'K' || c == 'J';
                if (door)
                {   // doors sit halfway into the wall
                    double hd2 = d + (xs ? ddx : ddy) * .5; if (hd2 > Math.Min(tx, ty)) { continue; }
                    if (Open[mx, my] >= 1) continue;
                    u = xs ? py + ry * hd2 : px + rx * hd2; hd[n] = hd2;
                }
                else { if (Open[mx, my] >= 1) continue; u = xs ? py + ry * d : px + rx * d; hd[n] = d; }
                hu[n] = u - Math.Floor(u); hc[n] = c; ho[n] = Open[mx, my]; hs[n] = xs ? 1 : .78; n++;
                if (ho[n - 1] <= 0) break;
            }
            if (n == 0) { n = 1; hd[0] = 40; hc[0] = '#'; hs[0] = .5; }
            double far = Math.Max(.02, hd[n - 1]); ZB[sx] = far; for (int i = 0; i < n; i++) if (ho[i] < .6) { ZB[sx] = hd[i]; break; }
            int y0 = (int)Math.Ceiling(hor - (1 - eye) * sc / far - .5), y1 = (int)Math.Ceiling(hor + eye * sc / far - .5);
            // ceiling
            Tex ct = Art.Wall[9];
            for (int y = 0; y < Math.Min(y0, VH); y++)
            {
                double r = (1 - eye) * sc / Math.Max(.5, hor - y - .5), wx = px + rx * r, wy = py + ry * r; if (r > 40) r = 40;
                double lt = LightAt(wx, wy), fx = wx - Math.Floor(wx), fy = wy - Math.Floor(wy); int c = ct.At(fx, fy);
                if (lt > .9 && Math.Abs(fx - .5) < .22 && Math.Abs(fy - .5) < .22) c = 254 << 24 | 0xffe2a8;
                Pix[y * W + sx] = Shade(c, Lamp(wx, wy, side, (hor - y) / (VH * .5), r) * .75, r);
            }
            // walls, far to near
            for (int i = n - 1; i >= 0; i--)
            {
                double z = Math.Max(.02, hd[i]), h = sc / z, top = hor - (1 - eye) * h; Tex tt = WallTex(hc[i]); double wx = px + rx * z, wy = py + ry * z, up = ho[i] * h;
                int a0 = Math.Max(0, (int)Math.Ceiling(top - .5)), a1 = Math.Min(VH, (int)Math.Ceiling(top + h - up - .5));
                double wl = LightAt(wx - rx * .02, wy - ry * .02);
                for (int y = a0; y < a1; y++)
                {
                    double v = (y + .5 - top + up) / h, upv = (y - hor) / (VH * .5), cone = Math.Exp(-(side * side * 2.2 + upv * upv * 1.6));
                    double l = (.3 + 1.9 * wl + (1.15 + Flash * 1.6) * cone / (1 + z * z * .05)) * hs[i] * (1 - .35 * Math.Pow(Math.Abs(v - .5) * 2, 4));
                    Pix[y * W + sx] = Shade(tt.At(hu[i], v), l, z);
                }
            }
            // floor, with reflections in the water
            for (int y = Math.Max(0, y1); y < VH; y++)
            {
                double r = eye * sc / Math.Max(.5, y + .5 - hor); if (r > 40) r = 40; double wx = px + rx * r, wy = py + ry * r;
                int ix = (int)wx, iy = (int)wy; bool wet = ix >= 0 && iy >= 0 && ix < MW && iy < MH && M[ix, iy] == '~';
                double lx = Lamp(wx, wy, side, (y - hor) / (VH * .5), r); int c = Shade(Art.Wall[8].At(wx - Math.Floor(wx), wy - Math.Floor(wy)), lx, r);
                double wave = Math.Sin(wx * 9 + Now * 2.1) * Math.Sin(wy * 8 - Now * 1.7);
                int m = 2 * y1 - y - 1 + (wet ? (int)(wave * VH * .02) : 0); if (m < 0) m = 0; if (m >= y1) m = y1 - 1;
                if (m >= 0 && m < VH)
                {
                    int rf = Pix[m * W + sx];
                    if (wet) { c = Blend(Blend(c, 0x0a3c46, .6), rf, .55); if (wave > .82) c = Blend(c, 0x9fe8e0, .45 * Math.Min(1, lx) * Math.Exp(-r * .1)); }
                    else c = Blend(c, rf, .14);
                }
                Pix[y * W + sx] = c;
            }
        });

        // sprites, far to near
        List<double[]> q = new List<double[]>(); List<Tex> tq = new List<Tex>();
        Action<Tex, double, double, double, double, double, double, double, double> add = delegate(Tex t, double x, double y, double z, double w, double h, double tint, double lum, double squash)
        { double ex = x - px, ey = y - py, dep = ex * dx + ey * dy; if (dep > .12) { q.Add(new double[] { dep, -ex * dy + ey * dx, z, w, h, tint, lum, squash, x, y, tq.Count }); tq.Add(t); } };
        foreach (Mob m in Mobs)
        {
            Tex[] t = Art.Mob[m.Kind]; double sz = MSize[m.Kind], w = sz * MWide[m.Kind], hu = m.Hurt > 0 ? 1 : 0;
            if (m.State == 3) { double k = Math.Min(1, m.T / .35); add(t[2], m.X, m.Y, 0, w * (1 + k * .35), sz * (1 - k * .84), 0, 1 - k * .55, 1); continue; }
            int fr = m.State == 2 || m.State == 4 ? 2 : (int)(m.Anim * 1.6) % 2; double z = m.Kind == 1 ? .14 + .07 * Math.Sin(Now * 2.2 + m.X * 5) : 0;
            double br = m.Kind == 3 ? 1 + .03 * Math.Sin(Now * 1.8) : 1; add(t[fr], m.X, m.Y, z - (m.Kind == 3 ? .1 : 0), w, sz * br * (m.Kind == 3 ? .68 : 1), hu, 1, 1);
        }
        foreach (Item i in Items) if (!i.Gone) add(Art.Item[i.C], i.X, i.Y, .03 + .03 * Math.Sin(Now * 3 + i.X), i.C == '3' || i.C == '4' ? .55 : .42, i.C == '3' || i.C == '4' ? .55 : .42, 0, 1.35, 1);
        foreach (Tank t in Tanks) add(Art.Tank, t.X, t.Y, 0, .5, .64, t.Fuse > 0 ? .8 : 0, 1, 1);
        foreach (Shot b in Shots) { double g = (b.Big ? .3 : .24) * (1 + .15 * Math.Sin(Now * 30)); add(b.Big ? Art.Orb : Art.Globe, b.X, b.Y, b.Z - g / 2, g, g, 0, 1, 1); }
        foreach (Blast b in Blasts) { double g = b.S * (.5 + b.T); add(Art.Boom, b.X, b.Y, .45 - g / 2, g, g, -b.T, 1, 1); }
        foreach (Bit b in Bits) { double ex = b.X - px, ey = b.Y - py, dep = ex * dx + ey * dy; if (dep > .15) q.Add(new double[] { dep, -ex * dy + ey * dx, b.Z, .035, .035, 0, 1, 1, b.X, b.Y, -1 - b.C }); }
        q.Sort(delegate(double[] a, double[] b) { return b[0].CompareTo(a[0]); });
        foreach (double[] s in q)
        {
            double dep = s[0], k = sc / dep, cx = W * .5 + s[1] * k, bot = hor + (eye - s[2]) * k, w = s[3] * k, h = s[4] * k;
            if (s[10] < 0)
            {
                int bx = (int)cx, by = (int)bot, bw = Math.Max(1, (int)Math.Round(w)), col = -(int)s[10] - 1;
                for (int y = by; y < by + bw; y++) for (int x = bx; x < bx + bw; x++) if (x >= 0 && y >= 0 && x < W && y < VH && ZB[x] > dep) Pix[y * W + x] = Shade(254 << 24 | col, 1, dep);
                continue;
            }
            Tex t = tq[(int)s[10]]; int x0 = Math.Max(0, (int)Math.Ceiling(cx - w / 2 - .5)), x1 = Math.Min(W, (int)Math.Ceiling(cx + w / 2 - .5)), y0 = Math.Max(0, (int)Math.Ceiling(bot - h - .5)), y1 = Math.Min(VH, (int)Math.Ceiling(bot - .5));
            double rl = LightAt(s[8], s[9]);
            for (int x = x0; x < x1; x++)
            {
                if (ZB[x] < dep - .05) continue; double u = (x + .5 - cx + w / 2) / w, side = (2.0 * x / W - 1);
                double l = (.42 + 1.5 * rl + (1.15 + Flash * 1.4) * Math.Exp(-side * side * 2) / (1 + dep * dep * .035)) * s[6];
                for (int y = y0; y < y1; y++)
                {
                    int c = t.At(u, 1 - (bot - y - .5) / h); if ((c >> 24 & 255) == 0) continue;
                    if (s[5] < 0) { if (Art.H(x * 3, y * 5) < -s[5] * .9) continue; }
                    int o = Shade(c, l, dep); if (s[5] > 0) o = Blend(o, 0xffe8d8, s[5] * .65); Pix[y * W + x] = o;
                }
            }
        }
    }
    static void Line(double x0, double y0, double x1, double y1, int c)
    {
        int n = (int)Math.Max(Math.Abs(x1 - x0), Math.Abs(y1 - y0)) + 1;
        for (int i = 0; i <= n; i++) { int x = (int)(x0 + (x1 - x0) * i / n), y = (int)(y0 + (y1 - y0) * i / n); if (x >= 0 && y >= 0 && x < W && y < VH) Pix[y * W + x] = c; }
    }
    static void Hands()
    {
        Tex t = Art.Gun[Gun]; double sw = Swap > 0 ? 1 - Math.Abs(Swap - .2) / .2 : 0, h = Math.Min(VH * .5, W * .36), w = h * t.W / t.H;
        double cx = W * .5 + W * .02 + Math.Sin(Bob) * W * .012, top = VH - h * .94 + Math.Abs(Math.Cos(Bob)) * h * .05 + sw * h * .9 + Kick * h * (Gun == 0 ? -.22 : .1); if (Gun == 0) cx -= Kick * W * .1;
        double mx = cx, my = top + h * .16;
        if (Flash > .25 && Gun > 0)
        {
            double r = h * (Gun == 2 ? .3 : .19) * Flash; int c = Gun == 3 ? 0x7af4ff : 0xffd070;
            for (int y = (int)(my - r); y < my + r; y++) for (int x = (int)(mx - r); x < mx + r; x++)
            { if (x < 0 || y < 0 || x >= W || y >= VH) continue; double a = Math.Atan2(y - my, x - mx), d = Hyp(x - mx, y - my) / (r * (.7 + .3 * Math.Sin(a * 7 + Now * 40))); if (d < 1) Pix[y * W + x] = Blend(Pix[y * W + x], d < .4 ? 0xffffff : c, 1 - d * .7); }
        }
        if (ArcOn) for (int k = 0; k < 3; k++)
        {
            double x = mx + Rn(2), y = my, ex = W * .5 + Rn(W * .02), ey = VH * .5;
            for (int i = 1; i <= 6; i++) { double nx = mx + (ex - mx) * i / 6 + Rn(W * .02), ny = my + (ey - my) * i / 6; Line(x, y, nx, ny, k == 0 ? 0xffffff : 0x4af0ff); x = nx; y = ny; }
        }
        double l = .55 + .6 * LightAt(X, Y) + Flash * .5;
        for (int y = Math.Max(0, (int)top); y < VH; y++) for (int x = Math.Max(0, (int)(cx - w / 2)); x < Math.Min(W, cx + w / 2); x++)
        { double v = (y + .5 - top) / h; if (v >= 1) break; int c = t.At((x + .5 - cx + w / 2) / w, v); if ((c >> 24 & 255) != 0) Pix[y * W + x] = Shade(c, Math.Min(1.25, l), 0); }
    }
    static void Lens()                                        // damage, pickup, helmet edge
    {
        double low = Hp < 30 && Page == 5 ? .16 + .1 * Math.Sin(Now * 5) : 0, red = Page == 7 ? .55 : Math.Min(.6, Pain * .6);
        for (int y = 0; y < VH; y++) for (int x = 0; x < W; x++)
        {
            double u = 2.0 * x / W - 1, v = 2.0 * y / VH - 1, e = u * u * .6 + v * v * .5, k = red * (.35 + e) + low * e; int i = y * W + x;
            if (k > .01) Pix[i] = Blend(Pix[i], 0x9c1010, Math.Min(.85, k)); if (Glad > .05) Pix[i] = Blend(Pix[i], 0x50ffc0, Glad * .16);
            if (e > .8) Pix[i] = Blend(Pix[i], 0, (e - .8) * .9);
        }
        if (Page == 5) { int cx = W / 2, cy = VH / 2; foreach (int o in new int[] { -2, 2 }) { Pix[cy * W + cx + o] = Blend(Pix[cy * W + cx + o], 0xd8ffe8, .7); Pix[(cy + o) * W + cx] = Blend(Pix[(cy + o) * W + cx], 0xd8ffe8, .7); } }
    }
    static void Sonar()
    {
        int r = Math.Min(16, Math.Min(W / 6, VH / 4)), ox = W - r - 3, oy = r + 2;
        for (int j = -r; j <= r; j++) for (int i = -r; i <= r; i++)
        {
            if (i * i + j * j > r * r) continue; int x = (int)X + i, y = (int)Y + j, p = (oy + j) * W + ox + i, c = 0x021a1c;
            if (x >= 0 && y >= 0 && x < MW && y < MH && Seen[x, y])
            {
                char m = M[x, y]; c = !IsWall(m) || Open[x, y] >= 1 ? (m == '~' ? 0x0c5a66 : 0x0a3a3c) : m == 'D' ? 0xb0b8a0 : m == 'K' ? 0xffb020 : m == 'J' ? 0x3a9cff : m == 'X' ? 0x38ff8a : 0x2f8f86;
            }
            Pix[p] = Blend(Pix[p], c, .85);
        }
        foreach (Mob m in Mobs) { int i = (int)m.X - (int)X, j = (int)m.Y - (int)Y; if (m.State != 3 && i * i + j * j < r * r && Seen[(int)m.X, (int)m.Y]) Pix[(oy + j) * W + ox + i] = 0xff4030; }
        foreach (Item m in Items) { int i = (int)m.X - (int)X, j = (int)m.Y - (int)Y; if (!m.Gone && i * i + j * j < r * r && Seen[(int)m.X, (int)m.Y]) Pix[(oy + j) * W + ox + i] = m.C == 'k' ? 0xffb020 : m.C == 'j' ? 0x3a9cff : 0x50e090; }
        Pix[oy * W + ox] = 0xffffff; Pix[(oy + (int)Math.Round(Math.Sin(A) * 1.3)) * W + ox + (int)Math.Round(Math.Cos(A) * 1.3)] = 0xd8ffe8;
    }

    // ---------- title picture ----------
    static readonly Dictionary<char, string> Font = new Dictionary<char, string> {
        { 'D', "11110110011100111001110011100111110" }, { 'E', "11111110001100011110110001100011111" }, { 'A', "01110110111101111111110111101111011" },
        { 'F', "11111110001100011110110001100011000" }, { 'T', "11111001000010000100001000010000100" }, { 'H', "11011110111101111111110111101111011" },
        { 'O', "01110110111101111011110111101101110" }, { 'M', "10001110111111110101100011000110001" } };
    static void Word(string s, int cx, int y, int k, double fill)
    {
        int x = cx - s.Length * 6 * k / 2;
        foreach (char ch in s)
        {
            string f = Font[ch];
            for (int j = 0; j < 7 * k; j++) for (int i = 0; i < 5 * k; i++) if (f[j / k * 5 + i / k] == '1')
            {
                int px = x + i, py = y + j; if (px < 0 || py < 0 || px >= W || py >= VH) continue;
                double v = j / (7.0 * k), rust = Art.H((px) / 2, (py) / 2); int c = Blend(0xf2fff4, 0x2a8c8c, v); if (rust > .86) c = Blend(c, 0x8a4a28, .8);
                if (v > fill + Math.Sin(px * .3 + Now * 2) * .06) c = Blend(c, 0x0b5560, .55); Pix[py * W + px] = c;
            }
            x += 6 * k;
        }
    }
    static void Deep(double wake)
    {
        double asp = W / (double)VH;
        Parallel.For(0, VH, delegate(int y)
        {
            for (int x = 0; x < W; x++)
            {
                double u = (2.0 * x / W - 1) * asp, v = 2.0 * y / VH - 1, ray = 0;
                for (int k = 0; k < 4; k++) { double b = (k - 1.5) * .9 + Math.Sin(Now * .11 + k * 2) * .4, a = (u - b) / (1.6 + v * .7) + (v + 1) * .1 * (k - 1.5); ray += Math.Exp(-a * a * 90) * (.6 + .4 * Math.Sin(Now * .6 + k)); }
                double lt = Math.Max(0, .55 - v * .5); int c = Blend(0x01060a, 0x0d5c6c, Cl(lt * .75 + ray * .3 * Cl(.8 - v * .7)));
                // something enormous, a long way down
                double ex = u + Math.Sin(Now * .13) * .15, ey = v - .32 - Math.Sin(Now * .21) * .04, bd = ex * ex / 1.7 + ey * ey / .13 + .12 * Math.Sin(ex * 9 + Now * .4) * Math.Cos(ey * 7);
                if (bd < 1) c = Blend(c, 0x010406, Cl((1 - bd) * 3) * .88);
                double lid = .1 * wake * Math.Max(0, 1 - ex * ex / .05), ed = Math.Abs(ey + .02);
                if (ed < lid) { double r = Hyp(ex - .03 * Math.Sin(Now * .5), ey + .02); c = r < .022 || Math.Abs(ex - .03 * Math.Sin(Now * .5)) < .016 && r < .1 ? 0x080402 : Blend(0xffd24a, 0xb04010, Cl(r * 6)); }
                double g = Math.Exp(-(ex * ex * 5 + ey * ey * 16)) * .28 * wake; c = Blend(c, 0xd08020, g);
                Pix[y * W + x] = c;
            }
        });
        for (int i = 0; i < 60; i++)
        {
            double s = .3 + Art.H(i, 3), by = 1 - Art.Fr(Now * .05 * s + Art.H(i, 9)), bx = Art.H(i, 5) + Math.Sin(Now * s + i) * .01; int x = (int)(bx * W), y = (int)(by * VH);
            if (x >= 0 && y >= 0 && x < W && y < VH) Pix[y * W + x] = Blend(Pix[y * W + x], 0x9fe8e0, .3 * s);
        }
    }

    // ---------- text and output ----------
    static char[] TC; static int[] TF, TB; static long[] Prev;
    static bool Letters, Flicker = true, MouseOn = true, Map = true; static int Sens = 5;
    static int Page, Sel; static double PageT, MouseDX;      // 0 title 1 skill 2 levels 3 settings 4 help 5 play 6 pause 7 dead 8 done 9 won 10 story
    static void Put(int x, int y, string s, int f, int b)     // b below 0 keeps the picture, darkened
    {
        if (y < 0 || y >= HT) return;
        for (int i = 0; i < s.Length; i++) if (x + i >= 0 && x + i < W) { int p = y * W + x + i; TC[p] = s[i]; TF[p] = f; TB[p] = b; }
    }
    static void Mid(int y, string s, int f, int b) { Put((W - s.Length) / 2, y, s, f, b); }
    static bool Far(int a, int b)                             // skip colour changes too small to see; the console draws faster
    {
        return b < 0 || Math.Abs((a >> 16) - (b >> 16)) > 9 || Math.Abs((a >> 8 & 255) - (b >> 8 & 255)) > 9 || Math.Abs((a & 255) - (b & 255)) > 9;
    }
    static byte[] Compose()
    {
        StringBuilder sb = new StringBuilder(W * HT * 6); int lf = -1, lb = -1, cx = -1, cy = -1;
        for (int y = 0; y < HT; y++) for (int x = 0; x < W; x++)
        {
            int p = y * W + x, a = y * 2 < VH ? Pix[y * 2 * W + x] : 0x04090b, b = y * 2 + 1 < VH ? Pix[(y * 2 + 1) * W + x] : 0x04090b, f = a, g = b; char c = '\u2580';
            if (TC[p] != 0) { c = TC[p]; f = TF[p]; g = TB[p] >= 0 ? TB[p] : Blend(Blend(a, b, .5), 0, .62); }
            else if (Letters)
            {
                int m = Blend(a, b, .5); double l = ((m >> 16 & 255) * .4 + (m >> 8 & 255) * .45 + (m & 255) * .15) / 255; l = Math.Sqrt(l);
                c = " .:;+=vzxoasXS#8"[(int)Math.Min(15, l * 17)]; int mx = Math.Max(1, Math.Max(m >> 16 & 255, Math.Max(m >> 8 & 255, m & 255))); double k = Math.Min(255.0 / mx, 1.9);
                f = (int)((m >> 16 & 255) * k) << 16 | (int)((m >> 8 & 255) * k) << 8 | (int)((m & 255) * k); g = Blend(m, 0, .72);
            }
            f = f & 0xf8f8f8; g = g & 0xf8f8f8; if (c == '\u2580' && f == g) c = ' ';
            long key = (long)c << 48 | (c == ' ' ? 0 : (long)f) << 24 | (long)g; if (Prev[p] == key) continue; Prev[p] = key;
            if (cy != y || cx != x) sb.Append("\x1b[").Append(y + 1).Append(';').Append(x + 1).Append('H');
            if (c != ' ' && Far(f, lf)) { sb.Append("\x1b[38;2;").Append(f >> 16).Append(';').Append(f >> 8 & 255).Append(';').Append(f & 255).Append('m'); lf = f; }
            if (Far(g, lb)) { sb.Append("\x1b[48;2;").Append(g >> 16).Append(';').Append(g >> 8 & 255).Append(';').Append(g & 255).Append('m'); lb = g; }
            sb.Append(c); cx = x + 1; cy = y;
        }
        return Encoding.UTF8.GetBytes(sb.ToString());
    }

    // ---------- menus ----------
    static readonly string[][] Menu = {
        new string[] { "NEW DIVE", "CHOOSE A LEVEL", "SETTINGS", "CONTROLS", "SURFACE (QUIT)" },
        new string[] { "SHALLOWS       easy", "OPEN WATER     normal", "CRUSH DEPTH    hard" },
        new string[] { "1  INTAKE", "2  PUMP HALLS", "3  CORAL THROAT", "4  THE WARDEN", "BACK" },
        null, new string[] { "BACK" }, null,
        new string[] { "KEEP GOING", "RESTART LEVEL", "SETTINGS", "ABANDON DIVE" },
        new string[] { "TRY AGAIN", "ABANDON DIVE" }, new string[] { "GO DEEPER" }, new string[] { "BACK TO THE SURFACE" }, new string[] { "DIVE" } };
    static int From, Pick0 = 0; static int[] SaveAmmo; static bool[] SaveHave; static double SaveHp, SaveSuit;
    static string[] Opts()
    {
        if (Page != 3) return Menu[Page];
        return new string[] { "Mouse look    < " + (MouseOn ? "ON" : "OFF") + " >", "Mouse speed   < " + Sens + " >", "Sound         < " + (Snd.On ? "ON" : "OFF") + " >", "Music         < " + (Snd.Music ? "ON" : "OFF") + " >",
            "Picture       < " + (Letters ? "LETTERS" : "BLOCKS") + " >", "Flicker       < " + (Flicker ? "ON" : "OFF") + " >", "BACK" };
    }
    static void Go(int p) { Page = p; Sel = p == 1 ? 1 : 0; PageT = Now; }
    static void Begin(int lv)
    {
        Load(lv); if (lv >= 1 && SaveAmmo == null) { Have[2] = true; Ammo[2] = 14; Ammo[1] = 90; if (lv >= 2) { Have[3] = true; Ammo[3] = 90; Ammo[2] = 24; } }
        SaveAmmo = (int[])Ammo.Clone(); SaveHave = (bool[])Have.Clone(); SaveHp = Hp; SaveSuit = Suit; Go(10);
    }
    static void Again() { Ammo = (int[])SaveAmmo.Clone(); Have = (bool[])SaveHave.Clone(); Hp = SaveHp; Suit = SaveSuit; if (Gun > 0 && !Have[Gun]) Gun = 1; Load(Lv); Page = 5; }
    static bool Choose(int d)                                 // d: 0 enter, -1 left, +1 right.  Returns false to quit.
    {
        if (Page == 3)
        {
            if (Sel == 6) { if (d == 0) Go(From); return true; }
            if (Sel == 0) MouseOn = !MouseOn; else if (Sel == 1) Sens = d < 0 ? Math.Max(1, Sens - 1) : Sens % 10 + 1; else if (Sel == 2) Snd.On = !Snd.On; else if (Sel == 3) Snd.Music = !Snd.Music; else if (Sel == 4) { Letters = !Letters; } else Flicker = !Flicker;
            Snd.Play("tick", 1); return true;
        }
        if (d != 0) return true;
        Snd.Play("item", .6);
        if (Page == 0) { if (Sel == 0) { Pick0 = 0; Go(1); } else if (Sel == 1) Go(2); else if (Sel == 2) { From = 0; Go(3); } else if (Sel == 3) Go(4); else return false; }
        else if (Page == 1) { Skill = Sel; NewGame(); SaveAmmo = null; Begin(Pick0); }
        else if (Page == 2) { if (Sel == 4) Go(0); else { Pick0 = Sel; Go(1); } }
        else if (Page == 4 || Page == 9) Go(0);
        else if (Page == 6) { if (Sel == 0) Page = 5; else if (Sel == 1) Again(); else if (Sel == 2) { From = 6; Go(3); } else Go(0); }
        else if (Page == 7) { if (DeadT < .8) return true; if (Sel == 0) Again(); else Go(0); }
        else if (Page == 8) { if (Now - PageT > .5) { Hp = Math.Max(Hp, 50); Begin(Lv + 1); } }
        else if (Page == 10) Page = 5;
        return true;
    }
    static bool Key(ConsoleKeyInfo k)
    {
        if (k.Key == ConsoleKey.Tab) { Letters = !Letters; return true; }
        if (Page == 5)
        {
            if (k.Key == ConsoleKey.Escape || k.Key == ConsoleKey.P) Go(6);
            else if (k.Key == ConsoleKey.E || k.Key == ConsoleKey.Enter) Use();
            else if (k.Key == ConsoleKey.M) Map = !Map;
            else if (k.KeyChar >= '1' && k.KeyChar <= '4') { int g = k.KeyChar - '1'; if (Have[g] && g != Gun && Swap <= 0) { NextGun = g; Swap = .4; } else if (!Have[g]) Snd.Play("no", .5); }
            return true;
        }
        int n = Opts().Length;
        if (k.Key == ConsoleKey.UpArrow || k.Key == ConsoleKey.W) { Sel = (Sel + n - 1) % n; Snd.Play("tick", 1); }
        else if (k.Key == ConsoleKey.DownArrow || k.Key == ConsoleKey.S) { Sel = (Sel + 1) % n; Snd.Play("tick", 1); }
        else if (k.Key == ConsoleKey.Enter || k.Key == ConsoleKey.Spacebar) return Choose(0);
        else if (k.Key == ConsoleKey.LeftArrow || k.Key == ConsoleKey.A) return Choose(-1);
        else if (k.Key == ConsoleKey.RightArrow || k.Key == ConsoleKey.D) return Choose(1);
        else if (k.Key == ConsoleKey.Escape) { if (Page == 6) Page = 5; else if (Page == 3) Go(From); else if (Page == 1 || Page == 2 || Page == 4) Go(0); else if (Page == 0) Sel = 4; }
        else if (k.KeyChar >= '1' && k.KeyChar <= '9' && k.KeyChar - '1' < n) { Sel = k.KeyChar - '1'; if (Page != 3) return Choose(0); }
        return true;
    }
    static void List(int y, int w)
    {
        string[] o = Opts(); int x = (W - w) / 2;
        for (int i = 0; i < o.Length; i++) Put(x, y + i, ((i == Sel ? " > " : "   ") + o[i]).PadRight(w), i == Sel ? 0x06181a : 0xbfe6e0, i == Sel ? 0xffd24a : -1);
    }
    static string Bar(double v, int n) { int f = (int)Math.Ceiling(Cl(v) * n); return new string('=', f) + new string('.', n - f); }
    static string Tm(double t) { return (int)t / 60 + ":" + ((int)t % 60).ToString("00"); }
    static void Hud()
    {
        int y = HT - 2, dim = 0x5a8c8a, bg = 0x04090b;
        Put(0, y, new string(' ', W), dim, bg); Put(0, y + 1, new string(' ', W), dim, bg);
        int hc = Hp > 60 ? 0x5affb0 : Hp > 30 ? 0xffd24a : 0xff5040; int bw = Math.Max(6, Math.Min(20, (W - 60) / 4));
        Put(2, y, "HEALTH " + ((int)Math.Ceiling(Hp)).ToString().PadLeft(3), hc, bg); Put(13, y, Bar(Hp / 100, bw), hc, bg);
        Put(2, y + 1, "SUIT   " + ((int)Suit).ToString().PadLeft(3), 0x6ab8ff, bg); Put(13, y + 1, Bar(Suit / 100, bw), 0x3a78b0, bg);
        int m = 13 + bw + 3; Put(m, y, GName[Gun] + (Gun > 0 ? "  " + Ammo[Gun] : ""), 0xffffff, bg);
        for (int i = 0; i < 4; i++) Put(m + i * 3, y + 1, "" + (i + 1), i == Gun ? 0xffd24a : Have[i] ? 0xa8c8c4 : 0x24383a, bg);
        Put(m + 13, y + 1, AName[1][0] + ":" + Ammo[1] + " " + AName[2][0] + ":" + Ammo[2] + " " + AName[3][0] + ":" + Ammo[3], dim, bg);
        int left = 0; foreach (Mob o in Mobs) if (o.State != 3) left++;
        string r = "E open  M sonar  Esc pause"; if (W > m + 34 + r.Length) Put(W - r.Length - 2, y + 1, r, dim, bg);
        string k = (KeyA ? "(AMBER) " : "") + (KeyB ? "(BLUE) " : ""); int kx = W - 2 - k.Length - 12; if (kx > m + 16) { if (KeyA) Put(kx, y, "(AMBER)", 0xffb020, bg); if (KeyB) Put(kx + (KeyA ? 8 : 0), y, "(BLUE)", 0x3a9cff, bg); Put(W - 12, y, "ALIVE " + left, dim, bg); }
        if (MsgT > 0) Mid(2, "  " + Msg + "  ", 0xffe6a0, -1);
        if (Boss != null && BossUp && Boss.State != 3) { int n = Math.Min(50, W - 20); Mid(0, " THE WARDEN ", 0xffd24a, -1); Mid(1, Bar(Boss.Hp / MHp[3], n), 0xff5040, -1); }
    }

    static void Draw(double dt)
    {
        Array.Clear(TC, 0, TC.Length); bool world = Page >= 5 && Page <= 8 || Page == 3 && From == 6;
        VH = Page == 5 ? HT * 2 - 4 : HT * 2;
        if (world)
        {
            World(); if (Page == 5) Hands(); Lens(); if (Page == 5) { if (Map) Sonar(); Hud(); }
            if (Page != 5) for (int i = 0; i < W * VH; i++) Pix[i] = Blend(Pix[i], 0x02080a, .5);
        }
        else Deep(Page == 9 ? 0 : Cl(Math.Sin(Now * .35) * 3 + 1.6) * (Art.Fr(Now * .17) < .02 ? 0 : 1));
        int c = HT / 2;
        if (Page < 5 && Page != 3 || Page == 3 && From == 0)
        {
            int k = Math.Max(1, Math.Min(W / 62, (HT * 2 - 24) / 17)); if (Page != 0) k = Math.Max(1, k / 2); int th = 15 * k + k, y0 = Math.Max(2, Page == 0 ? HT / 5 - 2 : 2);
            Word("DEAD", W / 2, y0, k, .5 + .3 * Math.Sin(Now * .7)); Word("FATHOM", W / 2, y0 + 8 * k, k, .5 + .3 * Math.Sin(Now * .7 + 1)); int y = (y0 + th) / 2 + 2;
            if (Page == 0) { List(y, 26); Mid(HT - 2, " Arrows and Enter.  Contains flashing lights: turn Flicker off in Settings. ", 0x6fa8a4, -1); }
            else if (Page == 1) { Mid(y, " HOW DEEP? ", 0xffd24a, -1); List(y + 2, 30); }
            else if (Page == 2) { Mid(y, " WHERE TO? ", 0xffd24a, -1); List(y + 2, 26); }
            else if (Page == 3) List(y, 34);
            else
            {
                string[] h = { "W A S D        move          Shift  run", "MOUSE          look          (or left and right arrows)", "CLICK / SPACE  fire          1 2 3 4  change weapon", "E              open doors, use hatches", "M  sonar map   Tab  letters or blocks   Esc  pause", "",
                    "Shoot red tanks when something is standing next to them.", "Some walls are not walls. Press E on the odd ones." };
                for (int i = 0; i < h.Length; i++) Put((W - 56) / 2, y + i, (" " + h[i]).PadRight(56), i > 5 ? 0xffd24a : 0xbfe6e0, -1); List(y + 9, 14);
            }
        }
        else if (Page == 3) { Mid(c - 6, " SETTINGS ", 0xffd24a, -1); List(c - 4, 34); }
        else if (Page == 6) { Mid(c - 4, " HOLDING BREATH ", 0xffd24a, -1); List(c - 2, 24); }
        else if (Page == 7) { Mid(c - 4, "  THE SEA KEEPS YOU  ", 0xff6050, -1); if (DeadT > .8) List(c - 1, 24); }
        else if (Page == 8)
        {
            Mid(c - 6, "  " + Maps.Name[Lv] + " CLEARED  ", 0xffd24a, -1); int al = Mobs.Count;
            Mid(c - 4, ("  Kills    " + Kills + " / " + al).PadRight(26), 0xbfe6e0, -1); Mid(c - 3, ("  Items    " + Math.Min(Got, AllItems) + " / " + AllItems).PadRight(26), 0xbfe6e0, -1);
            Mid(c - 2, ("  Secrets  " + Secrets + " / " + AllSecrets).PadRight(26), 0xbfe6e0, -1); Mid(c - 1, ("  Time     " + Tm(LevelT)).PadRight(26), 0xbfe6e0, -1); List(c + 1, 20);
        }
        else if (Page == 9)
        {
            string[] s = { "You climb for a long time.", "Behind you the station goes dark, one window at a time.", "", "Halfway up, something below you opens its other eye.", "", "THE END" };
            for (int i = 0; i < s.Length; i++) if (Now - PageT > i * .8) Mid(c - 5 + i, "  " + s[i] + "  ", i == 5 ? 0xffd24a : 0xd8f4ee, -1); List(c + 4, 28);
        }
        else if (Page == 10)
        {
            Mid(c - 6, "  LEVEL " + (Lv + 1) + ":  " + Maps.Name[Lv] + "  ", 0xffd24a, -1); string[] s = Maps.Intro[Lv].Split('|');
            for (int i = 0; i < s.Length; i++) if (Now - PageT > i * .25) Mid(c - 3 + i, "  " + s[i] + "  ", 0xd8f4ee, -1); List(c + 4, 14);
        }
    }

    // ---------- input ----------
    static bool Win = true, Focus; static IntPtr Hwnd = IntPtr.Zero; static double[] Tapped = new double[256];
    static bool Held(int k)
    {
        if (Sim != null) return Sim(k);
        if (!Win) return Now - Tapped[k] < .22;
        return Focus && (GetAsyncKeyState(k) & 0x8000) != 0;
    }
    static Func<int, bool> Sim;
    static void Size(int w, int h)
    {
        W = w; HT = h; Pix = new int[w * h * 2]; ZB = new double[w]; TC = new char[w * h]; TF = new int[w * h]; TB = new int[w * h]; Prev = new long[w * h];
        for (int i = 0; i < Prev.Length; i++) Prev[i] = -1;
    }

    static int Main(string[] arg)
    {
        Art.Make();
        if (arg.Length > 0 && Test(arg)) return 0;
        Stream o = Console.OpenStandardOutput(); IntPtr ho = IntPtr.Zero, hi = IntPtr.Zero; int oldO = 0, oldI = 0; uint cp = 0; bool vt = false;
        try
        {
            ho = GetStdHandle(-11); hi = GetStdHandle(-10); GetConsoleMode(ho, out oldO); GetConsoleMode(hi, out oldI);
            vt = SetConsoleMode(ho, oldO | 5); SetConsoleMode(hi, (oldI & ~0x40) | 0x90);   // no click-to-freeze
            cp = GetConsoleOutputCP(); SetConsoleOutputCP(65001); Hwnd = GetForegroundWindow(); timeBeginPeriod(1);
        }
        catch (TypeLoadException) { Win = false; vt = true; }
        if (!vt) { Console.WriteLine("DEADFATHOM needs a Windows 10 or 11 Command Prompt window."); return 1; }
        Action<string> put = delegate(string s) { byte[] b = Encoding.ASCII.GetBytes(s); o.Write(b, 0, b.Length); o.Flush(); };
        bool run = true; Console.CancelKeyPress += delegate(object s, ConsoleCancelEventArgs e) { e.Cancel = true; run = false; };
        try { Snd.Start(); } catch (Exception) { }
        put("\x1b[?1049h\x1b[?25l\x1b[0m\x1b[2J");
        try
        {
            Stopwatch sw = Stopwatch.StartNew(); bool grab = false;
            while (run)
            {
                double t = sw.Elapsed.TotalSeconds, dt = Math.Min(.06, t - Now); Now = t;
                int w = Math.Max(40, Console.WindowWidth), h = Math.Max(16, Console.WindowHeight); if (w != W || h != HT) { Size(w, h); put("\x1b[0m\x1b[2J"); }
                while (run && Console.KeyAvailable)
                {
                    ConsoleKeyInfo k = Console.ReadKey(true); if (Win) Hwnd = GetForegroundWindow();
                    int v = (int)k.Key; if (v < 256) Tapped[v] = Now; if (!Key(k)) run = false;
                }
                if (Win)
                {
                    Focus = GetForegroundWindow() == Hwnd; RC r;
                    bool want = Focus && Page == 5 && MouseOn && GetWindowRect(Hwnd, out r);
                    if (want)
                    {
                        GetWindowRect(Hwnd, out r); PT p; int cx = (r.L + r.R) / 2, cy = r.B - (r.B - r.T) / 8;
                        if (GetCursorPos(out p)) { if (grab) MouseDX += p.X - cx; SetCursorPos(cx, cy); }
                    }
                    grab = want;
                }
                if (Page == 5) Tick(dt); else { DeadT += dt; Snd.Heat = 0; Pain *= .9; Glad = 0; Quake *= .9; Flash = 0; MouseDX = 0; }
                Draw(dt); byte[] b = Compose(); o.Write(b, 0, b.Length); o.Flush();
                int rest = 25 - (int)((sw.Elapsed.TotalSeconds - t) * 1000); if (rest > 0) Thread.Sleep(rest);
            }
        }
        finally
        {
            Snd.Stop(); put("\x1b[0m\x1b[?25h\x1b[?1049l");
            if (Win) { SetConsoleOutputCP(cp); SetConsoleMode(ho, oldO); SetConsoleMode(hi, oldI); }
        }
        return 0;
    }
    static bool Test(string[] a) { bool r = false; Extra(a, ref r); return r; }
    static partial void Extra(string[] a, ref bool r);
}
