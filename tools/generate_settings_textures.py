"""Generate the textures of the settings window (Options.lua), standard library only.

All files are white with the picture in the alpha channel; the Lua side tints
them with SetVertexColor:

* media/nav_<page>.tga    - 64 x 64 line icons of the pages
* media/switch_track.tga  - 64 x 32 pill, the body of a switch
* media/switch_knob.tga   - 32 x 32 disc, the knob of a switch and of the slider

Run from the repository root:  python tools/generate_settings_textures.py
"""

import math
import struct
from pathlib import Path

MEDIA = Path(__file__).resolve().parent.parent / "media"
GRID = 18.0  # the icons are drawn on an 18 x 18 grid
ICON = 64
STROKE = 1.5


def write_tga(name, width, height, alpha):
    """32 bit uncompressed, top-left origin. alpha: function (x, y) -> 0..1."""
    data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28))
    for y in range(height):
        for x in range(width):
            data += bytes((255, 255, 255, max(0, min(255, round(alpha(x + 0.5, y + 0.5) * 255)))))
    (MEDIA / name).write_bytes(data)


def segment(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    length = dx * dx + dy * dy
    t = 0 if length == 0 else max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / length))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def arc(cx, cy, r, start, end, steps=40):
    """Points on a circle, degrees clockwise from the right."""
    out = []
    for i in range(steps + 1):
        a = math.radians(start + (end - start) * i / steps)
        out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def dot(x, y):
    return [(x, y), (x + 0.01, y)]


# Page key -> polylines on the 18 x 18 grid.
ICONS = {
    "look": [
        arc(9, 9, 6.8, 90, 360) + [(15.8, 9), (15.2, 10.6), (13.8, 11.4), (11.2, 11.4), (10, 12.4), (10.2, 14), (9, 15.8)],
        dot(5.6, 9.4),
        dot(7, 5.9),
        dot(11, 5.9),
    ],
    "window": [[(2.5, 3.5), (15.5, 3.5), (15.5, 14.5), (2.5, 14.5), (2.5, 3.5)], [(2.5, 7), (15.5, 7)]],
    "warnings": [[(9, 2.5), (16, 15), (2, 15), (9, 2.5)], [(9, 7), (9, 10.6)], dot(9, 12.8)],
    "flights": [[(2, 10), (16, 4), (11, 16), (8.5, 11.5), (2, 10)], [(8.5, 11.5), (16, 4)]],
    "items": [[(4, 6), (14, 6), (15, 15.5), (3, 15.5), (4, 6)], [(6.5, 6)] + arc(9, 5.4, 2.5, 180, 360) + [(11.5, 6)]],
    "values": [[(3, 15), (3, 9)], [(7, 15), (7, 4)], [(11, 15), (11, 11)], [(15, 15), (15, 6)]],
    "other": [dot(4, 9), dot(9, 9), dot(14, 9)],
    "stats": [arc(9, 9, 6.8, 0, 360), [(9, 5), (9, 9), (12, 11)]],
}


def icon(lines, extra):
    scale = ICON / GRID

    def alpha(x, y):
        gx, gy = x / scale, y / scale
        best = min(segment(gx, gy, *line[i], *line[i + 1]) for line in lines for i in range(len(line) - 1))
        return 0.5 + (STROKE / 2 + extra - best) * scale

    return alpha


def pill(width, height):
    r = height / 2

    def alpha(x, y):
        return 0.5 + (r - 0.5 - segment(x, y, r, r, width - r, r))

    return alpha


for key, lines in ICONS.items():
    write_tga(f"nav_{key}.tga", ICON, ICON, icon(lines, 0.35 if key == "other" else 0))
write_tga("switch_track.tga", 64, 32, pill(64, 32))
write_tga("switch_knob.tga", 32, 32, pill(32, 32))
