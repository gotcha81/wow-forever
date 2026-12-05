"""Generate CleanFrame's own bar textures as uncompressed 32-bit TGA files.

All art is drawn from scratch here (simple greyscale shading), so no third-party
artwork is shipped. The textures are white/grey so the game can tint them with
the bar colour (class colour, power colour, ...).

Usage:  python tools/make_bar_textures.py <AddonFolder>
Writes BarGradient.tga, BarGlossy.tga, BarStriped.tga, Circle.tga and Spike.tga to <AddonFolder>/Media/.
Circle.tga is a plain white disc with soft edges, used for the combo points (the game
tints it: the white edge, the red fill and the dark empty slot are all this one file).
Spike.tga is a white triangle pointing up (tip at the top middle, base along the bottom),
used for the spiky border on elite and boss frames; the addon turns it to face each edge.
"""
import os
import struct
import sys

W, H = 64, 64  # power-of-two size; the game stretches it over the bar


def write_tga(path, rows):
    """rows: list of rows (top to bottom) of (r, g, b, a) tuples."""
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, W, H, 32, 0x28)
    with open(path, "wb") as f:
        f.write(header)
        for row in rows:
            for r, g, b, a in row:
                f.write(bytes((b, g, r, a)))


def grey(v):
    v = max(0, min(255, int(round(v * 255))))
    return (v, v, v, 255)


def gradient():
    # Light at the top, darker at the bottom.
    return [[grey(1.0 - 0.45 * (y / (H - 1)))] * W for y in range(H)]


def glossy():
    # A bright shine on the top half, flat colour below, a thin dark line at the bottom.
    rows = []
    for y in range(H):
        t = y / (H - 1)
        if t < 0.5:
            v = 1.0 - 0.25 * (t / 0.5)  # 1.0 -> 0.75
        else:
            v = 0.68
        if y >= H - 3:
            v = 0.5
        rows.append([grey(v)] * W)
    return rows


def striped():
    # Flat colour with faint diagonal stripes.
    rows = []
    for y in range(H):
        row = []
        for x in range(W):
            row.append(grey(0.82 if ((x + y) // 8) % 2 else 1.0))
        rows.append(row)
    return rows


def circle():
    # A white disc filling the square, its edge smoothed by supersampling (4 x 4 samples
    # per pixel), transparent outside. White so the game can tint it any colour.
    ss = 4
    rows = []
    for y in range(H):
        row = []
        for x in range(W):
            hits = 0
            for sy in range(ss):
                for sx in range(ss):
                    dx = (x + (sx + 0.5) / ss) / W - 0.5
                    dy = (y + (sy + 0.5) / ss) / H - 0.5
                    if dx * dx + dy * dy <= 0.25:
                        hits += 1
            row.append((255, 255, 255, int(round(255 * hits / (ss * ss)))))
        rows.append(row)
    return rows


def spike():
    # A white triangle: tip at the top middle, base along the whole bottom; edges smoothed
    # by supersampling, transparent outside. White so the game tints it (border colour).
    ss = 4
    rows = []
    for y in range(H):
        row = []
        for x in range(W):
            hits = 0
            for sy in range(ss):
                for sx in range(ss):
                    fx = (x + (sx + 0.5) / ss) / W
                    fy = (y + (sy + 0.5) / ss) / H
                    # at height fy the triangle spans 0.5 +- fy / 2
                    if abs(fx - 0.5) <= fy / 2:
                        hits += 1
            row.append((255, 255, 255, int(round(255 * hits / (ss * ss)))))
        rows.append(row)
    return rows


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: python tools/make_bar_textures.py <AddonFolder>")
    media = os.path.join(sys.argv[1], "Media")
    os.makedirs(media, exist_ok=True)
    for name, fn in (("BarGradient", gradient), ("BarGlossy", glossy), ("BarStriped", striped),
                     ("Circle", circle), ("Spike", spike)):
        write_tga(os.path.join(media, name + ".tga"), fn())
        print("wrote", name + ".tga")


if __name__ == "__main__":
    main()
