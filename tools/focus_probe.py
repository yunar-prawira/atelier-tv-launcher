#!/usr/bin/env python3
"""Locate the champagne focus ring by colour, not by the accessibility tree.

Why: on this device the a11y tree reported a dock node as "focused" while the visible ring sat on
Netflix, so the uiautomator dump is not trustworthy for focus. RING = #E0B93F; the clock hairline is
#C9A227, which is 23 units away in red and far apart in green — a tight tolerance keeps them apart.

Prints: ring present?, centroid x/y, and a coarse slot guess (ROW if y < 950, DOCK otherwise).
"""
import sys
from PIL import Image

RING = (224, 185, 63)
TOL = 14


def main(path):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    if px is None:
        print("ring: unknown (image could not be decoded)")
        return
    xs, ys, n = 0, 0, 0
    minx, maxx, miny, maxy = w, 0, h, 0
    step = 2
    for y in range(0, h, step):
        for x in range(0, w, step):
            r, g, b = px[x, y]
            if abs(r - RING[0]) <= TOL and abs(g - RING[1]) <= TOL and abs(b - RING[2]) <= TOL:
                xs += x; ys += y; n += 1
                minx, maxx = min(minx, x), max(maxx, x)
                miny, maxy = min(miny, y), max(maxy, y)
    if n < 40:
        print("ring: none (only %d ring pixels)" % n)
        return
    cx, cy = xs // n, ys // n
    zone = "ROW" if cy < 950 else "DOCK"
    # translate canvas coords to the 1920-wide mockup grid for the row (158 slot + 34 gap, pad 88)
    slot = ""
    if zone == "ROW":
        idx = int((cx / w * 1920 - 88) // (158 + 34))
        slot = " slot~%d" % idx
    print("ring: yes pixels=%d centre=(%d,%d) zone=%s%s" % (n, cx, cy, zone, slot))


if __name__ == "__main__":
    main(sys.argv[1])
