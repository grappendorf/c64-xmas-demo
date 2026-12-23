# -*- coding: utf-8 -*-
"""Musik-Generator fuer die XMAS64-Demo.

Die Lieder sind gemeinfrei (Jingle Bells, Deck the Halls, Carol of the Bells
/ Schtschedryk, Stille Nacht). Arrangement, Drums und Sounds sind neu.

Ein "Tick" ist eine Sechzehntel = 6 Frames (125 BPM).
Datenstrom je Stimme:
  $00-$5F  Note (C-0 = 0)
  $60      Pause (Gate aus)
  $61      Halten
  $80 nn   Dauer in Frames
  $81 nn   Instrument
  $82 nn   Abschnitt (Szenenwechsel), nur Stimme 1
  $83 nn   Filter-Grundwert
  $84 nn   Filtermodus ($10 LP, $20 BP, $40 HP)
  $85 nn   mit der naechsten Note von Stimme 3 schlaegt eine Trommel
           (1 Kick, 2 Snare, 3 Schellen; vierte Stimme, siehe digi.py)
  $FF lo hi  Sprung (Schleife)
"""

TICK = 6
NOTE_NAMES = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def note(s):
    s = s.strip()
    n = NOTE_NAMES[s[0].upper()]
    i = 1
    while i < len(s) and s[i] in '#b':
        n += 1 if s[i] == '#' else -1
        i += 1
    octave = int(s[i:])
    return octave * 12 + n


# ---------------------------------------------------------------------------
# Instrumente
# ---------------------------------------------------------------------------
F_FILTER, F_KICK, F_SNARE, F_HAT = 1, 8, 16, 32


class Instr:
    def __init__(self, name, ad, sr, wt, loop=None, pw=8, pws=0, vdel=0, vshift=0,
                 vspd=0, fenv=0, flags=0):
        self.name, self.ad, self.sr, self.wt = name, ad, sr, wt
        self.loop = len(wt) - 1 if loop is None else loop
        self.pw, self.pws, self.vdel, self.vshift, self.vspd = pw, pws, vdel, vshift, vspd
        self.fenv, self.flags = fenv, flags


def A(n):
    return ('abs', n)


def arp(name, steps, wave=0x41, ad=0x06, sr=0x6A, rep=1, pw=5, pws=0x50):
    wt = []
    for s in steps:
        wt += [(wave, s)] * rep
    return Instr(name, ad, sr, wt, loop=0, pw=pw, pws=pws)


INSTRUMENTS = [
    Instr('bass', 0x09, 0xA9, [(0x41, 0)], pw=6, pws=0x38, fenv=0x70, flags=F_FILTER),
    Instr('sbass', 0x48, 0xC8, [(0x11, 0)]),
    Instr('lead', 0x0A, 0xA9, [(0x41, 0)], pw=4, pws=0x24, vdel=14, vshift=1, vspd=3),
    Instr('saw', 0x09, 0xA9, [(0x41, 12), (0x21, 0)], pw=8, vdel=14, vshift=1, vspd=3),
    Instr('bell', 0x0A, 0x0A, [(0x41, 24), (0x41, 12), (0x11, 0)], pw=2, vdel=20, vshift=2, vspd=3),
    Instr('flute', 0x5A, 0xAA, [(0x11, 0)], vdel=18, vshift=1, vspd=3),
    Instr('kick', 0x06, 0x00, [(0x41, A(46)), (0x11, A(38)), (0x11, A(32)), (0x11, A(27)),
                               (0x11, A(23)), (0x11, A(20)), (0x10, A(18))], flags=F_KICK),
    Instr('snare', 0x08, 0x00, [(0x81, A(90)), (0x81, A(84)), (0x81, A(88)), (0x81, A(82)),
                                (0x81, A(80))], flags=F_SNARE),
    Instr('hat', 0x03, 0x00, [(0x81, A(95))], flags=F_HAT),
    Instr('ohat', 0x07, 0x00, [(0x81, A(94))], flags=F_HAT),
    Instr('crash', 0x0C, 0x00, [(0x81, A(95)), (0x81, A(92))], flags=F_SNARE),
    Instr('tom', 0x08, 0x00, [(0x81, A(70)), (0x81, A(66)), (0x81, A(62)), (0x81, A(58)),
                              (0x81, A(54))]),
    arp('arpM', [0, 4, 7]),
    arp('arpm', [0, 3, 7]),
    arp('arp7', [0, 4, 7, 10]),
    arp('arpM7', [0, 4, 7, 11]),
    arp('arpm7', [0, 3, 7, 10]),
    arp('arpS', [0, 5, 7]),
    arp('padM', [0, 4, 7, 12], wave=0x11, ad=0x88, sr=0xA8, rep=2),
    arp('padm', [0, 3, 7, 12], wave=0x11, ad=0x88, sr=0xA8, rep=2),
    arp('pad7', [0, 4, 7, 10], wave=0x11, ad=0x88, sr=0xA8, rep=2),
    # gezupfte Begleitung: echte Einzeltoene statt Akkord-Flirren
    Instr('pluck', 0x09, 0x27, [(0x41, 0)], pw=8),
    Instr('harp', 0x0A, 0x48, [(0x11, 0)]),
    # kurze Trommelklaenge vor dem gezupften Ton (wenn keine Aufnahme moeglich ist)
    Instr('dkick', 0x09, 0x27, [(0x11, A(38)), (0x11, A(30)), (0x11, A(23)), (0x41, 0)], pw=8),
    Instr('dsnare', 0x09, 0x27, [(0x81, A(88)), (0x81, A(82)), (0x41, 0)], pw=8),
    Instr('dhat', 0x09, 0x27, [(0x81, A(95)), (0x41, 0)], pw=8),
]
INUM = {ins.name: i for i, ins in enumerate(INSTRUMENTS)}

