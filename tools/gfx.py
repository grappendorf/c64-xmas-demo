# -*- coding: utf-8 -*-
"""Grafik-Generator fuer die XMAS64-Demo.

Erzeugt Zeichensaetze (nur die eigenen Zeichen 64..255, die Zeichen 0..63
kopiert die Demo zur Laufzeit aus dem ROM), Sprites und Bildschirmkarten.
Alles prozedural oder als ASCII-Art, damit es im Quelltext lesbar bleibt.
"""
import math
import random

# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------

def hires_char(rows):
    """8 Strings mit je 8 Zeichen ('#' = Pixel) -> 8 Bytes."""
    out = []
    for r in rows:
        assert len(r) == 8, r
        b = 0
        for i, ch in enumerate(r):
            if ch != '.':
                b |= 0x80 >> i
        out.append(b)
    return bytes(out)


def mc_cell_bytes(grid, cx, cy):
    """Multicolor-Zelle (4x8 Fettpixel, Werte 0..3) -> 8 Bytes."""
    out = []
    for y in range(8):
        b = 0
        for x in range(4):
            b = (b << 2) | grid[cy * 8 + y][cx * 4 + x]
        out.append(b)
    return bytes(out)


class CharSet:
    """Sammelt eigene Zeichen ab Code 64, entfernt Doppelte."""

    def __init__(self, name):
        self.name = name
        self.chars = {}
        self.lookup = {}
        self.next = 64

    def put(self, code, data):
        assert 64 <= code <= 255
        self.chars[code] = bytes(data)
        self.lookup.setdefault(bytes(data), code)
        self.next = max(self.next, code + 1)

    def add(self, data):
        data = bytes(data)
        if data in self.lookup:
            return self.lookup[data]
        code = self.next
        if code > 255:
            raise RuntimeError("Zeichensatz %s ist voll" % self.name)
        self.put(code, data)
        return code

    def blob(self):
        out = bytearray()
        for code in range(64, 256):
            out += self.chars.get(code, bytes(8))
        assert len(out) == 1536
        return bytes(out)

    def used(self):
        return self.next - 64


# ---------------------------------------------------------------------------
# Gemeinsame Zeichen 64..71 (in jedem Zeichensatz gleich)
# ---------------------------------------------------------------------------
CH_BLIZ_A = 64
CH_BLIZ_B = 65
CH_FULL = 66
CH_SNOW_NA = 67   # Schnee nah A
CH_SNOW_NB = 68
CH_SNOW_FA = 69   # Schnee fern A
CH_SNOW_FB = 70
CH_EMPTY = 71


def common_chars(cs):
    cs.put(CH_BLIZ_A, hires_char([
        "........",
        "..#.....",
        ".###....",
        "..#...#.",
        "........",
        "....#...",
        "........",
        "#.......",
    ]))
    cs.put(CH_BLIZ_B, hires_char([
        "......#.",
        "........",
        "...#....",
        "..###...",
        "...#....",
        "........",
        ".#....#.",
        "........",
    ]))
    cs.put(CH_FULL, bytes([0xff] * 8))
    cs.put(CH_SNOW_NA, hires_char([
        "........",
        ".....#..",
        "........",
        "........",
        "........",
        ".#......",
        "........",
        "........",
    ]))
    cs.put(CH_SNOW_NB, hires_char([
        "........",
        "........",
        "..#.....",
        "........",
        "........",
        "........",
        "......#.",
        "........",
    ]))
    cs.put(CH_SNOW_FA, hires_char([
        "...#....",
        "........",
        "........",
        "........",
        "........",
        "........",
        "........",
        "........",
    ]))
    cs.put(CH_SNOW_FB, hires_char([
        "........",
        "........",
        "........",
        "........",
        ".......#",
        "........",
        "........",
        "........",
    ]))
    cs.put(CH_EMPTY, bytes(8))


def snow_sky_char(rng):
    return rng.choice([CH_SNOW_NA, CH_SNOW_NB, CH_SNOW_FA, CH_SNOW_FB,
                       CH_SNOW_FA, CH_SNOW_FB])


def snow_sky_color(ch):
    return 1 if ch in (CH_SNOW_NA, CH_SNOW_NB) else 3


# ---------------------------------------------------------------------------
# Zeichensatz 0: Schrift + 2x2-Bloecke (Intro, Finale)
# ---------------------------------------------------------------------------
CH_BLOCK = 72      # 72..87  2x2 Bloecke, Bit0=oben links,1=oben rechts,2=unten links,3=unten rechts
CH_IBLOCK = 88     # 88..103 invertierte Bloecke (fuer "durchsichtige" Laufschrift)
CH_LUMP = 104      # 104..107 Schneehaufen
CH_GROUND = 108    # 108..111 Schneeboden fuers Finale


def block_bytes(bits, invert=False):
    out = []
    for y in range(8):
        b = 0
        top = y < 4
        l = bits & (1 if top else 4)
        r = bits & (2 if top else 8)
        if l:
            b |= 0xF0
        if r:
            b |= 0x0F
        if invert:
            b ^= 0xFF
        out.append(b)
    return bytes(out)


def build_cs0():
    cs = CharSet("cs0")
    common_chars(cs)
    for i in range(16):
        cs.put(CH_BLOCK + i, block_bytes(i))
        cs.put(CH_IBLOCK + i, block_bytes(i, True))
    cs.put(CH_LUMP + 0, hires_char([
        "........",
        "..####..",
        ".######.",
        "########",
        "########",
        "########",
        "########",
        "########"]))
    cs.put(CH_LUMP + 1, hires_char([
        "........",
        "........",
        "....###.",
        "..######",
        ".#######",
        "########",
        "########",
        "########"]))
    cs.put(CH_LUMP + 2, hires_char([
        "........",
        "........",
        "###.....",
        "#####...",
        "#######.",
        "########",
        "########",
        "########"]))
    cs.put(CH_LUMP + 3, hires_char([
        "........",
        "...##...",
        ".######.",
        "########",
        "########",
        "########",
        "########",
        "########"]))
    cs.put(CH_GROUND + 0, hires_char([
        "..##....",
        ".####..#",
        "########",
        "########",
        "########",
        "########",
        "########",
        "########"]))
    cs.put(CH_GROUND + 1, hires_char([
        "........",
        "#.....##",
        "##..####",
        "########",
        "########",
        "########",
        "########",
        "########"]))
    cs.put(CH_GROUND + 2, hires_char([
        "########",
        "########",
        "#####.##",
        "########",
        "########",
        "##.#####",
        "########",
        "########"]))
    cs.put(CH_GROUND + 3, bytes([0xff] * 8))
    return cs


