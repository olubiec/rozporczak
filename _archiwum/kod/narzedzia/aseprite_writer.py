"""Minimal .aseprite writer (RGBA, layers, cels, tags, palette).

Follows the official spec:
https://github.com/aseprite/aseprite/blob/main/docs/ase-file-specs.md
"""
import struct
import zlib

import numpy as np


def _string(s):
    b = s.encode("utf-8")
    return struct.pack("<H", len(b)) + b


def _chunk(kind, data):
    return struct.pack("<IH", len(data) + 6, kind) + data


def _layer(name):
    return _chunk(0x2004, struct.pack("<HHHHHHB3x", 3, 0, 0, 0, 0, 0, 255) + _string(name))


def _cel(layer, img):
    a = img[..., 3]
    if not a.any():
        return None
    ys, xs = np.nonzero(a)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    crop = np.ascontiguousarray(img[y0:y1, x0:x1])
    data = struct.pack("<HhhBHh5x", layer, int(x0), int(y0), 255, 2, 0)
    data += struct.pack("<HH", x1 - x0, y1 - y0) + zlib.compress(crop.tobytes(), 9)
    return _chunk(0x2005, data)


def _palette(colors):
    data = struct.pack("<III8x", len(colors), 0, len(colors) - 1)
    for r, g, b, a in colors:
        data += struct.pack("<HBBBB", 0, r, g, b, a)
    return _chunk(0x2019, data)


def _tags(tags):
    data = struct.pack("<H8x", len(tags))
    for name, start, end, rgb in tags:
        data += struct.pack("<HHBH6x3Bx", start, end, 0, 0, *rgb) + _string(name)
    return _chunk(0x2018, data)


def write(path, w, h, layer_names, frames, durations_ms, tags, palette):
    """frames: list of per-frame lists of RGBA arrays (one per layer).
    tags: (name, first_frame, last_frame, (r, g, b)). palette: RGBA tuples."""
    body = b""
    for i, (layers, dur) in enumerate(zip(frames, durations_ms)):
        chunks = []
        if i == 0:
            chunks.append(_palette(palette))
            chunks += [_layer(n) for n in layer_names]
            chunks.append(_tags(tags))
        for li, img in enumerate(layers):
            c = _cel(li, img)
            if c is not None:
                chunks.append(c)
        payload = b"".join(chunks)
        n = len(chunks)
        body += struct.pack("<IHHH2xI", len(payload) + 16, 0xF1FA, min(n, 0xFFFF), int(dur), n) + payload
    header = struct.pack(
        "<IHHHHHIHIIB3xHBBhhHH84x",
        128 + len(body), 0xA5E0, len(frames), w, h, 32, 1, 100, 0, 0,
        0, len(palette), 1, 1, 0, 0, 16, 16,
    )
    assert len(header) == 128
    with open(path, "wb") as f:
        f.write(header + body)


def read_summary(path):
    """Parse back frames / layers / tags / cel count (sanity check)."""
    raw = open(path, "rb").read()
    size, magic, nframes, w, h, depth = struct.unpack_from("<IHHHHH", raw, 0)
    assert magic == 0xA5E0 and size == len(raw)
    off, layers, tags, cels, durs = 128, [], [], 0, []
    for _ in range(nframes):
        fsize, fmagic, _old, dur, nchunks = struct.unpack_from("<IHHH2xI", raw, off)
        assert fmagic == 0xF1FA
        durs.append(dur)
        p = off + 16
        for _ in range(nchunks):
            csize, kind = struct.unpack_from("<IH", raw, p)
            d = p + 6
            if kind == 0x2004:
                ln = struct.unpack_from("<H", raw, d + 16)[0]
                layers.append(raw[d + 18:d + 18 + ln].decode())
            elif kind == 0x2005:
                cw, ch = struct.unpack_from("<HH", raw, d + 16)
                px = zlib.decompress(raw[d + 20:p + csize])
                assert len(px) == cw * ch * 4
                cels += 1
            elif kind == 0x2018:
                nt = struct.unpack_from("<H", raw, d)[0]
                q = d + 10
                for _ in range(nt):
                    a, b = struct.unpack_from("<HH", raw, q)
                    q += 17
                    ln = struct.unpack_from("<H", raw, q)[0]
                    tags.append((raw[q + 2:q + 2 + ln].decode(), a, b))
                    q += 2 + ln
            p += csize
        assert p == off + fsize
        off += fsize
    assert off == len(raw)
    return {"size": (w, h), "depth": depth, "frames": nframes, "layers": layers,
            "tags": tags, "cels": cels, "durations": durs}