CHORD_ARP = {'': 'arpM', 'm': 'arpm', '7': 'arp7', 'maj7': 'arpM7', 'm7': 'arpm7', 'sus': 'arpS'}
CHORD_TONES = {'': [0, 4, 7], 'm': [0, 3, 7], '7': [0, 4, 7, 10], 'maj7': [0, 4, 7, 11],
               'm7': [0, 3, 7, 10], 'sus': [0, 5, 7]}
CHORD_PAD = {'': 'padM', 'm': 'padm', '7': 'pad7', 'maj7': 'padM', 'm7': 'padm', 'sus': 'padM'}


def parse_chord(sym):
    root = NOTE_NAMES[sym[0]]
    i = 1
    while i < len(sym) and sym[i] in '#b':
        root += 1 if sym[i] == '#' else -1
        i += 1
    return root % 12, sym[i:]


# ---------------------------------------------------------------------------
# Spur-Bausteine
# ---------------------------------------------------------------------------
class Track:
    def __init__(self):
        self.ev = []     # ('n', note, ins, frames) / ('r', frames) / ('c', [bytes]) / ('label', name)
        self.fpt = TICK  # Frames pro Tick (Tempo), je Abschnitt umstellbar

    def n(self, nt, ins, ticks):
        self.ev.append(('n', nt, ins, ticks * self.fpt))

    def r(self, ticks):
        if ticks > 0:
            self.ev.append(('r', ticks * self.fpt))

    def cmd(self, *b):
        self.ev.append(('c', list(b)))

    def label(self, name):
        self.ev.append(('label', name))

    def ticks(self):
        return sum(e[-1] for e in self.ev if e[0] in ('n', 'r'))


def melody(track, text, ins, transpose=0):
    total = 0
    for bar in text.split('|'):
        for tok in bar.split():
            nm, t = tok.split(':')
            t = int(t)
            total += t
            if nm == '-':
                track.r(t)
            else:
                track.n(note(nm) + transpose, ins, t)
    return total


def bars_of_chords(chords, bar_ticks):
    """'C | F G7 | ...' -> Liste [(tick_start, ticks, root, type)]."""
    out = []
    t = 0
    for bar in chords.split('|'):
        syms = bar.split()
        if not syms:
            continue
        each = bar_ticks // len(syms)
        used = 0
        for s in syms:
            d = each
            if ':' in s:
                s, d = s.split(':')
                d = int(d)
            root, typ = parse_chord(s)
            out.append((t, d, root, typ))
            t += d
            used += d
        assert used == bar_ticks, bar
    return out


def chord_at(chs, t):
    for (s, d, root, typ) in chs:
        if s <= t < s + d:
            return root, typ
    return chs[-1][2], chs[-1][3]


def note_at(track, frame):
    """Welche Note klingt in dieser Spur zum Zeitpunkt 'frame'? (None = Pause)"""
    t = 0
    for e in track.ev:
        if e[0] in ('n', 'r'):
            if t <= frame < t + e[-1]:
                return e[1] if e[0] == 'n' else None
            t += e[-1]
    return None