# ---------------------------------------------------------------------------
# Zeichensatz 1: Winterdorf
# ---------------------------------------------------------------------------
C_BLACK, C_WHITE, C_RED, C_CYAN, C_PURPLE, C_GREEN, C_BLUE, C_YELLOW = range(8)


class MCGrid:
    def __init__(self, cols, rows):
        self.W = cols * 4
        self.H = rows * 8
        self.cols, self.rows = cols, rows
        self.g = [[0] * self.W for _ in range(self.H)]
        self.cc = [[None] * cols for _ in range(rows)]
        self.conflicts = 0

    def px(self, x, y, v, col=None):
        if 0 <= x < self.W and 0 <= y < self.H:
            self.g[y][x] = v
            if v == 3:
                cy, cx = y // 8, x // 4
                if self.cc[cy][cx] is not None and self.cc[cy][cx] != col:
                    self.conflicts += 1
                self.cc[cy][cx] = col

    def get(self, x, y):
        if 0 <= x < self.W and 0 <= y < self.H:
            return self.g[y][x]
        return 0

    def cell_empty(self, cx, cy):
        for y in range(8):
            for x in range(4):
                if self.g[cy * 8 + y][cx * 4 + x]:
                    return False
        return True


def draw_house(g, xc, wc, hc, ground, roofcol=C_RED, windows=True, chimney=True):
    x0 = xc * 4
    w = wc * 4
    walltop = ground - hc * 8
    for y in range(walltop, ground):
        for x in range(x0, x0 + w):
            g.px(x, y, 1)
    cx = x0 + w // 2
    R = w // 2 + 2
    apex = walltop - R
    for i in range(R):
        y = apex + i
        half = i + 1
        for x in range(cx - half, cx + half):
            edge = min(x - (cx - half), (cx + half - 1) - x)
            if edge < 2 + ((x // 3) & 1) or i < 3:
                g.px(x, y, 2)
            else:
                g.px(x, y, 3, roofcol)
    if chimney:
        chx = cx + w // 4
        top = apex + R // 2 - 5
        for y in range(top, apex + R // 2 + 2):
            for x in (chx, chx + 1):
                if g.get(x, y) != 2 or y < top + 2:
                    g.px(x, y, 2 if y < top + 2 else 1)
    wins = []
    if windows:
        for cy in range(walltop // 8, ground // 8):
            for cxx in range(xc + 1, xc + wc - 1):
                if (cxx - xc) % 2 == 1:
                    wins.append((cxx, cy))
                    for yy in range(1, 7):
                        for xx in (1, 2):
                            if yy != 4:
                                g.px(cxx * 4 + xx, cy * 8 + yy, 3, C_YELLOW)
    return wins


def draw_fir(g, cx, ground, height, col=C_GREEN):
    tiers = 3
    th = height // tiers + 3
    for k in range(tiers):
        yt = ground - height + k * (height // tiers) - 2
        for y in range(yt, yt + th):
            if y >= ground - 3:
                break
            half = (y - yt) // 2 + 1 + k
            for x in range(cx - half, cx + half):
                edge = min(x - (cx - half), (cx + half - 1) - x)
                if (y - yt) < 2 or (edge == 0 and (y & 1)):
                    g.px(x, y, 2)
                else:
                    g.px(x, y, 3, col)
    for y in range(ground - 4, ground):
        g.px(cx - 1, y, 1)
        g.px(cx, y, 1)


def draw_church(g, xc, ground):
    wins = []
    wins += draw_house(g, xc, 8, 3, ground, roofcol=C_RED, windows=False, chimney=False)
    # grosse Kirchenfenster
    for cxx in (xc + 1, xc + 6):
        for cy in (ground // 8 - 3, ground // 8 - 2):
            wins.append((cxx, cy))
            for yy in range(0, 8):
                for xx in (1, 2):
                    if not (cy == ground // 8 - 3 and yy == 0):
                        g.px(cxx * 4 + xx, cy * 8 + yy, 3, C_YELLOW)
    # Turm
    tx = xc * 4 + 12
    ttop = 14
    for y in range(ttop, ground):
        for x in range(tx, tx + 8):
            g.px(x, y, 1)
    # Glockenstube
    belfry = (tx // 4, 3)
    for cxx in (tx // 4, tx // 4 + 1):
        wins.append((cxx, 3))
        for yy in range(2, 8):
            for xx in ((2, 3) if cxx == tx // 4 else (0, 1)):
                g.px(cxx * 4 + xx, 3 * 8 + yy, 3, C_YELLOW)
    # Spitze
    for i in range(0, 12):
        y = ttop - 12 + i
        half = i // 3 + 1
        for x in range(tx + 4 - half, tx + 4 + half):
            g.px(x, y, 2 if (x == tx + 4 - half or x == tx + 3 + half) else 1)
    # Kreuz
    for y in range(0, 3):
        g.px(tx + 3, y, 2)
        g.px(tx + 4, y, 2)
    g.px(tx + 2, 1, 2)
    g.px(tx + 5, 1, 2)
    return wins


def build_village(rng):
    """Liefert (charset, screen[1000], color[1000], windows[list of offsets])."""
    cs = CharSet("cs1")
    common_chars(cs)
    TOP = 11           # erste Bildschirmzeile des Dorfs
    rows = 12          # Zeilen 11..22, Zeile 23 bleibt als Abstand zur Laufschrift leer
    g = MCGrid(40, rows)
    ground = 10 * 8    # Bodenlinie innerhalb des Gitters (Zeile 21)
    wins = []
    draw_fir(g, 6, ground, 34)
    wins += draw_house(g, 3, 7, 2, ground, roofcol=C_RED)
    draw_fir(g, 47, ground, 26)
    wins += draw_church(g, 13, ground)
    draw_fir(g, 88, ground, 30)
    wins += draw_house(g, 23, 6, 3, ground, roofcol=C_PURPLE)
    draw_fir(g, 122, ground, 38)
    wins += draw_house(g, 32, 7, 2, ground, roofcol=C_RED)
    draw_fir(g, 158, ground, 22)
    # Boden
    for x in range(g.W):
        top = ground - 1 + int(round(1.2 * math.sin(x / 6.0) + 0.8 * math.sin(x / 2.3)))
        for y in range(top, g.H):
            v = 2
            if y > ground + 3 and ((x * 7 + y * 13) % 29 == 0):
                v = 0
            g.px(x, y, v)
    screen = [32] * 1000
    color = [1] * 1000
    # Himmel
    for r in range(0, TOP):
        for c in range(40):
            ch = snow_sky_char(rng)
            screen[r * 40 + c] = ch
            color[r * 40 + c] = snow_sky_color(ch)
    for cy in range(rows):
        for cx in range(40):
            off = (TOP + cy) * 40 + cx
            if g.cell_empty(cx, cy):
                ch = snow_sky_char(rng)
                screen[off] = ch
                color[off] = snow_sky_color(ch)
            else:
                screen[off] = cs.add(mc_cell_bytes(g.g, cx, cy))
                c = g.cc[cy][cx]
                color[off] = 8 | (c if c is not None else 0)
    for c in range(40):
        screen[23 * 40 + c] = CH_EMPTY
        color[23 * 40 + c] = 0
        screen[24 * 40 + c] = 32
        color[24 * 40 + c] = 1
    winoffs = sorted(set((TOP + cy) * 40 + cx for cx, cy in wins))
    return cs, screen, color, winoffs, g.conflicts


# ---------------------------------------------------------------------------
# Zeichensatz 2: Lichterbaum + Weihnachtskugel
# ---------------------------------------------------------------------------
CH_STAR1 = 72
CH_STAR2 = 73
CH_STRING = 74


def build_tree_and_bauble(rng):
    cs = CharSet("cs2")
    common_chars(cs)
    cs.put(CH_STAR1, hires_char([
        "........",
        "........",
        "...#....",
        "..###...",
        "...#....",
        "........",
        "........",
        "........"]))
    cs.put(CH_STAR2, hires_char([
        "........",
        "........",
        "........",
        "....#...",
        "........",
        "........",
        "........",
        "........"]))
    cs.put(CH_STRING, hires_char([
        "...#....",
        "...#....",
        "...#....",
        "...#....",
        "...#....",
        "...#....",
        "...#....",
        "...#...."]))

    # ---------------- Baum (Multicolor) -----------------
    TOP = 2
    rows = 21                # Bildschirmzeilen 2..22
    g = MCGrid(40, rows)
    cx = 80
    tiers = [  # (y oben, y unten, halbe Breite oben, halbe Breite unten)
        (4, 40, 1, 18),
        (28, 76, 8, 32),
        (60, 112, 14, 46),
        (96, 150, 20, 60),
    ]
    inside = [[False] * g.W for _ in range(g.H)]
    for (yt, yb, h0, h1) in tiers:
        for y in range(yt, yb):
            t = (y - yt) / float(yb - yt)
            half = int(h0 + (h1 - h0) * t)
            # haengende Zweige am unteren Rand
            for x in range(cx - half, cx + half):
                inside[y][x] = True
    for y in range(g.H):
        for x in range(g.W):
            if inside[y][x]:
                below = y + 1 < g.H and inside[y + 1][x]
                above = y > 0 and inside[y - 1][x]
                if not above:
                    g.px(x, y, 2)          # Schnee auf Zweigen
                elif not below:
                    g.px(x, y, 2 if (x & 3) == 0 else 1)
                else:
                    g.px(x, y, 1)
    # Stamm (Code 2, Zeilen mit braunem D023)
    for y in range(150, g.H):
        for x in range(cx - 6, cx + 6):
            g.px(x, y, 2)
    # Girlande: schraege Linien
    for k, (yt, yb, h0, h1) in enumerate(tiers):
        for x in range(cx - h1, cx + h1):
            y = int(yt + (yb - yt) * 0.55 + (x - cx) * 0.25 * (1 if k & 1 else -1))
            if 0 <= y < g.H and inside[y][x] and inside[max(0, y - 1)][x]:
                g.px(x, y, 2)
    # Lichter: in jeder Zelle, die gut im Baum liegt, eine Birne an einer von 4 Positionen
    lights = []
    bulb_pos = [(0, 1), (2, 4), (1, 6), (2, 1)]
    for cy in range(rows):
        for cxx in range(40):
            cnt = 0
            for y in range(8):
                for x in range(4):
                    if inside[cy * 8 + y][cxx * 4 + x]:
                        cnt += 1
            if cnt >= 26 and cy * 8 < 150:
                bx, by = bulb_pos[(cxx * 3 + cy * 5) % 4]
                for yy in (by, by + 1):
                    for xx in (bx, bx + 1):
                        g.px(cxx * 4 + xx, cy * 8 + yy, 3, C_RED)
                lights.append((TOP + cy, cxx))
    tree_scr = [0xFF] * (rows * 40)
    tree_col = [0] * (rows * 40)
    for cy in range(rows):
        for cxx in range(40):
            if not g.cell_empty(cxx, cy):
                tree_scr[cy * 40 + cxx] = cs.add(mc_cell_bytes(g.g, cxx, cy))
                c = g.cc[cy][cxx]
                tree_col[cy * 40 + cxx] = 8 | (c if c is not None else 0)
    # Hintergrund (Sterne, Schneeboden)
    back_scr = [32] * 1000
    back_col = [1] * 1000
    for r in range(0, 23):
        for c in range(40):
            if rng.random() < 0.07:
                back_scr[r * 40 + c] = rng.choice([CH_STAR1, CH_STAR2, CH_STAR2])
                back_col[r * 40 + c] = rng.choice([1, 7, 3, 1])
    ground_chars = []
    gg = MCGrid(40, 2)
    for x in range(gg.W):
        top = 2 + int(round(1.5 * math.sin(x / 5.0) + math.sin(x / 1.7)))
        for y in range(top, gg.H):
            gg.px(x, y, 2 if (x * 5 + y * 3) % 17 else 1)
    for cy in range(2):
        for cxx in range(40):
            back_scr[(23 + cy) * 40 + cxx] = cs.add(mc_cell_bytes(gg.g, cxx, cy))
            back_col[(23 + cy) * 40 + cxx] = 8
    lights_info = []
    for (r, c) in lights:
        band = 0 if r < 9 else (1 if r < 15 else 2)
        dx = c - 20
        dy = r - 2
        param = int(math.hypot(dx * 1.0, dy * 1.0) * 1.3) & 15
        diag = (r + c) & 15
        lights_info.append((r * 40 + c, param, band, diag))
    tree_used = cs.used()

    # ---------------- Weihnachtskugel (hires, eigener Zeichensatz cs4) -----------------
    tree_cs = cs
    cs = CharSet("cs4")
    common_chars(cs)
    cs.put(CH_STRING, tree_cs.chars[CH_STRING])
    R = 76.0
    ccx, ccy = 160.0, 2 * 8 + 76.0
    b_scr = {}
    shade = {}
    L = (-0.45, -0.62, 0.64)
    ln = math.sqrt(sum(v * v for v in L))
    L = tuple(v / ln for v in L)
    for r in range(2, 21):
        for c in range(9, 31):
            bits = []
            cov = 0
            for y in range(8):
                b = 0
                for x in range(8):
                    pxx = c * 8 + x + 0.5
                    pyy = r * 8 + y + 0.5
                    if (pxx - ccx) ** 2 + (pyy - ccy) ** 2 <= R * R:
                        b |= 0x80 >> x
                        cov += 1
                bits.append(b)
            if cov == 0:
                continue
            code = CH_FULL if cov == 64 else cs.add(bytes(bits))
            b_scr[(r, c)] = code
            pxx = c * 8 + 4 - ccx
            pyy = r * 8 + 4 - ccy
            nx, ny = pxx / R, pyy / R
            nz2 = 1.0 - nx * nx - ny * ny
            nz = math.sqrt(nz2) if nz2 > 0 else 0.0
            d = max(0.0, nx * L[0] + ny * L[1] + nz * L[2])
            spec = d ** 18
            v = 0.12 + 0.62 * d + 0.45 * spec
            shade[(r, c)] = max(0, min(130, int(v * 125)))
    # Kappe und Faden
    cap_top = hires_char([
        "........",
        "........",
        "........",
        "...##...",
        "..#..#..",
        "..#..#..",
        "...##...",
        "...##..."])
    cap_l = hires_char([
        "........",
        "........",
        "........",
        "........",
        "....####",
        "...#####",
        "...#####",
        "...#####"])
    cap_m = hires_char([
        "...##...",
        "..####..",
        "..####..",
        ".######.",
        "########",
        "#.#.#.#.",
        "########",
        "########"])
    cap_r = hires_char([
        "........",
        "........",
        "........",
        "........",
        "####....",
        "#####...",
        "#####...",
        "#####..."])
    caps = (cs.add(cap_l), cs.add(cap_m), cs.add(cap_r), cs.add(cap_top))
    assert cs.next <= 255, "cs4 darf Zeichen 255 nicht nutzen (Vektoren)"
    return dict(cs=tree_cs, cs4=cs, tree_scr=tree_scr, tree_col=tree_col, back_scr=back_scr,
                back_col=back_col, lights=lights_info, tree_used=tree_used,
                bauble=b_scr, shade=shade, caps=caps, conflicts=g.conflicts)


# ---------------------------------------------------------------------------
# Zeichensatz 3: Landschaft fuer die Schlittenfahrt (Parallax)
# ---------------------------------------------------------------------------
MAPW = 64


def periodic_noise(x, period, seeds):
    v = 0.0
    for (amp, k, ph) in seeds:
        v += amp * math.sin(2 * math.pi * (k * x / period) + ph)
    return v


def periodic_walk(rng, n, lo, hi, start):
    """Zufallsweg mit Schritten -1/0/+1, der nach n Schritten wieder bei start ist."""
    while True:
        h = [start]
        for i in range(n - 1):
            h.append(max(lo, min(hi, h[-1] + rng.choice((-1, 0, 1, 1, -1)))))
        if abs(h[-1] - start) <= 1:
            h.append(start)
            return h


def build_landscape(rng):
    cs = CharSet("cs3")
    common_chars(cs)
    W = MAPW * 4
    bands = {}

    def grid_to_map(g, rows):
        m = []
        for cy in range(rows):
            row = []
            for cxx in range(MAPW):
                if g.cell_empty(cxx, cy):
                    row.append(32)
                else:
                    row.append(cs.add(mc_cell_bytes(g.g, cxx, cy)))
            m.append(row)
        return m

    def tex(x, y, k):
        return ((x & 3) * 3 + (y & 7) * 5) % k == 0

    # Band A: ferne Berge, Zeilen 7..11 (5 Zeilen), 45-Grad-Hänge
    rows = 5
    g = MCGrid(MAPW, rows)
    H = periodic_walk(rng, MAPW, 1, 5, 2)
    for c in range(MAPW):
        h0, h1 = H[c], H[c + 1]
        for xx in range(4):
            x = c * 4 + xx
            hh = h0 + (h1 - h0) * (xx + 0.5) / 4.0
            top = 40 - hh * 8
            for y in range(40):
                if y + 0.5 >= top:
                    depth = y + 0.5 - top
                    if depth < 4 and y < 26:
                        v = 2
                    elif tex(x, y, 13):
                        v = 3
                    else:
                        v = 1
                    g.px(x, y, v, C_BLUE)
    bands['A'] = grid_to_map(g, rows)

    # Band B: Huegel mit kleinen Tannen, Zeilen 12..15, Hoehe in halben Zeilen
    rows = 4
    g = MCGrid(MAPW, rows)
    H = periodic_walk(rng, MAPW, 1, 6, 3)
    surf = []
    for c in range(MAPW):
        h0, h1 = H[c], H[c + 1]
        for xx in range(4):
            x = c * 4 + xx
            hh = h0 + (h1 - h0) * (xx + 0.5) / 4.0
            top = 32 - hh * 4
            surf.append(top)
            for y in range(32):
                if y + 0.5 >= top:
                    g.px(x, y, 1 if y + 0.5 - top < 1 else 2)
    c = 3
    while c < MAPW - 3:
        if H[c] == H[c + 1] and H[c] >= 2:
            base = 32 - H[c] * 4
            tx = c * 4 + 4
            for y in range(max(0, base - 12), base):
                half = (y - (base - 12)) // 3 + 1
                for x in range(tx - half, tx + half):
                    g.px(x, y, 3, C_GREEN)
            c += rng.choice((4, 5, 7))
        else:
            c += 1
    bands['B'] = grid_to_map(g, rows)

    # Band C: naher Wald, Zeilen 16..20
    rows = 5
    g = MCGrid(MAPW, rows)
    for x in range(W):
        for y in range(32, 40):
            g.px(x, y, 2)
    c = 2
    while c < MAPW - 3:
        tx = c * 4
        hgt = rng.choice([24, 32])
        base = 36
        for k in range(3):
            yt = base - hgt + k * (hgt // 3) - 1
            for y in range(yt, yt + hgt // 3 + 4):
                if y >= base - 2:
                    break
                half = (y - yt) // 2 + 1 + k
                for x in range(tx - half, tx + half):
                    edge = min(x - (tx - half), (tx + half - 1) - x)
                    if (y - yt) < 2 or (edge == 0 and (y & 1)):
                        g.px(x, y, 2)
                    else:
                        g.px(x, y, 3, C_GREEN)
        for y in range(base - 3, base + 1):
            g.px(tx - 1, y, 1)
            g.px(tx, y, 1)
        c += rng.choice([5, 6, 8])
    bands['C'] = grid_to_map(g, rows)

    # Band D: Boden mit Zaun, Zeilen 21..24
    rows = 4
    g = MCGrid(MAPW, rows)
    for x in range(W):
        for y in range(0, 32):
            v = 2
            if y > 14 and tex(x, y, 11):
                v = 3
            if y in (22, 23) and (x % 8) < 6:
                v = 3
            g.px(x, y, v, C_CYAN)
    for x in range(0, W, 12):
        for y in range(0, 14):
            g.px(x + 1, y, 2 if y < 2 else 1)
            g.px(x + 2, y, 2 if y < 2 else 1)
    for x in range(W):
        if x % 12 not in (1, 2):
            g.px(x, 4, 1)
            g.px(x, 9, 1)
    bands['D'] = grid_to_map(g, rows)

    # Himmel Zeilen 0..6: Sterne + Mond (hires)
    sky = []
    for r in range(7):
        row = []
        for c in range(40):
            row.append(32)
        sky.append(row)
    starchar = cs.add(hires_char([
        "........", "........", "........", "...#....",
        "..###...", "...#....", "........", "........"]))
    star2 = cs.add(hires_char([
        "........", "........", "........", "........",
        "....#...", "........", "........", "........"]))
    stars = []
    for r in range(7):
        for c in range(40):
            if rng.random() < 0.08:
                sky[r][c] = rng.choice([starchar, star2, star2])
                stars.append(r * 40 + c)
    # Mond aus 3x3 Zeichen, Zeilen 1..3, Spalten 31..33
    R = 11.0
    mcx, mcy = 12.0, 12.0
    for cy in range(3):
        for cxx in range(3):
            bits = []
            for y in range(8):
                b = 0
                for x in range(8):
                    X = cxx * 8 + x + 0.5
                    Y = cy * 8 + y + 0.5
                    inside = (X - mcx) ** 2 + (Y - mcy) ** 2 <= R * R
                    crater = ((X - 8) ** 2 + (Y - 9) ** 2 < 6) or ((X - 15) ** 2 + (Y - 15) ** 2 < 8) \
                        or ((X - 14) ** 2 + (Y - 6) ** 2 < 3)
                    if inside and not crater:
                        b |= 0x80 >> x
                bits.append(b)
            sky[1 + cy][31 + cxx] = cs.add(bytes(bits))
    stars = [s for s in stars if not (1 <= s // 40 <= 3 and 31 <= s % 40 <= 33)]
    return dict(cs=cs, bands=bands, sky=sky, stars=stars)


# ---------------------------------------------------------------------------
# Szene 6: Heilige Nacht (Stall, Stern, Hirten). Obere Zeilen liegen im
# Zeichensatz der Kugel, untere im Zeichensatz 0 - der Wechsel passiert
# per Rasterzeile, so reicht der Platz in beiden.
# ---------------------------------------------------------------------------
NIGHT_SPLIT = 13     # ab dieser Zeile Zeichensatz 0

JOSEPH = [
    "...##....#",
    "..####...#",
    "..####...#",
    "...##....#",
    "..####...#",
    ".######..#",
    ".######.##",
    ".########.",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    ".######..#",
    "########.#",
    "########.#",
]
MARY = [
    "...###....",
    "..#####...",
    "..#####...",
    "..#####...",
    ".#######..",
    ".########.",
    "#########.",
    "##########",
    ".#########",
    ".#########",
    "..########",
    "..########",
    ".#########",
    "##########",
]
MANGER = [
    "..####....",
    ".######...",
    "##########",
    ".########.",
    "..#....#..",
    "...#..#...",
    "....##....",
    "...#..#...",
    "..#....#..",
    ".#......#.",
]
SHEPHERD = [
    ".##.......",
    "#..#..##..",
    "#....####.",
    "#....####.",
    "#.....##..",
    "#....####.",
    "#...######",
    "#..#######",
    "####.####.",
    "#....####.",
    "#....####.",
    "#....####.",
    "#....####.",
    "#....####.",
    "#....####.",
    "#....####.",
    "#...######",
    "#...######",
]
SHEPHERD2 = [
    "...##.....",
    "..####....",
    "..####....",
    "...##.....",
    "..####....",
    ".######...",
    ".######...",
    ".#######..",
    ".######.#.",
    ".######...",
    "..####....",
    "..####....",
    "..####....",
    "..####....",
    ".######...",
    ".######...",
]
SHEEP = [          # 'w' weiss, '#' schwarz
    "..wwww..",
    ".wwwwww#",
    ".wwwwww#",
    "..wwww..",
    "..#..#..",
    "..#..#..",
]
ANGEL_A = [
    "......##................",
    ".....####.......###.....",
    "....#####...............",
    "....######......##......",
    "...#######.....####.....",
    "...########....####...##",
    "....########....##..###.",
    ".....###########.####...",
    "......##############....",
    ".......############.....",
    "......############......",
    ".....############.......",
    "....############........",
    "...###########..........",
    "..###########...........",
    ".###########............",
    ".#########..............",
    "..######................",
    "...##...................",
]
ANGEL_B = [
    "........................",
    "................###.....",
    "........................",
    "................##......",
    "...............####.....",
    "...............####...##",
    "................##..###.",
    "..........######.####...",
    ".#####..############....",
    "..#################.....",
    "...###############......",
    ".....############.......",
    "....############........",
    "...###########..........",
    "..###########...........",
    ".###########............",
    ".#########..............",
    "..######................",
    "...##...................",
]


def build_night(rng, cs_top, cs_bot):
    W, H = 160, 168
    g = MCGrid(40, 21)

    def yel(x, y):
        """gelbes Licht, nur wo die Zelle noch keine andere Eigenfarbe hat"""
        if 0 <= x < W and 0 <= y < H:
            c = g.cc[y // 8][x // 4]
            if c is None or c == C_YELLOW:
                g.px(x, y, 3, C_YELLOW)

    def stamp(art, x0, base, ys=2):
        """Figur mit der Unterkante auf 'base'; ys streckt sie in der Hoehe
        (Multicolor-Pixel sind doppelt so breit wie hoch)."""
        y0 = base - len(art) * ys
        for j, r in enumerate(art):
            for i, ch in enumerate(r):
                for k in range(ys):
                    if ch == '#':
                        g.px(x0 + i, y0 + j * ys + k, 1)
                    elif ch == 'w':
                        g.px(x0 + i, y0 + j * ys + k, 3, C_WHITE)

    def dune(x):
        return int(round(94 + 7 * math.sin(x / 23.0 + 1.0) + 4 * math.sin(x / 9.0 + 2.0)
                         + 1.5 * math.sin(x / 4.1)))

    def fore(x):
        return int(round(143 + 4 * math.sin(x / 31.0 + 0.5) + 2 * math.sin(x / 11.0)))

    # Lichtstrahl vom Stern zum Stall
    SX = 116
    beam_cells = set()
    for y in range(26, 87):
        half = 1 + (y - 26) // 13
        for x in range(SX - half, SX + half + 1):
            if (x + y) % 2 == 0:
                g.px(x, y, 3, C_YELLOW)
                beam_cells.add((y // 8, x // 4))
    # ferne Duenen (hell, vom Stern beschienen)
    for x in range(W):
        for y in range(dune(x), H):
            if g.get(x, y) != 3:
                g.px(x, y, 2)
    # Bethlehem: kleine Stadt auf der Duene links
    town = [(26, 6, 9), (33, 5, 13), (39, 7, 8), (47, 4, 15), (52, 6, 10), (59, 5, 7)]
    for (x0, w, h) in town:
        base = min(dune(x) for x in range(x0, x0 + w)) + 2
        for x in range(x0, x0 + w):
            for y in range(base - h, base + 3):
                g.px(x, y, 1)
        if w >= 6:                      # Kuppel
            for x in range(x0 + 1, x0 + w - 1):
                g.px(x, base - h - 1, 1)
            for x in range(x0 + 2, x0 + w - 2):
                g.px(x, base - h - 2, 1)
        yel(x0 + w // 2, base - h + 3)
        if h > 10:
            yel(x0 + 1, base - h + 7)
    # Vordergrund
    for x in range(W):
        for y in range(fore(x), H):
            g.px(x, y, 1)
    # Stall: Dach und Pfosten schwarz, innen warmes Licht
    L, R, EAVE, PEAK = 94, 138, 101, 86
    for x in range(L + 2, R - 1):
        for y in range(EAVE, fore(x)):
            g.px(x, y, 3, C_YELLOW)
    for x in range(L - 5, R + 6):
        d = abs(x - SX)
        top = PEAK + (EAVE - PEAK) * d // (R + 5 - SX)
        for y in range(top, EAVE + 1):
            g.px(x, y, 1)
    for x in (L, L + 1, R - 1, R):
        for y in range(EAVE, fore(x) + 1):
            g.px(x, y, 1)
    stamp(JOSEPH, L + 4, fore(L + 8) + 1)
    stamp(MANGER, SX - 5, fore(SX) + 1)
    stamp(MARY, R - 13, fore(R - 8) + 1)
    # Palmen
    def palm(x0, hgt, lean):
        base = fore(x0)
        for k in range(hgt):
            x = x0 + int(round(lean * (k / float(hgt)) ** 2))
            g.px(x, base - k, 1)
            g.px(x + 1, base - k, 1)
        tx, ty = x0 + lean, base - hgt
        for a in (-160, -125, -90, -55, -20, 15, 195):
            for t in range(0, 15):
                r = t
                x = tx + r * math.cos(math.radians(a)) * 1.0
                y = ty + r * math.sin(math.radians(a)) * 1.3 + (t * t) / 16.0
                g.px(int(round(x)), int(round(y)), 1)
                g.px(int(round(x)), int(round(y)) + 1, 1)
    palm(150, 58, -5)
    palm(8, 50, 4)
    palm(76, 40, -3)
    # Hirten, Schafe, Lagerfeuer
    stamp(SHEPHERD, 32, fore(36) + 1)
    stamp(SHEPHERD2, 21, fore(25) + 1)
    for sx in (46, 57, 66):
        stamp(SHEEP, sx, fore(sx + 4) + 1)
    fire_cells = set()
    fx, fy = 14, fore(14)
    flame = ["..#..", "..#..", ".##..", ".###.", ".###.", "#####", "#####", "#####", ".###."]
    for (dx, dy) in [(i - 2, j - len(flame)) for j, r in enumerate(flame)
                     for i, ch in enumerate(r) if ch == '#']:
        x, y = fx + dx, fy + dy
        c = g.cc[y // 8][x // 4]
        if c is None or c == C_YELLOW:
            g.px(x, y, 3, C_YELLOW)
            fire_cells.add((y // 8, x // 4))

    # Sternchen (Hires-Zellen in den leeren Himmelszellen)
    star_big = hires_char(["........", "...#....", "...#....", ".#####..", "...#....", "...#....",
                           "........", "........"])
    scr = [32] * 1000
    col = [0] * 1000
    stars = []
    for cy in range(21):
        cs = cs_top if cy < NIGHT_SPLIT else cs_bot
        for cx in range(40):
            off = cy * 40 + cx
            if g.cell_empty(cx, cy):
                if cy < 11 and rng.random() < 0.2:
                    ch = rng.choice([CH_SNOW_FA, CH_SNOW_FB, CH_SNOW_FA, CH_SNOW_FB,
                                     cs.add(star_big)])
                    scr[off] = ch
                    col[off] = rng.choice([1, 1, 7, 3])
                    stars.append(off)
                continue
            scr[off] = cs.add(mc_cell_bytes(g.g, cx, cy))
            c = g.cc[cy][cx]
            col[off] = 8 | (c if c is not None else 0)
    assert cs_top.next <= 255, "Zeichensatz oben voll (%d)" % cs_top.next
    beam = sorted(beam_cells)
    return {
        'scr': scr, 'col': col, 'stars': stars[:255],
        'beam': [(r * 40 + c, r) for (r, c) in beam],
        'fire': [r * 40 + c for (r, c) in sorted(fire_cells)],
        'conflicts': g.conflicts,
    }


# ---------------------------------------------------------------------------
# Sprites
# ---------------------------------------------------------------------------

def sprite_from_hires(rows):
    rows = list(rows) + ["." * 24] * (21 - len(rows))
    out = bytearray()
    for r in rows:
        r = r.ljust(24, '.')
        assert len(r) == 24, r
        for byte in range(3):
            b = 0
            for i in range(8):
                if r[byte * 8 + i] != '.':
                    b |= 0x80 >> i
            out.append(b)
    out.append(0)
    return bytes(out)


def sprite_from_mc(rows, voff=0):
    """'.'=00 'a'=01 (D025) 'b'=10 (eigene Farbe) 'c'=11 (D026)."""
    rows = ["." * 12] * voff + list(rows)
    rows = rows + ["." * 12] * (21 - len(rows))
    out = bytearray()
    val = {'.': 0, 'a': 1, 'b': 2, 'c': 3}
    for r in rows:
        r = r.ljust(12, '.')
        assert len(r) == 12, r
        for byte in range(3):
            b = 0
            for i in range(4):
                b = (b << 2) | val[r[byte * 4 + i]]
            out.append(b)
    out.append(0)
    return bytes(out)


def sprite_from_mc_wide(rows, voff=0):
    """24 Fettpixel breit -> zwei Sprites (links, rechts)."""
    left = [r.ljust(24, '.')[:12] for r in rows]
    right = [r.ljust(24, '.')[12:] for r in rows]
    return sprite_from_mc(left, voff), sprite_from_mc(right, voff)


def raster_sprite(fn):
    rows = []
    for y in range(21):
        r = ""
        for x in range(24):
            r += "#" if fn(x + 0.5, y + 0.5) else "."
        rows.append(r)
    return sprite_from_hires(rows)


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = ((px - ax) * dx + (py - ay) * dy) / float(dx * dx + dy * dy + 1e-9)
    t = max(0.0, min(1.0, t))
    qx, qy = ax + t * dx, ay + t * dy
    return math.hypot(px - qx, py - qy)


def snowflake(rot, R, thick=0.75):
    cx, cy = 12.0, 10.5
    segs = []
    for k in range(6):
        a = math.radians(rot + 60 * k)
        ex, ey = cx + R * math.cos(a), cy + R * math.sin(a)
        segs.append((cx, cy, ex, ey))
        for f, l in ((0.5, 0.38), (0.78, 0.25)):
            bx, by = cx + R * f * math.cos(a), cy + R * f * math.sin(a)
            for s in (-1, 1):
                b = a + s * math.radians(55)
                segs.append((bx, by, bx + R * l * math.cos(b), by + R * l * math.sin(b)))

    def fn(x, y):
        return any(seg_dist(x, y, *s) < thick for s in segs)
    return raster_sprite(fn)


def star_sprite(rot):
    cx, cy = 12.0, 10.5
    pts = []
    for k in range(10):
        r = 10.0 if k % 2 == 0 else 4.2
        a = math.radians(rot - 90 + 36 * k)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))

    def inside(x, y):
        c = False
        n = len(pts)
        j = n - 1
        for i in range(n):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-9) + xi):
                c = not c
            j = i
        return c
    return raster_sprite(inside)


def moon_sprite():
    craters = [(8, 7, 2.2), (15, 13, 2.8), (14, 5, 1.5), (7, 14, 1.4), (17, 9, 1.1)]

    def fn(x, y):
        if (x - 12) ** 2 + (y - 10.5) ** 2 > 10.4 ** 2:
            return False
        for (cx, cy, r) in craters:
            if (x - cx) ** 2 + (y - cy) ** 2 < r * r:
                return False
        return True
    return raster_sprite(fn)


SPARKLES = [
    ["", "", "", "", "", "", "", "", "", "",
     "...........#", "", "", "", "", "", "", "", "", ""],
    ["", "", "", "", "", "", "", "", "",
     "...........#",
     "..........###",
     "...........#"],
    ["", "", "", "", "", "", "",
     "...........#",
     "...........#",
     "........#..#..#",
     ".........#####",
     "......#########",
     ".........#####",
     "........#..#..#",
     "...........#",
     "...........#"],
    ["", "", "", "", "",
     "...........#",
     "...........#",
     "...........#",
     "........#..#..#",
     ".........#.#.#",
     "....###########",
     ".........#.#.#",
     "........#..#..#",
     "...........#",
     "...........#",
     "...........#"],
]

SLEIGH_SIL = [
    "",
    "",
    "",
    "",
    "",
    "......................#.",
    ".....................##.",
    "..................#.###.",
    ".............#.#.##.##..",
    "#.#.#........##..######.",
    "##.#.#......####.#..#...",
    "#######...#.#..#........",
    "#######.##..............",
    ".###########............",
    "..#..#..................",
    "##########..............",
]

REINDEER_A = [
    "......a..a..",
    ".......aa...",
    "........a...",
    "........bb..",
    "........bbba",
    "..c....bbb..",
    ".bbbbbbbbb..",
    ".bbbbbbbbb..",
    ".cbbbbbbbc..",
    "..b.b..b.b..",
    ".b...b.b...b",
    "b.....b.....",
]
REINDEER_B = [
    "......a..a..",
    ".......aa...",
    "........a...",
    "........bb..",
    "........bbba",
    "..c....bbb..",
    ".bbbbbbbbb..",
    ".bbbbbbbbb..",
    ".cbbbbbbbc..",
    "..bb..bb....",
    "...bbbb.....",
    "....b.b.....",
]

SLEIGH = [
    "..............bbb.......",
    ".............bbbbbc.....",
    "...b..c......ccccc......",
    "..bcb.cc....cacac.......",
    ".bbcbcbcc...ccccc.......",
    ".bbcbcbcc....ccc...bb...",
    "bbbbbbbbbbbbbbbbbbbbbb..",
    "bcccccccccccccccccccccb.",
    "bbbbbbbbbbbbbbbbbbbbbbbb",
    ".bbbbbbbbbbbbbbbbbbbbbbc",
    "..bbbbbbbbbbbbbbbbbbbb.c",
    "...a......a......a....c.",
    "aaaaaaaaaaaaaaaaaaaaaaa.",
]

GINGER_A = [
    "....bbbb....",
    "...bbbbbb...",
    "...babbab...",
    "...bbbbbb...",
    "...bcccbb...",
    "....bbbb....",
    ".bbbbbbbbbb.",
    "cbbbbabbbbbc",
    "bb.bbbbbb.bb",
    "...bbabbb...",
    "...bbbbbb...",
    "...bbbbbb...",
    "..bbb..bbb..",
    "..bbb..bbb..",
    ".cbb....bbc.",
    ".bbb....bbb.",
]
GINGER_B = [
    "....bbbb....",
    "...bbbbbb...",
    "...babbab...",
    "...bbbbbb...",
    "...bcccbb...",
    "....bbbb....",
    "..bbbbbbbb..",
    ".cbbbabbbbc.",
    ".bbbbbbbbbb.",
    "...bbabbb...",
    "...bbbbbb...",
    "...bbbbbb...",
    "...bbbbbb...",
    "....bbbb....",
    "...cbbbbc...",
    "...bb..bb...",
]
PRESENT = [
    "...c....c...",
    "....c..c....",
    ".....cc.....",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "cccccccccccc",
    "cccccccccccc",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
]


HO_H = ["..cc....cc..", ".cccc..cccc.", ".bccb..bccb."] + [".bbbb..bbbb."] * 5 + [".bbbbbbbbbb."] * 4 \
    + [".bbbb..bbbb."] * 8
HO_O = ["....cccc....", "..cccccccc..", ".cccbccbccc.", ".bbbbbbbbbb.", ".bbbb..bbbb."] + [".bbb....bbb."] * 10 \
    + [".bbbb..bbbb.", ".bbbbbbbbbb.", "..bbbbbbbb..", "....bbbb...."]
HAT = [
    "......bbb...",
    ".....bbbbb..",
    "....bbbbbbb.",
    "....bbbbbbb.",
    "...bbbbbbbb.",
    "...bbbbbb.b.",
    "..bbbbbbb.b.",
    "..bbbbbbb.cc",
    "..bbbbbbb.cc",
    ".bbbbbbbbb..",
    ".bbbbbbbbb..",
    "ccccccccccc.",
    "ccccccccccc.",
    "ccccccccccc.",
]
GIFT = [
    ".ccc....ccc.",
    ".c.cc..cc.c.",
    ".cc.cccc.cc.",
    "...cccccc...",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "bbbbbccbbbbb",
    "aaaaaccaaaaa",
] + [".bbbbccbbbb."] * 3 + [".cccccccccc."] * 2 + [".bbbbccbbbb."] * 4


def build_sprites():
    sprites = []
    names = {}

    def add(name, data):
        names[name] = len(sprites)
        sprites.append(data)

    for i, rot in enumerate((0, 15, 30, 45)):
        add("flake_big%d" % i, snowflake(rot, 10.0, 0.8))
    for i, rot in enumerate((0, 15, 30, 45)):
        add("flake_small%d" % i, snowflake(rot, 6.5, 0.7))
    add("moon", moon_sprite())
    for i, rot in enumerate((0, 18, 36, 54)):
        add("star%d" % i, star_sprite(rot))
    for i, s in enumerate(SPARKLES):
        add("sparkle%d" % i, sprite_from_hires(s))
    add("sleigh_sil", sprite_from_hires(SLEIGH_SIL))
    add("reindeer0", sprite_from_mc(REINDEER_A, 4))
    add("reindeer1", sprite_from_mc(REINDEER_B, 4))
    l, r = sprite_from_mc_wide(SLEIGH, 3)
    add("sleigh_l", l)
    add("sleigh_r", r)
    add("ginger0", sprite_from_mc(GINGER_A, 2))
    add("ginger1", sprite_from_mc(GINGER_B, 2))
    add("present", sprite_from_mc(PRESENT, 9))
    add("angel0", sprite_from_hires(ANGEL_A))
    add("angel1", sprite_from_hires(ANGEL_B))
    add("ho_h", sprite_from_mc(HO_H, 1))
    add("ho_o", sprite_from_mc(HO_O, 1))
    add("hat", sprite_from_mc(HAT, 6))
    add("gift", sprite_from_mc(GIFT, 4))
    blob = b"".join(sprites)
    blob += bytes(4096 - len(blob))
    return blob, names
