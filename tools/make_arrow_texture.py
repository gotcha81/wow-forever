"""Generate PopOutButtons' flyout arrow as an uncompressed 32-bit TGA file.

The arrow is drawn from scratch here (no game or third-party art is shipped):
a gold triangle pointing up with a dark outline, so it shows on any icon.
PopOutButtons turns it to face the direction the pop-out opens.
(Before 0.1.1 the addon used the game's flyout arrow art, which came out far too
big on WoW Forever.)

Usage:  python tools/make_arrow_texture.py
Writes PopOutButtons/Media/Arrow.tga (32 x 16 pixels, tip at the top middle).
"""
import os
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 32, 16
SAMPLES = 4      # supersampling per axis, for soft (anti-aliased) edges
OUTLINE = 2.0    # dark outline thickness in pixels
GOLD = (255, 209, 0)
DARK = (20, 12, 0)


def inside(x, y, grow):
    """Is point (x, y) inside the up-pointing triangle, grown by `grow` pixels?
    Tip at (W/2, 1), base from (2, H-1) to (W-2, H-1)."""
    tip_y, base_y = 1.0 - grow, H - 1.0 + grow
    if y < tip_y or y > base_y:
        return False
    half = (W / 2.0 - 2.0 + grow) * (y - tip_y) / (base_y - tip_y)
    return abs(x - W / 2.0) <= half


def pixel(px, py):
    fill = edge = 0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            x = px + (sx + 0.5) / SAMPLES
            y = py + (sy + 0.5) / SAMPLES
            if inside(x, y, -OUTLINE):
                fill += 1
            elif inside(x, y, 0):
                edge += 1
    n = SAMPLES * SAMPLES
    a = (fill + edge) / n
    if fill + edge == 0:
        return (0, 0, 0, 0)
    t = fill / (fill + edge)  # share of gold vs outline in this pixel
    r, g, b = (int(GOLD[i] * t + DARK[i] * (1 - t)) for i in range(3))
    return (r, g, b, int(round(a * 255)))


def main():
    out = os.path.join(ROOT, "PopOutButtons", "Media", "Arrow.tga")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, W, H, 32, 0x28)
    with open(out, "wb") as f:
        f.write(header)
        for y in range(H):  # top to bottom (0x28 = top-left origin, 8 alpha bits)
            for x in range(W):
                r, g, b, a = pixel(x, y)
                f.write(bytes((b, g, r, a)))
    print("wrote", os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
