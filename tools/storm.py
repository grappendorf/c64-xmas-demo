# -*- coding: utf-8 -*-
"""Daten fuer den Schneesturm (Szene 7): Buchstaben-Sprites, Lage der 104
Sprites, Wellen- und Farbtabelle."""
import math
import random

import gfx

# Buchstaben der ROM-Schrift, je 7 Zeilen
FONT = {
    'A': (0x18, 0x3C, 0x66, 0x7E, 0x66, 0x66, 0x66), 'E': (0x7E, 0x60, 0x60, 0x78, 0x60, 0x60, 0x7E),
    'F': (0x7E, 0x60, 0x60, 0x78, 0x60, 0x60, 0x60), 'H': (0x66, 0x66, 0x66, 0x7E, 0x66, 0x66, 0x66),
    'B': (0x7C, 0x66, 0x66, 0x7C, 0x66, 0x66, 0x7C), 'D': (0x78, 0x6C, 0x66, 0x66, 0x66, 0x6C, 0x78),
    'X': (0x66, 0x66, 0x3C, 0x18, 0x3C, 0x66, 0x66), 'Y': (0x66, 0x66, 0x66, 0x3C, 0x18, 0x18, 0x18),
    'I': (0x3C, 0x18, 0x18, 0x18, 0x18, 0x18, 0x3C), 'M': (0x63, 0x77, 0x7F, 0x6B, 0x63, 0x63, 0x63),
    'N': (0x66, 0x76, 0x7E, 0x7E, 0x6E, 0x66, 0x66), 'O': (0x3C, 0x66, 0x66, 0x66, 0x66, 0x66, 0x3C),
    'P': (0x7C, 0x66, 0x66, 0x7C, 0x60, 0x60, 0x60), 'R': (0x7C, 0x66, 0x66, 0x7C, 0x78, 0x6C, 0x66),
    'S': (0x3C, 0x66, 0x60, 0x3C, 0x06, 0x66, 0x3C), 'T': (0x7E, 0x18, 0x18, 0x18, 0x18, 0x18, 0x18),
    '1': (0x18, 0x18, 0x38, 0x18, 0x18, 0x18, 0x7E), '4': (0x06, 0x0E, 0x1E, 0x66, 0x7F, 0x06, 0x06),
}
LETTERS = 'ABDEIMNOPRST14XY'
SLOT0 = 0x10                    # 14 Buchstaben und 2 Flocken ab $c400
SLOT1 = 0x3C                    # die letzten 2 Buchstaben ab $cf00 (freie Zeichen in CS0)
ROWS = 32
LEN = ROWS + 13
AMP = 14                        # je Welle 0..14 Pixel


