# -*- coding: utf-8 -*-
"""Raster-Listen ("Copper") fuer jede Szene.

Ein Eintrag (Zeile L, Register, Wert) wird am Ende der Zeile L-1 geschrieben
und gilt ab Zeile L. Regeln (vom Generator geprueft):
  * L-1 darf keine Badline sein (L % 8 != 4 bei YSCROLL=3)
  * L-1 darf keine Zeile sein, in der die vierte Stimme den NMI ausloest
    (L % 4 != 2)
  * verschiedene Zeilen muessen mindestens 2 Rasterzeilen auseinander liegen
"""

D011, D016, D018, D020, D021, D022, D023 = 0x11, 0x16, 0x18, 0x20, 0x21, 0x22, 0x23


def row(r):
    return 51 + 8 * r


class Cop:
    def __init__(self, name):
        self.name = name
        self.e = []

    def add(self, line, reg, val, label=None):
        self.e.append((line, reg, val, label))

    def mux(self, line, zone):
        """Ab dieser Zeile die 8 Sprites neu einsetzen (dauert 5 bis 6 Zeilen)."""
        self.e.append((line, 0x3f, zone * 8, 'mux'))

    def gradient(self, reg, start, steps):
        """steps: Liste (Farbe, Anzahl Zeilen). Uebergaenge werden 2-zeilig geditherd."""
        line = start
        prev = None
        assert all(n % 2 == 0 for (_, n) in steps[1:-1]), self.name
        for i, (col, n) in enumerate(steps):
            if prev is not None and prev != col:
                # 6 Zeilen Dither: alt, neu, alt, neu ...
                for k, c in enumerate((col, prev, col, prev, col)):
                    self.add(fix(line + 2 * k), reg, c)
                line += 10
                n -= 10
            elif prev is None:
                self.add(fix(line), reg, col)
            line += max(0, n)
            prev = col
        return line

    def emit(self):
        ent = sorted(self.e, key=lambda x: x[0])
        last = None
        for (l, reg, val, lab) in ent:
            assert 10 <= l <= 246 or (l, reg) == (249, D011), (self.name, l)
            assert l < 49 or l % 8 != 4, (self.name, "Zeile %d: Vorzeile ist Badline" % l)
            if last is not None and l != last:
                assert l % 4 != 2, (self.name, "Zeile %d: NMI" % l)
                assert l - last >= 2, (self.name, "Zeilen %d/%d zu dicht" % (last, l))
            last = l
        out = ["%s:" % self.name]
        for (l, reg, val, lab) in ent:
            if lab == 'mux':        # der Eintrag davor schreibt ins Leere und gibt den Takt
                out.append("    !byte %d, $3f, 0, $fe, %d" % (l, val))
                continue
            if lab:
                out.append("%s = * + 2" % lab)
            out.append("    !byte %d, $%02x, $%02x" % (l, reg, val))
        out.append("    !byte $ff")
        return "\n".join(out) + "\n"


def fix(l):
    return l | 1 if l >= 21 else l


def build():
    lists = []

    # Intro
    c = Cop("cop0")
    c.add(20, D018, 0x02)
    c.add(20, D016, 0x08)
    c.add(20, D020, 14, "cop0_border")
    c.add(20, D021, 6, "cop0_bg")
    lists.append(c)

    # Dorf
    c = Cop("cop1")
    c.add(20, D018, 0x08)
    c.add(20, D016, 0x18)
    c.add(20, D020, 0)
    c.add(20, D022, 9)
    c.add(20, D023, 1)
    c.gradient(D021, 20, [(0, row(4) - 20), (6, row(14) - row(4)), (4, 40)])
    c.add(row(21), D021, 14)
    c.add(row(23), D021, 0)
    c.add(row(23), D016, 0x10, "cop1_scroll")
    lists.append(c)

    # Baum
    c = Cop("cop2")
    c.add(20, D018, 0x0a)
    c.add(20, D016, 0x18)
    c.add(20, D020, 0)
    c.add(20, D022, 5)
    c.add(20, D023, 1)
    c.gradient(D021, 20, [(0, row(12) - 20), (6, 60)])
    c.add(row(21), D023, 9)
    c.add(row(23), D023, 1)
    c.add(row(23), D022, 14)
    lists.append(c)

    # Schlittenfahrt
    c = Cop("cop3")
    c.add(20, D018, 0x0c)
    c.add(20, D016, 0x10)
    c.add(20, D020, 0)
    c.gradient(D021, 20, [(0, row(3) - 20), (6, row(7) - row(3))])
    c.add(row(7), D016, 0x17, "cop3_sa")
    c.add(row(7), D022, 11)
    c.add(row(7), D023, 15)
    c.add(row(12), D021, 11)
    c.add(row(12), D016, 0x17, "cop3_sb")
    c.add(row(12), D022, 14)
    c.add(row(12), D023, 1)
    c.add(row(16), D021, 1)
    c.add(row(16), D016, 0x17, "cop3_sc")
    c.add(row(16), D022, 9)
    c.add(row(16), D023, 15)
    c.add(row(21), D016, 0x17, "cop3_sd")
    c.add(row(21), D022, 9)
    c.add(row(21), D023, 1)
    lists.append(c)

    # Kugel
    c = Cop("cop4")
    c.add(20, D018, 0x0e)
    c.add(20, D016, 0x08, "cop4_swing")
    c.add(20, D020, 0)
    c.gradient(D021, 20, [(0, row(9) - 20), (6, row(21) - row(9))])
    c.add(row(21), D016, 0x08)
    c.add(row(21), D021, 0)
    lists.append(c)

    # Finale
    c = Cop("cop5")
    c.add(20, D018, 0x02)
    c.add(20, D016, 0x08)
    c.add(20, D020, 0)
    c.gradient(D021, 20, [(0, row(8) - 20), (6, row(14) - row(8))])
    c.add(row(14), D016, 0x00, "cop5_big")
    for k in range(15):         # der letzte gilt 4 Zeilen: Luft vor dem naechsten Eintrag
        c.add(row(14) + 2 * k, D021, 0, "cop5_bar%d" % k)
    c.add(row(18), D021, 0)
    c.add(row(18), D016, 0x08)
    c.add(row(24), D016, 0x00, "cop5_small")
    # 4 x 8 Sprites, und unten der Trick fuer den offenen Rand: in Zeile 249
    # auf 24 Zeilen umschalten - der Rand glaubt, er waere schon zugegangen
    for z, l in enumerate((11, 61, 129, 231)):
        c.mux(l, z)
    c.add(249, D011, 0x13)
    lists.append(c)

    # Heilige Nacht: oben Zeichensatz 4, ab Zeile 13 Zeichensatz 0
    c = Cop("cop6")
    c.add(20, D018, 0x0e)
    c.add(20, D016, 0x18)
    c.add(20, D020, 0)
    c.add(20, D022, 0)
    c.add(20, D023, 14)
    c.gradient(D021, 20, [(0, row(3) - 20), (6, row(13) - row(3))])
    c.add(row(13), D018, 0x02)
    c.add(row(20), D021, 0)         # dort ist ohnehin alles schwarzer Vordergrund
    c.add(row(21), D016, 0x08)
    lists.append(c)

    return "\n".join(l.emit() for l in lists)
