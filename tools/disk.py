# -*- coding: utf-8 -*-
"""Schreibt ein D64-Diskettenabbild. Der Sektorabstand (Interleave) ist je
Datei waehlbar: so ist der naechste Sektor genau dann unter dem Lesekopf,
wenn der Schnelllader mit dem vorigen fertig ist."""


def sectors(t):
    return 21 if t < 18 else 19 if t < 25 else 18 if t < 31 else 17


def petscii(s):
    return bytes(0xA0 if c == '~' else ord(c.upper()) for c in s)


def build(path, title, disk_id, files):
    """files: Liste (Name, Bytes, Interleave)"""
    off = {}
    pos = 0
    for t in range(1, 36):
        off[t] = pos
        pos += sectors(t) * 256
    img = bytearray(pos)
    free = {t: [True] * sectors(t) for t in range(1, 36)}
    free[18][0] = free[18][1] = False

    def put(t, s, data):
        img[off[t] + s * 256: off[t] + s * 256 + len(data)] = data

    # Spuren: vom Verzeichnis nach aussen, damit der Kopf wenig wandert
    order = list(range(17, 0, -1)) + list(range(19, 36))
    entries = []
    for name, data, gap in files:
        chain = []
        blocks = [data[i:i + 254] for i in range(0, len(data), 254)]
        s = 0
        for _ in blocks:
            while not any(free[order[0]]):
                order.pop(0)
                s = (s + 4) % 17        # Zeit fuer den Spurwechsel
            t = order[0]
            n = sectors(t)
            s %= n
            while not free[t][s]:
                s = (s + 1) % n
            free[t][s] = False
            chain.append((t, s))
            s += gap
        for k, b in enumerate(blocks):
            link = chain[k + 1] if k + 1 < len(blocks) else (0, len(b) + 1)
            put(*chain[k], bytes(link) + b)
        e = bytearray(32)
        e[2] = 0x82
        e[3], e[4] = chain[0]
        e[5:21] = petscii(name).ljust(16, b'\xa0')
        e[30], e[31] = len(blocks) & 255, len(blocks) >> 8
        entries.append(e)
    assert len(entries) <= 8
    d = bytearray(256)
    for i, e in enumerate(entries):
        d[i * 32: i * 32 + 32] = e
    d[0], d[1] = 0, 255
    put(18, 1, d)
    b = bytearray(256)
    b[0], b[1], b[2] = 18, 1, 0x41
    for t in range(1, 36):
        bits = sum(1 << i for i, f in enumerate(free[t]) if f)
        b[4 * t: 4 * t + 4] = bytes((sum(free[t]), bits & 255, bits >> 8 & 255, bits >> 16 & 255))
    b[0x90:0xAB] = b'\xa0' * 27
    b[0x90:0xA0] = petscii(title).ljust(16, b'\xa0')
    b[0xA2:0xA4] = petscii(disk_id)
    b[0xA5:0xA7] = b'2A'
    put(18, 0, b)
    with open(path, 'wb') as f:
        f.write(img)
    return sum(sum(v) for t, v in free.items() if t != 18)