def drum_track(track, patterns, chs, bar_ticks, transpose=0, pad=False, octave=4,
               lo=48, tone_ins='pluck', mel=None):
    """patterns: Liste von Strings (einer pro Takt). K S H O C T A(=Akkord) . -
    1 3 5 7 = einzelner Akkordton (Grundton, Terz, Quinte, Septime), gezupft,
    immer in die Oktave ab 'lo' gelegt."""
    assert len(patterns) * bar_ticks == sum(c[1] for c in chs), (len(patterns), len(chs))
    t0 = 0
    for pat in patterns:
        assert len(pat) == bar_ticks, (pat, bar_ticks)
        i = 0
        while i < len(pat):
            ch = pat[i]
            j = i + 1
            while j < len(pat) and pat[j] == '.':
                j += 1
            d = j - i
            t = t0 + i
            if ch in 'KSH':
                # Trommel aus der vierten Stimme; der gezupfte Ton laeuft weiter
                track.cmd(0x85, 'KSH'.index(ch) + 1)
                ch = '1'
            if ch == 'O':
                track.n(40, INUM['ohat'], d)
            elif ch == 'C':
                track.n(40, INUM['crash'], d)
            elif ch == 'T':
                track.n(40, INUM['tom'], d)
            elif ch == 'A':
                root, typ = chord_at(chs, t)
                tab = CHORD_PAD if pad else CHORD_ARP
                track.n(octave * 12 + root + transpose, INUM[tab[typ]], d)
            elif ch in '1357':
                # Akkordton waehlen: Dreiklang, in der Lage ab 'lo', moeglichst nah
                # am vorigen Ton (keine Spruenge) und nie einen Halbton neben der
                # Melodie, die gerade klingt.
                root, typ = chord_at(chs, t)
                pcs = [(root + transpose + iv) % 12 for iv in CHORD_TONES[typ][:3]]
                mnote = note_at(mel, track.ticks()) if mel is not None else None
                prev = getattr(track, 'last_tone', None)
                cands = []
                for nn in range(lo - 1, lo + 14):
                    if nn % 12 not in pcs or nn == prev:
                        continue
                    if mnote is not None and ((nn - mnote) % 12 in (1, 11) or nn >= mnote):
                        continue
                    cands.append(nn)
                if not cands:
                    cands = [nn for nn in range(lo - 1, lo + 14) if nn % 12 in pcs]
                if prev is None:
                    nn = min(cands, key=lambda c: abs(c - (lo + 4)))
                else:
                    # nah am vorigen Ton, im Zweifel zur Mitte der Lage hin
                    nn = min(cands, key=lambda c: (abs(c - prev), abs(c - (lo + 6))))
                track.last_tone = nn
                track.n(nn, INUM[tone_ins], d)
            elif ch in '-.':
                track.r(d)
            i = j
        t0 += bar_ticks


def bass_track(track, patterns, chs, bar_ticks, ins='bass', transpose=0, octave=2):
    """R = Grundton, r = Oktave hoeher, F = Quinte, - = Pause, . = halten."""
    t0 = 0
    for pat in patterns:
        assert len(pat) == bar_ticks, pat
        i = 0
        while i < len(pat):
            ch = pat[i]
            j = i + 1
            while j < len(pat) and pat[j] == '.':
                j += 1
            d = j - i
            root, typ = chord_at(chs, t0 + i)
            base = octave * 12 + root + transpose
            if root >= 7:
                base -= 12
            if ch == 'R':
                track.n(base, INUM[ins], d)
            elif ch == 'r':
                track.n(base + 12, INUM[ins], d)
            elif ch == 'F':
                track.n(base + 7, INUM[ins], d)
            else:
                track.r(d)
            i = j
        t0 += bar_ticks


# ---------------------------------------------------------------------------
# Die Abschnitte
# ---------------------------------------------------------------------------
JB_CHORUS = (
    "E5:4 E5:4 E5:8 | E5:4 E5:4 E5:8 | E5:4 G5:4 C5:6 D5:2 | E5:16 |"
    "F5:4 F5:4 F5:6 F5:2 | F5:4 E5:4 E5:4 E5:2 E5:2 | E5:4 D5:4 D5:4 E5:4 | D5:8 G5:8 |"
    "E5:4 E5:4 E5:8 | E5:4 E5:4 E5:8 | E5:4 G5:4 C5:6 D5:2 | E5:16 |"
    "F5:4 F5:4 F5:6 F5:2 | F5:4 E5:4 E5:4 E5:2 E5:2 | G5:4 G5:4 F5:4 D5:4 | C5:16"
)
JB_CHORDS = "C | C | C | C | F | F:4 C:12 | D7 | G7 | C | C | C | C | F | F:4 C:12 | G7 | C"

