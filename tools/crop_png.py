#!/usr/bin/env python3
"""裁剪并最近邻放大 PNG（纯标准库，仅支持 8bit RGB/RGBA 非隔行）。"""
import struct
import sys
import zlib


def read_png(path):
    raw = open(path, "rb").read()
    assert raw[:8] == b"\x89PNG\r\n\x1a\n"
    pos = 8
    idat = b""
    w = h = bd = ct = 0
    while pos < len(raw):
        ln = struct.unpack_from(">I", raw, pos)[0]
        tag = raw[pos + 4:pos + 8]
        data = raw[pos + 8:pos + 8 + ln]
        if tag == b"IHDR":
            w, h, bd, ct, _, _, il = struct.unpack(">IIBBBBB", data)
            assert bd == 8 and ct in (2, 6) and il == 0, (bd, ct, il)
        elif tag == b"IDAT":
            idat += data
        elif tag == b"IEND":
            break
        pos += 12 + ln
    ch = 3 if ct == 2 else 4
    dec = zlib.decompress(idat)
    stride = w * ch
    out = []
    prev = bytearray(stride)
    p = 0
    for _ in range(h):
        f = dec[p]
        line = bytearray(dec[p + 1:p + 1 + stride])
        p += 1 + stride
        if f == 1:
            for i in range(ch, stride):
                line[i] = (line[i] + line[i - ch]) & 255
        elif f == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif f == 3:
            for i in range(stride):
                a = line[i - ch] if i >= ch else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 255
        elif f == 4:
            for i in range(stride):
                a = line[i - ch] if i >= ch else 0
                b = prev[i]
                c = prev[i - ch] if i >= ch else 0
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 255
        out.append(line)
        prev = line
    return w, h, ch, out


def write_png(path, w, h, ch, rows):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    ct = 2 if ch == 3 else 6
    raw = b"".join(b"\x00" + bytes(r) for r in rows)
    body = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0))
    body += chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b"")
    open(path, "wb").write(body)


def main():
    src, dst, x0, y0, cw, chh, scale = sys.argv[1], sys.argv[2], *map(int, sys.argv[3:8])
    w, h, ch, rows = read_png(src)
    x0, y0 = max(0, x0), max(0, y0)
    cw, chh = min(cw, w - x0), min(chh, h - y0)
    out = []
    for y in range(chh):
        src_row = rows[y0 + y]
        line = bytearray()
        for x in range(cw):
            px = src_row[(x0 + x) * ch:(x0 + x) * ch + ch]
            line += px * scale
        for _ in range(scale):
            out.append(bytearray(line))
    write_png(dst, cw * scale, chh * scale, ch, out)
    print("wrote", dst, cw * scale, "x", chh * scale)


if __name__ == "__main__":
    main()