def letter(ch):
    """3fach vergroessert mit geglaetteten Schraegen (Scale3x), 19 Zeilen."""
    g = [[(r >> (7 - x)) & 1 for x in range(8)] for r in FONT[ch]]

    def at(x, y):
        return g[y][x] if 0 <= x < 8 and 0 <= y < 7 else 0
    big = [[0] * 24 for _ in range(21)]
    for y in range(7):
        for x in range(8):
            a, b, c = at(x - 1, y - 1), at(x, y - 1), at(x + 1, y - 1)
            d, e, f = at(x - 1, y), at(x, y), at(x + 1, y)
            gg, h, i = at(x - 1, y + 1), at(x, y + 1), at(x + 1, y + 1)
            o = [e] * 9
            if b != h and d != f:
                o = [d if d == b else e,
                     b if (d == b and e != c) or (b == f and e != a) else e,
                     f if b == f else e,
                     d if (d == b and e != gg) or (d == h and e != a) else e,
                     e,
                     f if (b == f and e != i) or (h == f and e != c) else e,
                     d if d == h else e,
                     h if (d == h and e != i) or (h == f and e != gg) else e,
                     f if h == f else e]
            for k in range(9):
                big[y * 3 + k // 3][x * 3 + k % 3] = o[k]
    rows = [r for n, r in enumerate(big) if n not in (4, 16)]
    rows = [[0] * 24] + rows + [[0] * 24]
    return pack(rows)


def pack(rows):
    out = []
    for r in rows:
        for b in range(3):
            out.append(sum(r[b * 8 + x] << (7 - x) for x in range(8)))
    return bytes(out + [0])


def blank_edges(data):
    d = bytearray(data)
    d[0:3] = d[60:63] = bytes(3)
    return bytes(d)


def slot(ch):
    k = LETTERS.index('O' if ch == '0' else ch)
    return SLOT0 + k if k < 14 else SLOT1 + k - 14


def tab(label, data):
    return '%s: !byte %s' % (label, ','.join('$%02x' % (v & 255) for v in data))


def build(names):
    rnd = random.Random(104)
    out = ['ST_ROWS = %d' % ROWS]
    spr = [letter(c) for c in LETTERS[:14]]
    spr.append(blank_edges(gfx.snowflake(0, 9.0, 0.8)))
    spr.append(blank_edges(gfx.snowflake(30, 9.0, 0.8)))
    spr += [letter(c) for c in LETTERS[14:]]
    out.append('!macro st_sprite_data {')
    for s in spr:
        out.append('    !byte ' + ','.join('$%02x' % v for v in s))
    out.append('}')

    # Sprites 0 bis 2 stehen rechts, 7 ganz links. X = Tabelle + 2 Wellen (Mitte +14)
    centre = [264, 304, 336, 214, 164, 114, 64, 14]
    # ganz rechts holt der VIC schon die Daten der naechsten Zeile: Sprite i
    # muss vor X = 356 + 16 i fertig sein und vor X = 356 beginnen
    right = [min(332 + 16 * i, 354) - 2 * AMP for i in range(3)]
    flakes = [SLOT0 + 14, SLOT0 + 15] * 3 + [0x40 + names['flake_small%d' % k] for k in range(4)] * 2 \
        + [0x40 + names['sparkle%d' % k] for k in range(2)]
    cols = [1, 1, 1, 1, 15, 3, 13, 7]
    xt = [[0] * ROWS for _ in range(8)]
    pt = [[0] * ROWS for _ in range(8)]
    ct = [[0] * ROWS for _ in range(8)]
    for r in range(ROWS):
        for i in range(8):
            x = centre[i] + rnd.randint(-11, 11)
            xt[i][r] = min(max(x, 256), right[i]) - 256 if i < 3 else min(max(x, 0), 255 - 2 * AMP)
            pt[i][r] = rnd.choice(flakes)
            ct[i][r] = rnd.choice(cols)

    def word(r, text, first, xs, col):
        for i in list(range(first - len(text) + 1)) + list(range(first + 1, 8)):
            # freie Sprites einer Wortzeile: kleine Funken am Rand
            pt[i][r] = 0x40 + names['sparkle%d' % (i & 1)]
            ct[i][r] = 1
            xt[i][r] = right[i] - 256 if i < 3 else 8 if i == 7 else xt[i][r]
        for k, ch in enumerate(text):
            i = first - k
            v = xs[0] + k * xs[1] - AMP
            assert (v >= 256) == (i < 3) and (v + 2 * AMP < 256 or i < 3), (text, k, v, i)
            assert i > 2 or v <= right[i], (text, k)
            xt[i][r] = v & 255
            pt[i][r] = slot(ch)
            ct[i][r] = col

    word(17, '104', 5, (134, 40), 7)
    word(19, 'SPRITES', 7, (60, 42), 7)
    word(21, 'NO', 5, (152, 40), 1)
    word(23, 'BORDERS', 7, (60, 42), 1)
    word(5, 'MERRY', 7, (100, 35), 7)
    word(7, 'XMAS', 6, (112, 40), 7)

    out.append('!macro st_table_data {')
    out.append('!align 255, 0')
    n = 0
    for name, t in (('xt', xt), ('pt', pt), ('ct', ct)):
        for i in range(8):
            if n == 5:
                out.append('!align 255, 0')
                n = 0
            out.append(tab('st_%s%d' % (name, i), t[i] + t[i][:13]))
            n += 1
    # Farbverlauf: Index = Rasterzeile - 8, laeuft unten in den Anfang hinein
    bands = [(0, 32), (6, 22), (11, 10), (4, 14), (14, 12), (4, 10), (6, 14), (0, 6),
             (9, 14), (2, 14), (8, 12), (2, 10), (9, 10), (0, 6),
             (6, 12), (11, 8), (5, 16), (13, 6), (5, 10), (11, 6), (6, 12), (0, 0)]
    g = []
    for k, (c, w) in enumerate(bands):
        g += [c] * w
        if k + 1 < len(bands):
            d = bands[k + 1][0]
            g[-5:] = [c, d, c, d, d] if w >= 6 else g[-5:]
    assert len(g) <= 256, len(g)
    g += [0] * (256 - len(g))
    out.append('!align 255, 0')
    out.append(tab('st_grad', g))
    w = [int(round(AMP / 2 * (1 + 0.62 * math.sin(2 * math.pi * k / 256)
                              + 0.38 * math.sin(2 * math.pi * (3 * k / 256 + 0.2))))) for k in range(490)]
    assert min(w) >= 0 and max(w) <= AMP, (min(w), max(w))
    out.append('}')
    out.append('!macro st_wave_data {')
    out.append(tab('st_wtab', w))
    out.append('}')
    return '\n'.join(out) + '\n'