DECK = (
    "G5:6 F5:2 E5:4 D5:4 | C5:4 D5:4 E5:4 C5:4 | D5:2 E5:2 F5:2 D5:2 E5:6 D5:2 | C5:4 B4:4 C5:8 |"
    "G5:6 F5:2 E5:4 D5:4 | C5:4 D5:4 E5:4 C5:4 | D5:2 E5:2 F5:2 D5:2 E5:6 D5:2 | C5:4 B4:4 C5:8 |"
    "D5:6 E5:2 F5:4 D5:4 | E5:6 F5:2 G5:4 D5:4 | E5:2 F#5:2 G5:4 A5:2 B5:2 C6:4 | B5:4 A5:4 G5:8 |"
    "G5:6 F5:2 E5:4 D5:4 | C5:4 D5:4 E5:4 C5:4 | A5:2 A5:2 A5:2 A5:2 G5:6 F5:2 | E5:4 D5:4 C5:8"
)
DECK_CHORDS = ("C | C | G7 C | C:4 G7:4 C:8 | C | C | G7 C | C:4 G7:4 C:8 | "
               "G7 | C:12 G:4 | Em D7 | G:4 D7:4 G:8 | C | C | F C | C:4 G7:4 C:8")

# Stille Nacht: (Silbe, [(Note, Ticks)...]); '/' = neue Zeile, '-' = Wort geht weiter
SN_V1 = [
    ("/SI-", [("G4", 3), ("A4", 1)]), ("LENT", [("G4", 2)]), ("NIGHT,", [("E4", 6)]),
    ("HO-", [("G4", 3), ("A4", 1)]), ("LY", [("G4", 2)]), ("NIGHT!", [("E4", 6)]),
    ("/ALL", [("D5", 4)]), ("IS", [("D5", 2)]), ("CALM,", [("B4", 6)]),
    ("ALL", [("C5", 4)]), ("IS", [("C5", 2)]), ("BRIGHT", [("G4", 6)]),
    ("/ROUND", [("A4", 4)]), ("YON", [("A4", 2)]), ("VIR-", [("C5", 3), ("B4", 1)]), ("GIN", [("A4", 2)]),
    ("MO-", [("G4", 3)]), ("THER", [("A4", 1)]), ("AND", [("G4", 2)]), ("CHILD.", [("E4", 6)]),
    ("/HO-", [("A4", 4)]), ("LY", [("A4", 2)]), ("IN-", [("C5", 3)]), ("FANT", [("B4", 1)]), ("SO", [("A4", 2)]),
    ("TEN-", [("G4", 3)]), ("DER", [("A4", 1)]), ("AND", [("G4", 2)]), ("MILD,", [("E4", 6)]),
    ("/SLEEP", [("D5", 4)]), ("IN", [("D5", 2)]), ("HEA-", [("F5", 3)]), ("VEN-", [("D5", 1)]),
    ("LY", [("B4", 2)]), ("PEACE,", [("C5", 6), ("E5", 6)]),
    ("/SLEEP", [("C5", 2)]), ("IN", [("G4", 2)]), ("HEA-", [("E4", 2)]),
    ("VEN-", [("G4", 3), ("F4", 1)]), ("LY", [("D4", 2)]), ("PEACE.", [("C4", 12)]),
]
SN_V2 = [
    ("/SI-", [("G4", 3), ("A4", 1)]), ("LENT", [("G4", 2)]), ("NIGHT,", [("E4", 6)]),
    ("HO-", [("G4", 3), ("A4", 1)]), ("LY", [("G4", 2)]), ("NIGHT!", [("E4", 6)]),
    ("/SHEP-", [("D5", 4)]), ("HERDS", [("D5", 2)]), ("QUAKE", [("B4", 6)]),
    ("AT", [("C5", 4)]), ("THE", [("C5", 2)]), ("SIGHT.", [("G4", 6)]),
    ("/GLO-", [("A4", 4)]), ("RIES", [("A4", 2)]), ("STREAM", [("C5", 3), ("B4", 1)]), ("FROM", [("A4", 2)]),
    ("HEA-", [("G4", 3)]), ("VEN", [("A4", 1)]), ("A-", [("G4", 2)]), ("FAR,", [("E4", 6)]),
    ("/HEAV'N-", [("A4", 4)]), ("LY", [("A4", 2)]), ("HOSTS", [("C5", 3), ("B4", 1)]), ("SING", [("A4", 2)]),
    ("AL-", [("G4", 3)]), ("LE-", [("A4", 1)]), ("LU-", [("G4", 2)]), ("IA:", [("E4", 6)]),
    ("/CHRIST", [("D5", 4)]), ("THE", [("D5", 2)]), ("SA-", [("F5", 3)]), ("VIOR", [("D5", 1)]),
    ("IS", [("B4", 2)]), ("BORN,", [("C5", 6), ("E5", 6)]),
    ("/CHRIST", [("C5", 2)]), ("THE", [("G4", 2)]), ("SA-", [("E4", 2)]),
    ("VIOR", [("G4", 3), ("F4", 1)]), ("IS", [("D4", 2)]), ("BORN!", [("C4", 12)]),
]
SN_CHORDS = "C | C | G7 | C | F | C | F | C | G7 | C | C G7 | C"


