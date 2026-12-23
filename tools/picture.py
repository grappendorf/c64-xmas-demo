# -*- coding: utf-8 -*-
"""Malt das grosse Bild (Szene 8): Fenster bei Nacht, Kerze, Tannenzweige,
Kugeln und ein Geschenk. Erst in echten Farben, dann umgerechnet auf den
Multicolor-Modus: 160x200 Punkte, je 4x8-Kaestchen Schwarz + 3 Farben.

Alles nur mit der Standardbibliothek; das Ergebnis wird zwischengespeichert."""
import glob
import hashlib
import itertools
import math
import os
import random

W, H = 320, 200
FLAME = (212, 88)               # Mitte der Flamme (Bildpunkte)
PALETTE = [(0, 0, 0), (255, 255, 255), (129, 51, 56), (117, 206, 200), (142, 60, 151),
           (86, 172, 77), (46, 44, 155), (237, 241, 113), (142, 80, 41), (85, 56, 0),
           (196, 108, 113), (74, 74, 74), (123, 123, 123), (169, 255, 159), (112, 109, 235),
           (178, 178, 178)]
# Fensterscheiben (x0, x1, y0, y1): dort schneit es
PANES = [(26, 74, 16, 62), (82, 130, 16, 62), (26, 74, 70, 122), (82, 130, 70, 122)]


def clamp(v, a=0.0, b=1.0):
    return a if v < a else b if v > b else v


