# -*- coding: utf-8 -*-
"""Trommel-Aufnahmen fuer die vierte Stimme (Lautstaerkeregister $d418).

Ein Byte je Abtastwert: $1x = Tiefpass-Modus + Lautstaerke x, $ff = Ende.
In Ruhe steht die Lautstaerke auf 15. Jede Trommel beginnt und endet dort,
damit es nicht knackt; die Musik duckt sich unter dem Schlag etwas weg.
"""
import math
import random

RATE = 985248 / 252.0           # ein Wert alle 4 Rasterzeilen


def render(length, amp, env, wave):
    out = []
    for i in range(int(length * RATE)):
        t = i / RATE
        e = min(1.0, (i + 1) / 4.0) * env(t) * amp
        v = 15 - e * (1 - wave(t, i))
        out.append(0x10 | max(0, min(15, int(round(v)))))
    return out + [0x1F, 0xFF]


def samples():
    rnd = random.Random(64)
    noise = [rnd.uniform(-1, 1) for _ in range(2000)]
    # Kick: Ton faellt von 170 auf 48 Hz
    phase = [0.0]
    for i in range(2000):
        phase.append(phase[-1] + (48 + 122 * math.exp(-i / RATE / 0.022)) / RATE)
    kick = render(0.17, 7.5, lambda t: math.exp(-t / 0.075) * min(1, (0.17 - t) / 0.03),
                  lambda t, i: math.sin(2 * math.pi * phase[i]))
    # Snare: Fell (185 Hz) und Teppich (Rauschen)
    snare = render(0.13, 6.2, lambda t: math.exp(-t / 0.04) * min(1, (0.13 - t) / 0.03),
                   lambda t, i: 0.45 * math.sin(2 * math.pi * 185 * t) * math.exp(-t / 0.03)
                   + 0.65 * noise[i])
    # Schellen: nur ein kurzes helles Rascheln
    hat = render(0.045, 2.6, lambda t: math.exp(-t / 0.018),
                 lambda t, i: 0.9 * (noise[i] - noise[i - 1]) / 1.4)
    return kick, snare, hat


def build():
    out = []
    for name, data in zip(('kick', 'snare', 'hat'), samples()):
        out.append('digi_%s:' % name)
        for i in range(0, len(data), 24):
            out.append('    !byte ' + ','.join('$%02x' % b for b in data[i:i + 24]))
    return '\n'.join(out) + '\n'