# O Tannenbaum (F-Dur): A A / B / A
_TA = ("F5:3 F5:1 F5:6 G5:2 | A5:3 A5:1 A5:6 A5:2 | G5:2 A5:2 Bb5:4 E5:4 | G5:4 F5:4")
TB_MELODY = ("C5:2 | " + _TA + " -:2 / C5:2 | " + _TA + " -:2 / "
             "C6:2 | C6:2 A5:2 D6:6 C6:2 | C6:2 Bb5:2 Bb5:6 Bb5:2 | Bb5:2 G5:2 C6:6 Bb5:2 | "
             "Bb5:2 A5:2 A5:6 C5:2 | " + _TA + " -:4")
_TC = "F | F | Gm:8 C7:4 | C7:4 F:8 | "
TB_CHORDS = _TC + _TC + "F | Gm | C7 | F | " + _TC
# We Wish You a Merry Christmas (G-Dur): Strophe / Refrain / Strophe
_WV = ("G5:4 G5:2 A5:2 G5:2 F#5:2 | E5:4 E5:4 E5:4 | A5:4 A5:2 B5:2 A5:2 G5:2 | F#5:4 D5:4 D5:4 | "
       "B5:4 B5:2 C6:2 B5:2 A5:2 | G5:4 E5:4 D5:2 D5:2 | E5:4 A5:4 F#5:4 | ")
WW_MELODY = ("D5:4 | " + _WV + "G5:8 / D5:4 | "
             "G5:4 G5:4 G5:4 | F#5:8 F#5:4 | G5:4 F#5:4 E5:4 | D5:8 A5:4 | "
             "B5:4 A5:4 G5:4 | D6:4 D5:4 D5:2 D5:2 | E5:4 A5:4 F#5:4 | G5:8 / D5:4 | " + _WV + "G5:12")
_WC = "G | C | A7 | D | B7 | Em | C:4 D7:8 | G | "
WW_CHORDS = _WC + "G | D | A7 | D | G | G | C:4 D7:8 | G | " + _WC
song_len = {}                   # Laenge der Abschnitte mit fester Dramaturgie


def karaoke(verses):
    """Liefert Zeilen-Texte und pro Melodienote einen Eintrag."""
    lines = []
    sylls = []      # (line, col, len)
    note_map = []   # pro Note: Silbenindex oder 255
    for verse in verses:
        cur = None
        for (syl, notes) in verse:
            if syl.startswith('/'):
                syl = syl[1:]
                cur = []
                lines.append(cur)
            cont = syl.endswith('-')
            text = syl.rstrip('-')
            cur.append((text, cont))
            sylls.append((len(lines) - 1, len(cur) - 1))
            note_map.append(len(sylls) - 1)
            for _ in notes[1:]:
                note_map.append(255)
    # Zeilen zentrieren und Spalten bestimmen
    texts = []
    pos = {}
    for li, parts in enumerate(lines):
        s = ""
        cols = []
        for (text, cont) in parts:
            cols.append((len(s), len(text)))
            s += text + ("" if cont else " ")
        s = s.rstrip()
        assert len(s) <= 40, s
        off = (40 - len(s)) // 2
        texts.append(" " * off + s)
        for k, (c, l) in enumerate(cols):
            pos[(li, k)] = (c + off, l)
    syl_tab = [(li,) + pos[(li, k)] for (li, k) in sylls]
    return texts, syl_tab, note_map


