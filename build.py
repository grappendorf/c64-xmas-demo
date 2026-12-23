#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Baut die XMAS64-Demo: Daten erzeugen, assemblieren, D64 packen.

  python3 build.py            -> xmas64.prg + xmas64.d64
  python3 build.py --scene 3  -> Demo startet direkt bei Szene 3 (zum Testen)
"""
import argparse
import glob
import hashlib
import math
import os
import random
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(ROOT, 'tools'))

import gfx      # noqa: E402
import music    # noqa: E402
import copper   # noqa: E402
import digi     # noqa: E402
import disk     # noqa: E402
import pack     # noqa: E402
import picture  # noqa: E402
import storm    # noqa: E402

GEN = os.path.join(ROOT, 'gen')


def hexbytes(data, per=32):
    data = list(data)
    out = []
    for i in range(0, len(data), per):
        out.append("    !byte " + ",".join("$%02x" % (b & 0xff) for b in data[i:i + per]))
    return "\n".join(out)


def table(label, data):
    return "%s:\n%s\n" % (label, hexbytes(data))


def scr(text):
    """ASCII -> Bildschirmcode (Grossbuchstaben-Zeichensatz)."""
    out = []
    for ch in text:
        o = ord(ch)
        if 'A' <= ch <= 'Z':
            out.append(o - 64)
        elif ch == '@':
            out.append(0)
        elif 32 <= o <= 63:
            out.append(o)
        elif ch == '[':
            out.append(27)
        elif ch == ']':
            out.append(29)
        else:
            out.append(32)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--scene', type=int, default=0)
    ap.add_argument('--gap', type=int, default=5, help='Sektorabstand fuer den Schnelllader')
    args = ap.parse_args()
    os.makedirs(GEN, exist_ok=True)
    rng = random.Random(1982)
    out = []
    blobs = []      # nur beim Start gebraucht, danach Platz fuer Nachgeladenes

    # ---------------- Grafik ----------------
    cs0 = gfx.build_cs0()
    cs1, v_scr, v_col, wins, v_conf = gfx.build_village(rng)
    tb = gfx.build_tree_and_bauble(rng)
    ls = gfx.build_landscape(rng)
    sprites, snames = gfx.build_sprites()
    night = gfx.build_night(random.Random(7), tb['cs4'], cs0)
    print("Heilige Nacht: Konflikte %d, Sterne %d, Strahl %d, Feuer %d" % (
        night['conflicts'], len(night['stars']), len(night['beam']), len(night['fire'])))
    print("Zeichen belegt: cs0=%d cs1=%d (Konflikte %d) cs2=%d (Baum %d, Konflikte %d) cs3=%d" % (
        cs0.used(), cs1.used(), v_conf, tb['cs'].used(), tb['tree_used'], tb['conflicts'],
        ls['cs'].used()))
    print("cs4 (Kugel) = %d" % tb['cs4'].used())
    assert not any(cs0.blob()[-256:]), 'Platz fuer zwei Sturm-Buchstaben belegt'

    for name, idx in snames.items():
        out.append("SPR_%s = $%02x" % (name.upper(), 0x40 + idx))
    for name in ('CH_BLIZ_A', 'CH_BLIZ_B', 'CH_FULL', 'CH_SNOW_NA', 'CH_SNOW_NB', 'CH_SNOW_FA',
                 'CH_SNOW_FB', 'CH_EMPTY', 'CH_BLOCK', 'CH_IBLOCK', 'CH_LUMP', 'CH_GROUND',
                 'CH_STAR1', 'CH_STAR2', 'CH_STRING'):
        out.append("%s = %d" % (name, getattr(gfx, name)))
    out.append("CH_CAP_L = %d\nCH_CAP_M = %d\nCH_CAP_R = %d\nCH_CAP_T = %d" % tb['caps'])
    out.append("START_SCENE = %d" % args.scene)
    with open(os.path.join(GEN, 'test.asm'), 'w') as f:
        f.write("DISK_SCENE = 1\n" if args.scene >= 7 else "")

    blobs.append(table("cs0_blob", cs0.blob()))
    blobs.append(table("cs1_blob", cs1.blob()))
    blobs.append(table("cs2_blob", tb['cs'].blob()))
    blobs.append(table("cs3_blob", ls['cs'].blob()))
    blobs.append(table("cs4_blob", tb['cs4'].blob()[:1536 - 8]))
    blobs.append(table("sprite_blob", sprites))

    # Szene 1: Dorf
    out.append(table("village_scr", v_scr))
    out.append(table("village_col", v_col))
    out.append("WIN_COUNT = %d" % len(wins))
    out.append(table("win_lo", [w & 0xff for w in wins]))
    out.append(table("win_hi", [(w >> 8) + 0xd8 for w in wins]))

    # Szene 2: Baum
    out.append(table("tree_back_scr", tb['back_scr']))
    out.append(table("tree_back_col", tb['back_col']))
    out.append(table("tree_scr", tb['tree_scr']))
    out.append(table("tree_col", tb['tree_col']))
    lights = tb['lights']
    out.append("LIGHT_COUNT = %d" % len(lights))
    out.append(table("light_lo", [l[0] & 0xff for l in lights]))
    out.append(table("light_hi", [(l[0] >> 8) + 0xd8 for l in lights]))
    out.append(table("light_param", [l[1] for l in lights]))
    out.append(table("light_band", [l[2] for l in lights]))
    out.append(table("light_diag", [l[3] for l in lights]))

    # Szene 4: Kugel. Karte Zeilen 0..20, Spalten 0..39 (Mitte bei Spalte 20)
    bmap = [32] * (21 * 40)
    for (r, c), code in tb['bauble'].items():
        bmap[r * 40 + c] = code
    bmap[0 * 40 + 19] = gfx.CH_STRING
    bmap[1 * 40 + 18] = tb['caps'][0]
    bmap[1 * 40 + 19] = tb['caps'][1]
    bmap[1 * 40 + 20] = tb['caps'][2]
    out.append(table("bauble_map", bmap))
    shade = []
    for r in range(2, 21):
        for c in range(9, 31):
            shade.append(tb['shade'].get((r, c), 0))
    out.append(table("bauble_shade", shade))

    # Szene 6: Heilige Nacht
    out.append(table("night_scr", night['scr']))
    out.append(table("night_col", night['col']))
    out.append("NSTAR_COUNT = %d" % len(night['stars']))
    out.append(table("nstar_lo", [o & 0xff for o in night['stars']]))
    out.append(table("nstar_hi", [(o >> 8) + 0xd8 for o in night['stars']]))
    out.append("NBEAM_COUNT = %d" % len(night['beam']))
    out.append(table("nbeam_lo", [b[0] & 0xff for b in night['beam']]))
    out.append(table("nbeam_hi", [(b[0] >> 8) + 0xd8 for b in night['beam']]))
    out.append(table("nbeam_row", [b[1] for b in night['beam']]))
    out.append("NFIRE_COUNT = %d" % len(night['fire']))
    out.append(table("nfire_lo", [o & 0xff for o in night['fire']]))
    out.append(table("nfire_hi", [(o >> 8) + 0xd8 for o in night['fire']]))

    # Szene 3: Landschaft
    bands = ls['bands']
    for key in 'ABCD':
        rows = bands[key]
        flat = []
        for row in rows:
            flat += row
        out.append(table("land_%s" % key.lower(), flat))
    sky = []
    for row in ls['sky']:
        sky += row
    out.append(table("land_sky", sky))
    out.append("LSTAR_COUNT = %d" % len(ls['stars']))
    out.append(table("lstar_lo", [s & 0xff for s in ls['stars']]))
    out.append(table("lstar_hi", [(s >> 8) + 0xd8 for s in ls['stars']]))

    # ---------------- Musik ----------------
    tracks, (k_texts, k_syl, k_map), total_ticks = music.build_song()
    mus = []
    for i, t in enumerate(tracks):
        mus.append(music.encode(t, i))
    mus.append(music.section_tables())
    mus.append(music.instrument_tables())
    mus.append(music.freq_table())
    with open(os.path.join(GEN, 'music.asm'), 'w') as f:
        f.write("\n".join(mus))
    secs = total_ticks / 50.0
    print("Musik: %d Frames = %.1f Sekunden" % (total_ticks, secs))

    # Karaoke
    ktext = []
    for t in k_texts:
        ktext += scr(t.ljust(40))
    out.append("KLINES = %d" % len(k_texts))
    out.append(table("kar_text", ktext))
    out.append(table("kar_line", [s[0] for s in k_syl]))
    out.append(table("kar_col", [s[1] for s in k_syl]))
    out.append(table("kar_len", [s[2] for s in k_syl]))
    out.append("KNOTES = %d" % len(k_map))
    out.append("KNOTES1 = %d" % sum(len(n) for (_, n) in music.SN_V1))
    out.append(table("kar_map", k_map))

    # ---------------- Texte ----------------
    s1 = ("        ***  XMAS64  ***   A CHRISTMAS DEMO FOR THE GOOD OLD BREADBIN ...   "
          "GRAB SOME COOKIES AND A MUG OF MULLED WINE, SIT BACK AND RELAX ...   "
          "THREE SID VOICES, A 6510 AT ONE MEGAHERTZ AND A WHOLE LOT OF SNOW ...   "
          "THE LIGHTS ARE STILL ON IN THIS VILLAGE - AND UP THERE BY THE MOON ... DID YOU SEE THAT?   "
          "GREETINGS TO EVERYONE WHO STILL LOVES THEIR C64!          ")
    out.append(table("text_village", scr(s1) + [0]))
    s5 = "  MERRY CHRISTMAS *** AND A HAPPY NEW YEAR 2027 ***   "
    out.append(table("text_big", scr(s5) + [0]))
    s6 = ("   CODE, GRAPHICS AND MUSIC: CLAUDE   ***   ASSEMBLED WITH ACME, TESTED IN VICE   ***   "
          "NO COOKIES WERE HARMED IN THE MAKING OF THIS DEMO   ***   "
          "THE SNOW GLOBE IS ABOUT TO BE SHAKEN AGAIN ...      ")
    out.append(table("text_credits", scr(s6) + [0]))

    # Intro-Skript: $F0 n = warten, $F1 = neue Zeile, $F3 = sofort, $F4 = tippen, $FF = Ende
    def line(t):
        return scr(t) + [0xF1]
    script = [0xF3, 0xF1]
    script += line("     **** CHRISTMAS BASIC V2026 ****")
    script += [0xF1]
    script += line("  64K COOKIE SYSTEM  38911 COOKIES FREE")
    script += [0xF1]
    script += line("READY.")
    script += [0xF4, 0xF0, 70]
    script += scr('LOAD"CHRISTMAS",8,1') + [0xF0, 25, 0xF1, 0xF3, 0xF1]
    script += line("SEARCHING FOR CHRISTMAS") + [0xF0, 50]
    script += line("LOADING") + [0xF0, 90]
    script += line("READY.") + [0xF4, 0xF0, 40]
    script += scr("RUN") + [0xF0, 30, 0xFF]
    out.append(table("intro_script", script))

    # Big-Text fuer das Intro
    out.append(table("intro_title1", scr("CHRISTMAS ")))
    out.append(table("intro_title2", scr("DEMO 2026 ")))

    # ---------------- Tabellen ----------------
    sine = [int(round(128 + 127 * math.sin(2 * math.pi * i / 256))) for i in range(256)]
    out.append(table("sine", sine))
    # kleine Sinus-Tabelle fuer das Plasma (0..30)
    psin = [int(round(20 + 20 * math.sin(2 * math.pi * i / 256))) for i in range(256)]
    out.append(table("psine", psin))
    # Feuerwerk: Richtungen (16 Stueck, Geschwindigkeit in 1/256 Halb-Subpixel)
    dx, dy = [], []
    for k in range(16):
        a = 2 * math.pi * k / 16
        sp = 200 if k % 2 == 0 else 140      # je Doppelbild
        dx.append(int(round(math.cos(a) * sp)) & 0xffff)
        dy.append(int(round(math.sin(a) * sp * 0.8)) & 0xffff)
    out.append(table("fw_dxlo", [d & 0xff for d in dx]))
    out.append(table("fw_dxhi", [d >> 8 for d in dx]))
    out.append(table("fw_dylo", [d & 0xff for d in dy]))
    out.append(table("fw_dyhi", [d >> 8 for d in dy]))

    # Farbtabellen fuer die Plasma-Kugel (Index 0..255 -> Helligkeitsstufe 0..15)
    ramps = [
        [9, 9, 9, 2, 2, 2, 8, 8, 8, 10, 10, 10, 7, 15, 1, 1],      # rot
        [11, 11, 11, 4, 4, 4, 14, 14, 14, 14, 3, 3, 15, 15, 1, 1],  # blau (6 = Hintergrund)
        [9, 9, 9, 9, 8, 8, 8, 10, 7, 7, 7, 15, 15, 1, 1, 1],       # gold
        [11, 11, 5, 5, 5, 5, 13, 13, 13, 13, 7, 3, 15, 1, 1, 1],   # gruen
    ]
    for i, rmp in enumerate(ramps):
        out.append(table("ctab%d" % i, [rmp[min(15, v // 16)] for v in range(256)]))

    with open(os.path.join(GEN, 'digi.asm'), 'w') as f:
        f.write(digi.build())
    with open(os.path.join(GEN, 'storm.asm'), 'w') as f:
        f.write(storm.build(snames))
    with open(os.path.join(GEN, 'bild.asm'), 'w') as f:
        f.write(picture.build_asm(GEN, music.song_len['BILD']))
    with open(os.path.join(GEN, 'copper.asm'), 'w') as f:
        f.write(copper.build())

    with open(os.path.join(GEN, 'blobs.asm'), 'w') as f:
        f.write("\n".join(blobs) + "\n")
    with open(os.path.join(GEN, 'data.asm'), 'w') as f:
        f.write("; automatisch erzeugt von build.py - nicht von Hand aendern\n")
        f.write("\n".join(out) + "\n")

    # ---------------- Assemblieren ----------------
    prg = os.path.join(ROOT, 'xmas64.prg')
    acme('main.asm', prg, 'labels.txt')
    # Adressen der Demo fuer die nachgeladenen Szenen
    with open(os.path.join(GEN, 'labels.txt')) as f, \
            open(os.path.join(GEN, 'mainsyms.asm'), 'w') as g:
        own = set(re.findall(r'^(\w+)\s*=', open(os.path.join(ROOT, 'src', 'defs.asm')).read(), re.M))
        for ln in f:
            m = re.match(r'\s*(\w+)\s*=\s*(\S+)', ln)
            if m and m.group(1) not in own and len(m.group(1)) > 1:
                g.write('%s = %s\n' % m.groups())
    boot = os.path.join(GEN, 'boot.prg')
    acme('boot.asm', boot, 'labels_boot.txt')
    # Hauptdatei gepackt: 2 Bytes Adresse (Zaehlt fuer den Lader nicht), dann
    # Zieladresse und gepackte Daten
    raw = open(prg, 'rb').read()
    packed = os.path.join(GEN, 'main.prg')
    with open(packed, 'wb') as f:
        f.write(raw[:2] + raw[:2] + packed_cached(raw[2:]))
    # ohne Schnelllader: ungepackt ueber den Kernal
    files = [(boot, 'xmas64'), (packed, 'main')]
    # (Quelle, Name auf der Diskette)
    for src, name in (('bild.asm', 'picture'), ('sturm.asm', 'storm')):
        if os.path.exists(os.path.join(ROOT, 'src', src)):
            o = os.path.join(GEN, name + '.prg')
            acme(src, o, 'labels_%s.txt' % src[:-4])
            files.append((o, name))
    files.append((prg, 'slow'))

    d64 = os.path.join(ROOT, 'xmas64.d64')
    rest = disk.build(d64, 'xmas64', '26', [
        (name, open(path, 'rb').read(), 10 if name in ('xmas64', 'slow') else args.gap)
        for path, name in files])
    for path, name in files:
        print("%-8s %6d Bytes" % (name, os.path.getsize(path)))
    print("Diskette: noch %d Bloecke frei" % rest)


def packed_cached(data):
    """Packen dauert einige Sekunden: unveraenderte Daten nicht neu packen."""
    key = hashlib.sha1(data + open(pack.__file__, 'rb').read()).hexdigest()
    path = os.path.join(GEN, 'pack-%s.bin' % key[:16])
    if not os.path.exists(path):
        for old in glob.glob(os.path.join(GEN, 'pack-*.bin')):
            os.remove(old)
        res = pack.pack(data)
        with open(path, 'wb') as f:
            f.write(res)
    return open(path, 'rb').read()


def acme(src, out, labels):
    r = subprocess.run(['acme', '-f', 'cbm', '-o', out, '-l', os.path.join(GEN, labels),
                        '-I', ROOT, os.path.join(ROOT, 'src', src)], cwd=ROOT)
    if r.returncode:
        sys.exit(r.returncode)


if __name__ == '__main__':
    main()