def mix(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


class Canvas:
    def __init__(self):
        self.p = [[(0.0, 0.0, 0.0)] * W for _ in range(H)]

    def fill(self, fn, x0=0, y0=0, x1=W, y1=H):
        """fn(x, y) -> (Farbe, Deckung) oder None"""
        for y in range(max(0, int(y0)), min(H, int(y1) + 1)):
            row = self.p[y]
            for x in range(max(0, int(x0)), min(W, int(x1) + 1)):
                r = fn(x + 0.5, y + 0.5)
                if r:
                    row[x] = r[0] if r[1] >= 1 else mix(row[x], r[0], max(0, r[1]))

    def line(self, ax, ay, bx, by, w0, w1, col):
        """Strich mit nach aussen abnehmender Breite"""
        dx, dy = bx - ax, by - ay
        ll = dx * dx + dy * dy or 1

        def fn(x, y):
            t = clamp(((x - ax) * dx + (y - ay) * dy) / ll)
            d = math.hypot(x - ax - t * dx, y - ay - t * dy)
            c = (w0 + (w1 - w0) * t) - d + 0.5
            return (col, clamp(c)) if c > 0 else None
        self.fill(fn, min(ax, bx) - w0 - 1, min(ay, by) - w0 - 1,
                  max(ax, bx) + w0 + 1, max(ay, by) + w0 + 1)


def glow(x, y, reach):
    d = math.hypot(x - FLAME[0], (y - FLAME[1]) * 1.05)
    return math.exp(-d / reach)


def paint():
    c = Canvas()
    rnd = random.Random(24)

    # Wand: warmer Schein um die Kerze, dezente Streifentapete
    def wall(x, y):
        g = glow(x, y, 62)
        s = 0.86 if int(x) // 16 % 2 else 1.0
        return (clamp(1.25 * g * s + 0.02), clamp(0.72 * g * s), clamp(0.20 * g * s + 0.01)), 1
    c.fill(wall)

    # Tisch: Holz mit Maserung und Spiegelung
    def table(x, y):
        t = (y - 158) / 42
        gr = 0.5 + 0.5 * math.sin(y * 1.9 + 2.2 * math.sin(x * 0.021 + y * 0.11))
        l = 0.16 + 1.0 * math.exp(-math.hypot((x - FLAME[0]) / 95, (y - 168) / 34))
        l *= 0.78 + 0.3 * gr
        r = 0.5 * math.exp(-((x - FLAME[0]) / 13) ** 2) * clamp(1 - t * 0.8)
        return (clamp(0.62 * l + r), clamp(0.31 * l + r * 0.8), clamp(0.12 * l + r * 0.3)), 1
    c.fill(table, 0, 158, W, H)
    c.fill(lambda x, y: ((clamp(0.25 + 0.9 * glow(x, 120, 80)), clamp(0.13 + 0.55 * glow(x, 120, 80)), 0.06), 1),
           0, 156, W, 158)

    # Fenster: Nachthimmel, Mond, Huegel, Haeuschen, Tannen
    stars = [(rnd.uniform(26, 130), rnd.uniform(16, 70), rnd.uniform(0.5, 1)) for _ in range(26)]
    mx, my, mr = 107, 37, 11

    def hill1(x):
        return 95 + 6 * math.sin(x * 0.05 + 1.0) + 2 * math.sin(x * 0.13)

    def hill2(x):
        return 108 + 5 * math.sin(x * 0.045 + 3.4)

    def view(x, y):
        t = (y - 16) / 84
        col = mix((0.04, 0.03, 0.22), (0.36, 0.34, 0.88), clamp(t) ** 1.3)
        d = math.hypot(x - mx, y - my)
        col = mix(col, (0.72, 0.8, 0.95), 0.55 * math.exp(-max(0, d - mr) / 9))
        if d < mr:
            k = 0.16 if math.hypot(x - mx + 4, y - my - 2) < 3 or math.hypot(x - mx - 4, y - my + 3) < 2.2 else 0
            col = (1.0 - k, 0.98 - k, 0.82 - k)
        for sx, sy, b in stars:
            if abs(x - sx) < 1 and abs(y - sy) < 0.8 and d > mr + 4:
                col = (b, b, b)
        if y > hill1(x):
            col = mix((0.62, 0.66, 0.98), (0.42, 0.42, 0.9), clamp((y - hill1(x)) / 14))
        if y > hill2(x):
            col = mix((1, 1, 1), (0.66, 0.74, 0.98), clamp((y - hill2(x)) / 14))
        return col, 1
    c.fill(view, 22, 12, 134, 126)

    def fir(x0, base, h, w):
        def fn(x, y):
            t = (y - (base - h)) / h
            if not 0 <= t <= 1:
                return None
            half = w * (0.25 * t + 0.75 * ((t * 3.2) % 1.0) * (0.35 + 0.65 * t))
            dx = x - x0
            if abs(dx) > half + 0.5:
                return None
            if (t * 3.2) % 1.0 > 0.72 and dx > -half * 0.2:
                return (0.9, 0.95, 1.0), 1
            return (0.05, 0.22 + 0.12 * (dx > 0), 0.16), 1
        c.fill(fn, x0 - w, base - h, x0 + w, base)
    fir(38, 112, 34, 10)
    fir(52, 116, 26, 8)
    fir(122, 114, 36, 11)

    def house(x, y):                    # kleines Haus mit hellem Fenster
        if 84 <= x <= 104 and 98 <= y <= 112:
            if (87 <= x <= 92 or 96 <= x <= 101) and 101 <= y <= 107:
                return (1.0, 0.92, 0.42), 1
            return (0.42, 0.2, 0.14), 1
        if 86 <= y + 0 <= 98 and abs(x - 94) < (y - 86) * 1.15:
            return ((0.97, 0.98, 1.0) if abs(x - 94) < (y - 86) * 1.15 - 1 else (0.6, 0.66, 0.95)), 1
        return None
    c.fill(house, 78, 84, 110, 113)

    # Fensterrahmen, Sprossen, Schnee auf der Bank
    def frame(x, y):
        inside = any(a <= x < b and s <= y < e for a, b, s, e in PANES)
        if inside:
            return None
        g = 0.34 + 1.15 * glow(x, y, 95)
        edge = 1.0
        for a, b, s, e in PANES:
            if a - 2 <= x < b + 2 and s - 2 <= y < e + 2:
                edge = 0.45 if (x < a or y < s) else 1.35
        g *= edge
        return (clamp(0.80 * g), clamp(0.50 * g), clamp(0.28 * g)), 1
    c.fill(frame, 16, 8, 139, 129)

    def sill(x, y):
        g = 0.4 + 1.2 * glow(x, y, 95)
        k = 1.25 if y < 133 else 0.7
        return (clamp(0.80 * g * k), clamp(0.52 * g * k), clamp(0.3 * g * k)), 1
    c.fill(sill, 10, 130, 145, 137)
    for a, b, s, e in PANES:            # Schnee in den Ecken der Scheiben
        c.fill(lambda x, y, a=a, b=b, e=e: ((0.95, 0.97, 1.0), 1)
               if y > e - 2.5 - 5 * math.exp(-(x - a) / 7) - 4 * math.exp(-(b - x) / 6) else None,
               a, e - 14, b - 1, e - 1)

    # Geschenk links vorn
    def gift(x, y):
        x0, x1, y0, y1 = 34, 104, 146, 188
        if x0 <= x <= x1 and y0 <= y <= y1:
            l = 0.5 + 0.5 * (x - x0) / (x1 - x0)
            l *= 1.0 if y > y0 + 9 else 1.25
            if abs(y - y0 - 9.5) < 1:
                l *= 0.4
            if abs(x - 69) < 6:
                return (clamp(1.0 * l + 0.1), clamp(0.86 * l + 0.05), clamp(0.34 * l)), 1
            if (int(x - x0) // 8 + int(y - y0 + 6) // 8) % 2 and (int(x - x0) % 8 in (3, 4)) and int(y - y0 + 6) % 8 in (3, 4):
                return (clamp(0.95 * l), clamp(0.6 * l), clamp(0.6 * l)), 1
            return (clamp(0.80 * l), clamp(0.16 * l), clamp(0.18 * l)), 1
        return None
    c.fill(lambda x, y: ((0.03, 0.02, 0.01), clamp(0.8 - math.hypot((x - 66) / 44, (y - 189) / 7)) * 1.6), 14, 180, 116, 199)
    c.fill(gift, 30, 140, 108, 190)
    for sgn in (-1, 1):                 # Schleife
        def bow(x, y, sgn=sgn):
            u, v = (x - 69) * sgn, y - 139
            if u < 0 or u > 25:
                return None
            r = 9.5 * math.sin(math.pi * clamp(u / 25) ** 0.8)
            d = abs(v + u * 0.22)
            if d > r:
                return None
            if d < r * 0.42 and u > 8:
                return (0.45, 0.3, 0.06), 1
            l = 0.78 + 0.3 * sgn * 0.5 - 0.35 * (v + u * .22) / 10
            return (clamp(1.05 * l), clamp(0.88 * l), clamp(0.32 * l)), 1
        c.fill(bow, 42, 124, 96, 152)
    c.fill(lambda x, y: ((1, 0.93, 0.5) if y < 140 else (0.75, 0.55, 0.15), 1)
           if math.hypot((x - 69) / 5.5, (y - 141) / 5) < 1 else None, 60, 134, 78, 148)

    # Kerzenhalter (Messing) und Kerze
    hx = FLAME[0]

    def dish(x, y):
        d = math.hypot((x - hx) / 40, (y - 175) / 9)
        if d > 1:
            return None
        l = 0.55 + 0.45 * math.cos((x - hx + 10) / 13) * (1 if y > 175 else 0.8)
        l *= 1.15 if d > 0.82 else 0.8
        return (clamp(1.05 * l + 0.1), clamp(0.78 * l + 0.04), clamp(0.24 * l)), 1
    c.fill(lambda x, y: ((0.05, 0.02, 0.01), 0.75) if math.hypot((x - hx) / 46, (y - 181) / 8) < 1 else None,
           hx - 48, 170, hx + 48, 192)
    c.fill(dish, hx - 42, 164, hx + 42, 186)
    drips = [(-13, 34), (-8, 12), (-2, 22), (5, 9), (11, 44)]

    def candle(x, y):
        dx = x - hx
        if abs(dx) > 17 or y < 103 or y > 174 + 4 * math.sqrt(max(0, 1 - (dx / 17) ** 2)):
            return None
        rim = 103 + 3.2 * math.sqrt(max(0, 1 - (dx / 17) ** 2))
        t = (y - 103) / 72
        s = math.sqrt(max(0, 1 - (dx / 17.5) ** 2))
        l = (1.12 - 0.62 * t) * (0.45 + 0.6 * s)
        col = (l * 1.0, l * (0.90 - 0.24 * t), l * (0.62 - 0.32 * t))
        if y < rim + 1:                 # geschmolzenes Wachs oben
            col = (1, 0.98, 0.66)
        for u, n in drips:
            ln = 106 + n
            if abs(dx - u) < 2.6 and y < ln or math.hypot(dx - u, y - ln) < 3.1:
                k = 1.18 if dx < u + 1 else 0.8
                col = (l * k, l * k * 0.95, l * k * 0.72)
        return tuple(clamp(v) for v in col), 1
    c.fill(candle, hx - 18, 102, hx + 18, 180)
    c.line(hx, 104, hx + 1, 97, 1.0, 0.9, (0.12, 0.06, 0.03))

    # Tannenzweige: Ast mit vielen Nadeln
    def branch(pts, n, ln):
        def at(t):
            a, b, d = pts
            u = 1 - t
            return (u * u * a[0] + 2 * u * t * b[0] + t * t * d[0],
                    u * u * a[1] + 2 * u * t * b[1] + t * t * d[1])
        needles = []
        for k in range(n):
            t = k / n
            x, y = at(t)
            x2, y2 = at(min(1, t + 0.02))
            a = math.atan2(y2 - y, x2 - x)
            for sgn in (-1, 1):
                w = a + sgn * rnd.uniform(0.45, 1.05)
                l = ln * rnd.uniform(0.7, 1.1) * (1 - 0.45 * t)
                needles.append((rnd.random(), x, y, x + l * math.cos(w), y + l * math.sin(w) + l * 0.12))
        needles.sort()
        for z, x, y, ex, ey in needles:
            g = 0.30 + 0.5 * z + 1.0 * glow(ex, ey, 50) * z
            col = (clamp(0.22 * g + 0.55 * glow(ex, ey, 34) * z), clamp(0.72 * g), clamp(0.26 * g))
            c.line(x, y, ex, ey, 1.2, 0.5, col)
        for k in range(24):
            p, q = at(k / 24), at((k + 1) / 24)
            c.line(p[0], p[1], q[0], q[1], 1.6 * (1 - k / 30), 1.6 * (1 - k / 30), (0.34, 0.19, 0.07))
    branch(((330, 58), (290, 66), (252, 92)), 70, 20)
    branch(((330, 30), (262, 14), (196, 40)), 95, 23)
    branch(((330, 0), (230, -8), (146, 26)), 110, 24)
    branch(((-8, -6), (40, 6), (92, 6)), 60, 17)
    branch(((-6, 40), (4, 60), (8, 104)), 50, 14)

    # Kugeln
    def ball(cx, cy, r, base, lit):
        c.line(cx, cy - r - 13, cx, cy - r - 2, 0.6, 0.6, (0.75, 0.62, 0.3))

        def fn(x, y):
            dx, dy = (x - cx) / r, (y - cy) / r
            d = dx * dx + dy * dy
            if d > 1:
                if abs(x - cx) < r * 0.24 and -1.28 < dy < -0.9:
                    return (0.95, 0.8, 0.35), 1
                return None
            nz = math.sqrt(1 - d)
            lx, ly = FLAME[0] - cx, FLAME[1] - cy
            ll = math.sqrt(lx * lx + ly * ly + 2200)
            dif = max(0, (dx * lx + dy * ly + nz * 47) / ll)
            col = mix(base, lit, clamp(dif * 1.05) ** 1.3)
            col = tuple(v * (0.35 + 0.75 * nz ** 0.6) for v in col)
            sp = max(0, dif) ** 26
            sp += 1.0 if math.hypot(dx + 0.36, dy + 0.4) < 0.15 else 0
            col = tuple(clamp(v + sp) for v in col)
            if abs(d - 0.93) < 0.05 and dx * lx + dy * ly < 0:
                col = mix(col, (0.4, 0.4, 0.8), 0.4)
            return col, 1
        c.fill(fn, cx - r - 1, cy - r * 1.3 - 2, cx + r + 1, cy + r + 1)
    ball(266, 118, 19, (0.42, 0.05, 0.08), (0.95, 0.42, 0.40))
    ball(303, 92, 14, (0.10, 0.08, 0.42), (0.55, 0.62, 1.0))
    ball(166, 58, 13, (0.42, 0.22, 0.02), (1.0, 0.88, 0.40))
    ball(246, 58, 11, (0.05, 0.26, 0.10), (0.55, 1.0, 0.52))
    ball(294, 172, 16, (0.42, 0.20, 0.02), (1.0, 0.86, 0.38))
    ball(8, 122, 12, (0.42, 0.05, 0.08), (0.90, 0.38, 0.38))
    return c


# --- Umrechnung ------------------------------------------------------------
def conv(p):
    r, g, b = p
    return (0.299 * r + 0.587 * g + 0.114 * b) * 1.2, (b - r) * 1.0, (g - (r + b) / 2) * 1.0


BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def convert(c):
    pal = [conv(tuple(v / 255 for v in p)) for p in PALETTE]
    mixes = {}                  # (a, b) -> Mischfarben bei 1/4, 1/2, 3/4 b
    for a, b in itertools.combinations(range(16), 2):
        gap = sum((p - q) ** 2 for p, q in zip(pal[a], pal[b]))
        mixes[a, b] = [(k / 4, tuple(p + (q - p) * k / 4 for p, q in zip(pal[a], pal[b])), gap * 0.15 * (1 if k == 2 else .8))
                       for k in (1, 2, 3)]

    def dist(p, q):
        a, b, d = p[0] - q[0], p[1] - q[1], p[2] - q[2]
        return a * a + b * b + d * d
    img = [[conv(tuple(min(1, (u + v) / 2) ** 1.0 for u, v in zip(c.p[y][2 * x], c.p[y][2 * x + 1])))
            for x in range(160)] for y in range(200)]
    bitmap, scr, col, out = bytearray(8000), bytearray(1000), bytearray(1000), [[0] * 160 for _ in range(200)]
    for cy in range(25):
        for cx in range(40):
            px = [img[cy * 8 + y][cx * 4 + x] for y in range(8) for x in range(4)]
            best = {}
            for i in range(16):
                best[i, i] = [(dist(p, pal[i]), 0.0) for p in px]
            # Vorauswahl: Farben, die einzeln oder im Paar gebraucht werden
            vote = [0.0] * 16
            for a, b in mixes:
                e = [min((dist(p, m) + pen, k) for k, m, pen in mixes[a, b]) for p in px]
                best[a, b] = e
            for n in range(32):
                order = sorted((best[k][n][0], k) for k in best)[:5]
                for w, (_, (a, b)) in zip((5, 3, 2, 1, 1), order):
                    vote[a] += w
                    vote[b] += w
            cand = sorted(range(1, 16), key=lambda i: -vote[i])[:7]
            top = None
            for tri in itertools.combinations(cand, 3):
                s4 = sorted((0,) + tri)
                keys = [(a, a) for a in s4] + list(itertools.combinations(s4, 2))
                rows = [best[k] for k in keys]
                err = 0
                for n in range(32):
                    err += min(r[n][0] for r in rows)
                    if top and err >= top[0]:
                        break
                else:
                    top = (err, tri, keys)
            _, tri, keys = top
            used = {}
            sel = []
            for n in range(32):
                _, k, t = min((best[k][n][0], k, best[k][n][1]) for k in keys)
                x, y = cx * 4 + n % 4, cy * 8 + n // 4
                v = k[1] if t * 16 > BAYER[y % 4][x % 4] + 0.5 else k[0]
                sel.append(v)
                used[v] = used.get(v, 0) + 1
                out[y][x] = v
            code = {0: 0, tri[0]: 1, tri[1]: 2, tri[2]: 3}
            o = cy * 40 + cx
            scr[o] = tri[0] << 4 | tri[1]
            col[o] = tri[2]
            for y in range(8):
                bitmap[o * 8 + y] = sum(code[sel[y * 4 + x]] << (6 - 2 * x) for x in range(4))
    return bytes(bitmap), bytes(scr), bytes(col), out


def build(cache_dir):
    """-> (bitmap 8000, screen 1000, farbe 1000)"""
    key = hashlib.sha1(open(__file__, 'rb').read().split(b'\nBALLS = ')[0]).hexdigest()[:16]
    path = os.path.join(cache_dir, 'bild-%s.bin' % key)
    if not os.path.exists(path):
        for old in glob.glob(os.path.join(cache_dir, 'bild-*.bin')):
            os.remove(old)
        b, s, f, _ = convert(paint())
        with open(path, 'wb') as fh:
            fh.write(b + s + f)
    d = open(path, 'rb').read()
    return d[:8000], d[8000:9000], d[9000:10000]


# --------------------------------------------------------------------------
BALLS = [(266, 118, 19), (166, 58, 13), (303, 92, 14), (8, 122, 12), (246, 58, 11), (294, 172, 16)]


def sprite(rows):
    """21 Zeilen mit 24 Zeichen (Bits) -> 64 Bytes"""
    d = []
    for r in rows:
        v = int(r, 2)
        d += [v >> 16, v >> 8 & 255, v & 255]
    return d + [0]


def flame_frame(sway, tall, wide):
    """mehrfarbig: 10 orange, 01 gelb, 11 weiss"""
    rows = []
    for y in range(21):
        v = (y + .5 - (21 - tall)) / tall
        s = ''
        for x in range(12):
            if v <= 0:
                s += '00'
                continue
            w = wide * math.sin(math.pi * v ** 2.1) ** 1.15 + .3
            u = abs(x + .5 - 6.0 - sway * (1 - v) ** 1.6) / w
            s += '00' if u > 1 else '10' if u > .72 or v < .25 else '01' if u > .42 or v < .45 else '11'
        rows.append(s)
    return sprite(rows)


def dots(pts):
    g = [['0'] * 24 for _ in range(21)]
    for x, y in pts:
        g[y % 21][x] = '1'
    return sprite([''.join(r) for r in g])


def star(n):
    pts = [(12, 10)] + [(12 + dx * k, 10 + dy * k) for k in range(1, n + 1) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    if n > 3:
        pts += [(12 + a, 10 + b) for a in (-1, 1) for b in (-1, 1)]
    return dots(pts)


def build_asm(cache_dir, song_len):
    bitmap, scr, col = build(cache_dir)
    rng = random.Random(24)

    def by(data):
        data = list(data)
        return "\n".join("    !byte " + ",".join("$%02x" % (b & 255) for b in data[i:i + 32])
                         for i in range(0, len(data), 32))
    # je Sprite-Spalte ein paar Flocken mit Abstand
    snow = [dots([(c * 8 + rng.randrange(8), (k * 21 // 3) + rng.randrange(5)) for c in range(3) for k in range(3)])
            for _ in range(2)]
    fc, fr = FLAME[0] / 8 - .5, FLAME[1] / 8 - .5
    # Scheiben: nur Kaestchen, die ganz im Glas liegen (Bit 7 = eigenes Licht)
    cols = [c for c in range(40) if any(p[0] <= c * 8 and c * 8 + 8 <= p[1] + 1 for p in PANES)]
    rows = [r for r in range(25) if any(p[2] <= r * 8 + 1 and r * 8 + 8 <= p[3] + 2 for p in PANES)]
    dx = [int((c - fc) ** 2 / 7) for c in range(40)]
    dy = [int((r - fr) ** 2 / 7) for r in range(25)]
    assert max(dx) + max(dy) < 128
    frames = [flame_frame(0, 20, 4.0), flame_frame(2.4, 20, 3.9), flame_frame(.6, 21, 3.7), flame_frame(-2.3, 20, 4.0),
              flame_frame(0, 9, 1.8),
              dots([(12 + int(round(2.4 * math.sin(y / 2.6))), y) for y in range(3, 21)]
                   + [(12 + int(round(3 * math.sin(y / 2.2 + 1))), y) for y in range(0, 12, 2)])]
    hx = [int(x - r * .38) + 24 - 12 for x, y, r in BALLS]
    hy = [int(y - r * .42) + 50 - 10 for x, y, r in BALLS]
    out = ["; automatisch erzeugt von tools/picture.py",
           "BI_END = %d        ; scene_t beim Wechsel des Liedes" % (song_len - 33),
           "BI_FLX = %d" % (FLAME[0] + 24 - 12), "BI_FLY = %d" % (99 - 21 + 50),
           "* = $2000", by(bitmap), "* = $3f40", "bi_slot_b:", by(snow[1]), by(star(3)), by(star(5)),
           "* = $4800", "bi_screen:", by(scr), "* = $4c00", "bi_color:", by(col),
           "!macro bi_data {",
           "bi_dyt:", by(dy), "bi_xt:",
           "    !byte " + ",".join("<bi_dx1" if r in rows else "<bi_dx0" for r in range(25)),
           "    !if (* & 255) > 176 { !align 255, 0 }",
           "bi_dx0:", by(dx), "bi_dx1:", by([0x80 if c in cols else dx[c] for c in range(40)]),
           "bi_frames:", by(sum(frames, [])), "bi_snow:", by(snow[0]),
           "bi_ba_x:", by([v & 255 for v in hx]), "bi_ba_h:", by([v >> 8 & 1 for v in hx]), "bi_ba_y:", by(hy),
           "}"]
    return "\n".join(out) + "\n"