def build_song():
    v = [Track(), Track(), Track()]
    B4 = 16
    B3 = 12
    QB = "R...F...R...F..."      # ruhiger Bass: Grundton, Quinte
    QR = "R...R...R...R..."      # nur Grundtoene (wenn der Akkord im Takt wechselt)

    # ---------------- Abschnitt 0: Intro (4 Takte) ----------------
    for t in v:
        t.label('s0')
    v[0].cmd(0x82, 0)
    v[0].cmd(0x84, 0x10)
    chs = bars_of_chords("C | Am | F | G", B4)
    for i, f in enumerate((0x18, 0x30, 0x50, 0x70)):
        v[0].cmd(0x83, f)
        bass_track(v[0], ["R...............", "R.......R.......", "R...R...R...R...",
                          "R...R...R.R.R.R."][i:i + 1],
                   [(0, 16, c[2], c[3]) for c in [chs[i]]], B4)
    v[1].r(16 * 3)
    melody(v[1], "C5:2 D5:2 E5:2 F5:2 G5:2 A5:2 B5:2 C6:2", INUM['saw'])
    drum_track(v[2], ["1...3...5...3...", "1.3.5.3.1.3.5.3.", "K.3.5.3.K.3.5.3.", "K.3.S.5.K...S.S."],
               chs, B4, mel=v[1])

    # ---------------- Abschnitt 1: Jingle Bells (Dorf) ----------------
    for t in v:
        t.label('loop')
    for t in v:
        t.label('s1')
    v[0].cmd(0x82, 1)
    v[0].cmd(0x83, 0x38)
    chs = bars_of_chords(JB_CHORDS, B4)
    bass_track(v[0], [QB] * 15 + ["R...F...R......."], chs, B4)
    jb1, jb2 = JB_CHORUS.split('|')[:8], JB_CHORUS.split('|')[8:]
    melody(v[1], '|'.join(jb1), INUM['lead'])
    melody(v[1], '|'.join(jb2), INUM['saw'])
    soft = "K.3.H.5.K.3.H.5."
    full = "K.3.S.5.K.3.S.5."
    drum_track(v[2], [soft] * 7 + ["K.3.H.5.K...S..."] + [full] * 7 + ["K.3.S.5.K...S..."], chs, B4, mel=v[1])

    # ---------------- Abschnitt 2: Deck the Halls (Baum) ----------------
    for t in v:
        t.label('s2')
    v[0].cmd(0x82, 2)
    v[0].cmd(0x83, 0x50)
    chs = bars_of_chords(DECK_CHORDS, B4)
    bass_track(v[0], [QB, QB, QR, QR, QB, QB, QR, QR, QB, QR, QR, QR, QB, QB, QR,
                      "R...R...R......."], chs, B4)
    melody(v[1], DECK, INUM['saw'])
    full = "K.5.3.5.S.5.3.5."
    drum_track(v[2], ["1.3.5.3.1.3.5.3."] * 4 + [full] * 3 + ["K.5.3.5.S...S..."] + [full] * 7 +
               ["K.5.3.5.S......."], chs, B4, mel=v[1])

    # ---------------- Abschnitt 8: O Tannenbaum (Bild) ----------------
    for t in v:
        t.label('s8')
        t.fpt = 7
    start8 = v[0].ticks()
    v[0].cmd(0x82, 8)
    v[0].cmd(0x83, 0x20)
    chs = bars_of_chords("F | " + TB_CHORDS, B3)
    bass_track(v[0], ["R..........."] + ["R.......F..."] * 2 + ["R.......R...", "R...R......."] +
               ["R.......F..."] * 2 + ["R.......R...", "R...R......."] +
               ["R.......F..."] * 4 + ["R.......F..."] * 2 + ["R.......R...", "R...R......."],
               chs, B3, ins='sbass')
    tb = TB_MELODY.split('/')
    v[1].r(10)
    melody(v[1], tb[0], INUM['flute'])
    melody(v[1], tb[1], INUM['bell'])
    melody(v[1], tb[2], INUM['lead'])
    drum_track(v[2], ["1.3.5.3.5.3."] * 13 + ["K.3.H.3.H.3."] * 3 + ["K.3.5......."], chs, B3,
               lo=45, tone_ins='harp', mel=v[1])
    song_len['BILD'] = v[0].ticks() - start8

    # ---------------- Abschnitt 3: Carol of the Bells (Schlitten) ----------------
    # Nach dem Original von Leontowytsch (Schtschedryk), 3/4 in g-Moll, flott.
    for t in v:
        t.label('s3')
        t.fpt = 4
    v[0].cmd(0x82, 3)
    v[0].cmd(0x83, 0x28)
    ost = "Bb4:4 A4:2 Bb4:2 G4:4"
    ding = "D5:4 C5:2 D5:2 Bb4:4"
    chords = ("Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | "
              "Eb | Bb | Cm | Gm | D | Gm | D | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | Gm | "
              "Gm | Gm | Gm | Gm")
    chs = bars_of_chords(chords, B3)
    desc = "G2:12 | F2:12 | Eb2:12 | D2:12"
    # Bass
    v[0].r(B3 * 4)
    melody(v[0], desc, INUM['bass'])
    melody(v[0], desc, INUM['bass'])
    for _ in range(4):
        melody(v[0], "Bb2:4 A2:2 Bb2:2 G2:4", INUM['bass'])
    bass_track(v[0], ["R.......R..."] * 8,
               [(c[0] - 16 * B3, c[1], c[2], c[3]) for c in chs[16:24]], B3)
    melody(v[0], desc, INUM['bass'])
    melody(v[0], desc, INUM['bass'])
    melody(v[0], "G2:12 | G2:12 | G2:12 | G2:6 -:6", INUM['bass'])
    # Melodie
    for _ in range(12):
        melody(v[1], ost, INUM['bell'])
    for _ in range(4):
        melody(v[1], ding, INUM['saw'])
    melody(v[1], "G5:4 G5:2 G5:2 F5:2 Eb5:2 | D5:4 D5:2 D5:2 C5:2 Bb4:2 |"
                 "C5:4 C5:2 C5:2 D5:2 C5:2 | G4:4 G4:2 G4:2 G4:4", INUM['lead'])
    for _ in range(2):
        melody(v[1], "D5:2 E5:2 F#5:2 G5:2 A5:2 Bb5:2 | C6:2 D6:2 C6:4 Bb5:4", INUM['lead'])
    for _ in range(4):
        melody(v[1], ding, INUM['saw'])
    for _ in range(6):
        melody(v[1], ost, INUM['bell'])
    melody(v[1], "G4:12 | G4:6 -:6", INUM['bell'])
    drum_track(v[2], ["-..........."] * 4 + ["1...5...3..."] * 4 + ["K...5...3..."] * 4 +
               ["K...5...S.3."] * 4 + ["K.5.3.5.S.5."] * 4 + ["K.5.3.5.S.1.", "K.5.3.5.S.5.", "K.5.3.5.S.1."] + ["K...S...S..."] +
               ["K...5...S.3."] * 4 + ["K...5...3..."] * 4 +
               ["1...5...3...", "1...5...3...", "1...........", "-..........."], chs, B3, lo=43, mel=v[1])

    # ---------------- Abschnitt 7: We wish you ... (Sturm) ----------------
    for t in v:
        t.label('s7')
        t.fpt = 5
    start7 = v[0].ticks()
    v[0].cmd(0x82, 7)
    v[0].cmd(0x83, 0x48)
    chs = bars_of_chords("G | " + WW_CHORDS, B3)
    WB = "R...F...F..."
    WT = "R...R...R..."
    bass_track(v[0], ["R..........."] + ([WB] * 6 + [WT, WB]) * 3, chs, B3)
    v[1].r(8)
    ww = WW_MELODY.split('/')
    melody(v[1], ww[0], INUM['lead'])
    melody(v[1], ww[1], INUM['saw'])
    melody(v[1], ww[2], INUM['lead'])
    drum_track(v[2], ["1.3.5.3.5.3."] + ["K.3.H.3.H.3."] * 8 + ["K.3.S.3.S.3."] * 15 +
               ["K.3.S.5....."], chs, B3, lo=47, mel=v[1])
    song_len['STURM'] = v[0].ticks() - start7

    # ---------------- Abschnitt 4: Stille Nacht (Kugel, Karaoke) ----------------
    # Begleitung wie im Original mit Gitarre: zerlegte Akkorde in Achteln.
    for t in v:
        t.label('s4')
        t.fpt = 9      # ruhig: ein Takt gut 2 Sekunden
    v[0].cmd(0x82, 4)
    v[0].cmd(0x83, 0x14)
    chs = bars_of_chords(SN_CHORDS, B3)
    bass_track(v[0], ["R..........."] * 10 + ["R.....R.....", "R..........."], chs, B3, ins='sbass')
    for (syl, notes) in SN_V1:
        for (nm, t) in notes:
            v[1].n(note(nm), INUM['flute'], t)
    drum_track(v[2], ["1.3.5.3.5.3."] * 11 + ["1.3.5.1....."], chs, B3, lo=40, tone_ins='harp', mel=v[1])
    # zweite Strophe: einen Ganzton hoeher, mit sanftem Beat, etwas zuegiger
    for t in v:
        t.label('s6')
        t.fpt = 8
    v[0].cmd(0x82, 6)      # eigene Szene: Heilige Nacht
    v[0].cmd(0x83, 0x30)
    bass_track(v[0], ["R.....F....."] * 10 + ["R.....R.....", "R..........."], chs, B3, transpose=2)
    for (syl, notes) in SN_V2:
        for (nm, t) in notes:
            v[1].n(note(nm) + 2 + 12, INUM['lead'], t)
    drum_track(v[2], ["K.3.5.H.3.5."] * 11 + ["K.3.5.1....."], chs, B3, transpose=2, lo=45, mel=v[1])

    # ---------------- Abschnitt 5: Finale (Jingle Bells in D) ----------------
    for t in v:
        t.label('s5')
        t.fpt = TICK
    v[0].cmd(0x82, 5)
    v[0].cmd(0x83, 0x60)
    chs = bars_of_chords(JB_CHORDS + " | C | C", B4)     # wird nach D transponiert
    bass_track(v[0], [QB] * 8 + ["R.r.F.r.R.r.F.r."] * 8 +
               ["R...............", "R.......R...R..."], chs, B4, transpose=2)
    melody(v[1], '|'.join(jb1), INUM['saw'], transpose=2)
    melody(v[1], '|'.join(jb2), INUM['lead'], transpose=2)
    melody(v[1], "D6:16 | D6:8 -:8", INUM['lead'], transpose=0)
    full = "K.3.S.5.K.3.S.5."
    busy = "K.3.S.5.K.K.S.5."
    drum_track(v[2], ["C.3.S.5.K.3.S.5."] + [full] * 6 + ["K.3.S.5.K...S.S."] + [busy] * 7 +
               ["K.3.S.5.S...T.T.", "C...5...3...5...", "K.......S.S.K..."], chs, B4,
               transpose=2, lo=50, mel=v[1])

    lens = [t.ticks() for t in v]
    assert len(set(lens)) == 1, lens
    for i, t in enumerate(v):
        t.ev.append(('c', [0xFF]))
        t.ev.append(('jump', 'loop'))

    k_texts, k_syl, k_map = karaoke([SN_V1, SN_V2])
    return v, (k_texts, k_syl, k_map), lens[0]


