"""Generate the textures of the glass skins (Skins.lua), standard library only.

All files are white with the picture in the alpha channel; the Lua side tints
them with SetVertexColor:

* media/skin_haze.tga  - soft clouds, seamless in both directions
* media/skin_veins.tga - thin bright veins (ice, plasma), seamless
* media/skin_flame.tga - veins stretched upwards (fire), seamless
* media/skin_spark.tga - soft round dot
* media/skin_sheen.tga - slanted streak of light

Run from the repository root:  python tools/generate_skin_textures.py
"""

import math
import random
import struct
from pathlib import Path

SIZE = 256
MEDIA = Path(__file__).resolve().parent.parent / "media"


def write_tga(name, width, height, alpha):
    """32 bit uncompressed, top-left origin. alpha: rows of 0..1."""
    data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28))
    for row in alpha:
        for value in row:
            data += bytes((255, 255, 255, max(0, min(255, round(value * 255)))))
    (MEDIA / name).write_bytes(data)


def lattice(seed, cells_x, cells_y):
    """Periodic smooth noise -1..1 as a SIZE x SIZE field (gradient noise)."""
    rng = random.Random(seed)
    grads = [[rng.uniform(0, 2 * math.pi) for _ in range(cells_x)] for _ in range(cells_y)]
    vectors = [[(math.cos(a), math.sin(a)) for a in row] for row in grads]

    def axis(cells):
        out = []
        for i in range(SIZE):
            pos = i * cells / SIZE
            cell = int(pos)
            t = pos - cell
            out.append((cell, (cell + 1) % cells, t, t * t * t * (t * (t * 6 - 15) + 10)))
        return out

    xs, ys = axis(cells_x), axis(cells_y)
    field = []
    for y0, y1, ty, sy in ys:
        top, bottom = vectors[y0], vectors[y1]
        row = []
        for x0, x1, tx, sx in xs:
            a, b, c, d = top[x0], top[x1], bottom[x0], bottom[x1]
            n0 = a[0] * tx + a[1] * ty
            n1 = b[0] * (tx - 1) + b[1] * ty
            n2 = c[0] * tx + c[1] * (ty - 1)
            n3 = d[0] * (tx - 1) + d[1] * (ty - 1)
            upper = n0 + sx * (n1 - n0)
            row.append(1.5 * (upper + sy * (n2 + sx * (n3 - n2) - upper)))
        field.append(row)
    return field


def octaves(seed, cells_x, cells_y, count, ridged):
    total = [[0.0] * SIZE for _ in range(SIZE)]
    weight = 1.0
    for octave in range(count):
        field = lattice(seed + octave, cells_x << octave, cells_y << octave)
        for target, row in zip(total, field):
            for i, value in enumerate(row):
                target[i] += weight * ((1 - abs(value)) ** 6 if ridged else value)
        weight *= 0.5
    low = min(min(row) for row in total)
    high = max(max(row) for row in total)
    return [[(v - low) / (high - low) for v in row] for row in total]


def shaped(field, low, power):
    return [[max(0.0, (v - low) / (1 - low)) ** power for v in row] for row in field]


def main():
    write_tga("skin_haze.tga", SIZE, SIZE, shaped(octaves(11, 2, 2, 4, False), 0.25, 1.4))
    write_tga("skin_veins.tga", SIZE, SIZE, shaped(octaves(23, 3, 3, 3, True), 0.3, 2.2))
    write_tga("skin_flame.tga", SIZE, SIZE, shaped(octaves(37, 6, 2, 3, True), 0.3, 2.0))

    spark = 32
    rows = []
    for y in range(spark):
        row = []
        for x in range(spark):
            d = math.hypot(x + 0.5 - spark / 2, y + 0.5 - spark / 2) / (spark / 2)
            row.append(max(0.0, 1 - d) ** 2.2)
        rows.append(row)
    write_tga("skin_spark.tga", spark, spark, rows)

    width, height = 128, 128
    rows = []
    for y in range(height):
        centre = width * (0.72 - 0.44 * y / (height - 1))
        rows.append([math.exp(-(((x - centre) / 11) ** 2)) for x in range(width)])
    write_tga("skin_sheen.tga", width, height, rows)


if __name__ == "__main__":
    main()
