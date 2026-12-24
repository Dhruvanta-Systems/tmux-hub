#!/usr/bin/env python3
"""Draw the tmux-hub logo as a PNG with only the standard library.

The mark: a rounded tile in a deep indigo-to-violet gradient. On the left, a stack of
three session bars (one lit amber = the session on screen); on the right, a terminal pane
with a teal prompt chevron and cursor. Re-run to regenerate:
    python3 make-logo.py tmux-hub.png [size]     (or tmux-hub.ico 256 for the shortcut)
"""
import math
import struct
import sys
import zlib


def rrect(px, py, x0, y0, x1, y1, r):
    """Signed distance to a rounded rectangle (negative inside)."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    dx, dy = abs(px - cx) - hx, abs(py - cy) - hy
    out = math.hypot(max(dx, 0), max(dy, 0))
    return out + min(max(dx, dy), 0) - r


def seg(px, py, ax, ay, bx, by, w):
    """Signed distance to a thick line segment."""
    vx, vy, wx, wy = bx - ax, by - ay, px - ax, py - ay
    t = max(0.0, min(1.0, (wx * vx + wy * vy) / (vx * vx + vy * vy)))
    return math.hypot(wx - vx * t, wy - vy * t) - w


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


TOP, BOTTOM = (40, 30, 92), (12, 14, 38)        # violet -> deep indigo
PANE, PANE_EDGE = (8, 10, 24), (70, 78, 140)
BAR, LIT, TEAL = (84, 96, 168), (255, 184, 64), (64, 224, 200)


def shade(u, v):
    """Colour and alpha at unit coordinates (0..1)."""
    if rrect(u, v, 0.02, 0.02, 0.98, 0.98, 0.22) > 0:
        return (0, 0, 0), 0.0
    t = (u + v) / 2
    col = mix(TOP, BOTTOM, t)
    # session list
    for i, y in enumerate((0.27, 0.44, 0.61)):
        if rrect(u, v, 0.14, y, 0.36, y + 0.11, 0.04) < 0:
            col = LIT if i == 1 else BAR
    # terminal pane
    d = rrect(u, v, 0.43, 0.24, 0.87, 0.76, 0.06)
    if d < 0:
        col = PANE_EDGE if d > -0.018 else PANE
        if seg(u, v, 0.52, 0.40, 0.60, 0.47, 0.024) < 0 or seg(u, v, 0.60, 0.47, 0.52, 0.54, 0.024) < 0:
            col = TEAL
        if rrect(u, v, 0.64, 0.56, 0.78, 0.60, 0.015) < 0:
            col = TEAL
    return col, 1.0


def render(size, ss=3):
    rows = []
    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            acc, alpha = [0.0, 0.0, 0.0], 0.0
            for sy in range(ss):
                for sx in range(ss):
                    c, a = shade((x + (sx + 0.5) / ss) / size, (y + (sy + 0.5) / ss) / size)
                    alpha += a
                    for i in range(3):
                        acc[i] += c[i] * a
            n = ss * ss
            if alpha:
                row += bytes(int(acc[i] / alpha) for i in range(3)) + bytes([int(255 * alpha / n)])
            else:
                row += b"\0\0\0\0"
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(kind, data):
        body = kind + data
        return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body))

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "tmux-hub.png"
    size = int(sys.argv[2]) if len(sys.argv) > 2 else 128
    png = render(size)
    if out.endswith(".ico"):  # an .ico may hold one PNG image (Vista+); size byte 0 means 256
        b = size if size < 256 else 0
        png = struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHII", b, b, 0, 0, 1, 32, len(png), 22) + png
    with open(out, "wb") as f:
        f.write(png)