def encode(track, vi):
    """Erzeugt ACME-Quelltext fuer eine Stimme."""
    lines = []
    cur = []
    ins = None
    dur = None

    def flush():
        if cur:
            lines.append("    !byte " + ",".join("$%02x" % b for b in cur))
            del cur[:]

    for e in track.ev:
        if e[0] == 'label':
            flush()
            ins = None
            dur = None
            lines.append("mus_v%d_%s:" % (vi, e[1]))
        elif e[0] == 'jump':
            flush()
            lines.append("    !word mus_v%d_%s" % (vi, e[1]))
        elif e[0] == 'c':
            cur.extend(e[1])
        else:
            frames = e[-1]
            first = True
            while frames > 0:
                chunk = min(frames, 240)
                if chunk != dur:
                    cur.extend([0x80, chunk])
                    dur = chunk
                if e[0] == 'n':
                    if first:
                        if e[2] != ins:
                            cur.extend([0x81, e[2]])
                            ins = e[2]
                        assert 0 <= e[1] < 96, e
                        cur.append(e[1])
                    else:
                        cur.append(0x61)
                else:
                    cur.append(0x60 if first else 0x61)
                first = False
                frames -= chunk
    flush()
    return "mus_v%d:\n" % vi + "\n".join(lines) + "\n"


