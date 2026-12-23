# -*- coding: utf-8 -*-
"""Einfacher Packer (LZ) fuer die Hauptdatei. Gegenstueck: src/boot.asm

  0lllllll             l+1 Bytes unveraendert
  10llllll dd          l+2 Bytes noch einmal, Abstand 1..255
  11llllll dd DD       l+3 Bytes noch einmal, Abstand 16 Bit (0 = Ende)
"""


def pack(data):
    n = len(data)
    best = []                       # je Stelle: laengster Treffer nah / fern
    heads = {}
    prev = [-1] * n
    for i in range(n):
        near = far = (0, 0)
        if i + 2 <= n:
            for d in range(1, min(i, 255) + 1):
                if data[i - d] != data[i] or (near[0] and i + near[0] < n and
                                              data[i - d + near[0]] != data[i + near[0]]):
                    continue
                k = 1
                while k < 65 and i + k < n and data[i - d + k] == data[i + k]:
                    k += 1
                if k > near[0]:
                    near = (k, d)
        key = bytes(data[i:i + 4])
        if len(key) == 4:
            j = heads.get(key, -1)
            tries = 0
            while j >= 0 and tries < 400:
                k = 4
                while k < 66 and i + k < n and data[j + k] == data[i + k]:
                    k += 1
                if k > far[0]:
                    far = (k, i - j)
                j = prev[j]
                tries += 1
            prev[i] = heads.get(key, -1)
            heads[key] = i
        best.append((near, far))
    cost = [0] * (n + 1)
    step = [None] * n
    for i in range(n - 1, -1, -1):
        near, far = best[i]
        c, s = 1 << 30, None
        for k in range(1, min(128, n - i) + 1):
            v = cost[i + k] + 1 + k
            if v < c:
                c, s = v, ('l', k)
        for k in range(2, near[0] + 1):
            v = cost[i + k] + 2
            if v < c:
                c, s = v, ('n', k, near[1])
        for k in range(3, far[0] + 1):
            v = cost[i + k] + 3
            if v < c:
                c, s = v, ('f', k, far[1])
        cost[i], step[i] = c, s
    out = bytearray()
    i = 0
    while i < n:
        s = step[i]
        if s[0] == 'l':
            out.append(s[1] - 1)
            out += data[i:i + s[1]]
        elif s[0] == 'n':
            out += bytes((0x80 | (s[1] - 2), s[2]))
        else:
            out += bytes((0xC0 | (s[1] - 3), s[2] & 255, s[2] >> 8))
        i += s[1]
    out += bytes((0xC0, 0, 0))
    assert unpack(out) == bytes(data)
    return bytes(out)


def unpack(p):
    out = bytearray()
    i = 0
    while True:
        c = p[i]
        i += 1
        if c < 128:
            out += p[i:i + c + 1]
            i += c + 1
            continue
        k, d = (c & 63) + 2, p[i]
        i += 1
        if c & 64:
            k += 1
            d |= p[i] << 8
            i += 1
            if d == 0:
                return bytes(out)
        for _ in range(k):
            out.append(out[-d])