def section_tables():
    lo, hi = [], []
    for vi in range(3):
        for sec in range(16):
            name = "mus_v%d_s%d" % (vi, sec if sec < 9 else 0)
            lo.append("<" + name)
            hi.append(">" + name)
    return "mus_sec_lo: !byte %s\nmus_sec_hi: !byte %s\n" % (",".join(lo), ",".join(hi))


def instrument_tables():
    wt_wave, wt_note = [], []
    rows = {k: [] for k in ('ad', 'sr', 'wt', 'pw', 'pws', 'vdel', 'vshift', 'vspd', 'fenv', 'flags')}
    for ins in INSTRUMENTS:
        start = len(wt_wave)
        for (w, n) in ins.wt:
            wt_wave.append(w)
            if isinstance(n, tuple):
                wt_note.append(0x80 | n[1])
            else:
                wt_note.append(n & 0x7f)
        wt_wave.append(0xFF)
        wt_note.append(start + ins.loop)
        rows['ad'].append(ins.ad)
        rows['sr'].append(ins.sr)
        rows['wt'].append(start)
        rows['pw'].append(ins.pw)
        rows['pws'].append(ins.pws)
        rows['vdel'].append(ins.vdel)
        rows['vshift'].append(ins.vshift)
        rows['vspd'].append(ins.vspd)
        rows['fenv'].append(ins.fenv)
        rows['flags'].append(ins.flags)
    assert len(wt_wave) < 256
    out = []
    for k, vals in rows.items():
        out.append("ins_%s: !byte %s" % (k, ",".join("$%02x" % x for x in vals)))
    for i, ins in enumerate(INSTRUMENTS):
        if ins.name in ('dkick', 'dsnare', 'dhat'):
            out.append("WT_%s = %d" % (ins.name.upper(), rows['wt'][i]))
    out.append("wt_wave: !byte %s" % ",".join("$%02x" % x for x in wt_wave))
    out.append("wt_note: !byte %s" % ",".join("$%02x" % x for x in wt_note))
    return "\n".join(out) + "\n"


def freq_table():
    lo, hi = [], []
    for n in range(96):
        f = 440.0 * 2 ** ((n - 57) / 12.0)
        v = int(round(f * 16777216 / 985248.0))
        v = min(v, 0xFFFF)
        lo.append(v & 0xff)
        hi.append(v >> 8)
    return ("freq_lo: !byte %s\nfreq_hi: !byte %s\n" %
            (",".join("$%02x" % x for x in lo), ",".join("$%02x" % x for x in hi)))
