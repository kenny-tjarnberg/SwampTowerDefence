"""Cut one Gemini sheet into separate transparent PNGs, so one call gives many assets.

Finds each object on the flat magenta background, crops it, removes the magenta
and its pink fringe, and optionally scales it to a target height in pixels
(nearest-neighbour, so pixel art stays crisp). Objects are numbered left to right,
top to bottom; pass names to name them in that order.

Usage (from the project root):
  python tools/art/cut_sheet.py SHEET OUT_DIR [--height 48] [--min 400] [--names a,b,c]

  --height  scale every piece to this height (keeps aspect). Default: keep size.
  --min     ignore blobs smaller than this many pixels (specks, stray text).
  --names   comma-separated names; extra pieces get numbers.
"""
import argparse
from pathlib import Path
import numpy as np
from PIL import Image
from collections import deque


def magenta_mask(rgb):
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    # magenta and the pinkish JPEG fringe around objects
    bright = (r > 150) & (b > 150) & (g < 110) & (abs(r - b) < 90)
    # dark purple "shadows" Gemini sometimes paints under objects on magenta
    shadow = (r - g > 35) & (b - g > 35) & (abs(r - b) < 50)
    return bright | shadow


def find_blobs(fg, min_px, cell=4):
    """Boxes (y0, y1, x0, x1) of objects, found on a coarse grid of cell x cell
    blocks so parts of one object a few pixels apart join up. Sorted in rows."""
    h, w = fg.shape
    gh, gw = -(-h // cell), -(-w // cell)
    pad = np.zeros((gh * cell, gw * cell), bool); pad[:h, :w] = fg
    count = pad.reshape(gh, cell, gw, cell).sum(axis=(1, 3))
    grid = count >= 2
    seen = np.zeros_like(grid); boxes = []; label = np.zeros(grid.shape, int)
    for sy, sx in zip(*np.nonzero(grid)):
        if seen[sy, sx]: continue
        q = deque([(sy, sx)]); seen[sy, sx] = True
        y0 = y1 = sy; x0 = x1 = sx; px = 0
        while q:
            y, x = q.popleft(); px += count[y, x]; label[y, x] = len(boxes) + 1
            y0, y1, x0, x1 = min(y0, y), max(y1, y), min(x0, x), max(x1, x)
            for ny in range(y - 1, y + 2):
                for nx in range(x - 1, x + 2):
                    if 0 <= ny < gh and 0 <= nx < gw and grid[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True; q.append((ny, nx))
        if px >= min_px:
            boxes.append((y0 * cell, min(h, (y1 + 1) * cell), x0 * cell, min(w, (x1 + 1) * cell)))
        else:
            label[label == len(boxes) + 1] = 0
    # pixel-level map of which object each pixel belongs to
    owner = np.kron(label, np.ones((cell, cell), int))[:h, :w]
    boxes = [(b, k + 1) for k, b in enumerate(boxes)]
    if boxes:
        mh = max(1.0, float(np.median([b[1] - b[0] for b, _ in boxes])) / 2)
        boxes.sort(key=lambda e: (round(e[0][0] / mh), e[0][2]))
    return boxes, owner


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("sheet"); ap.add_argument("out")
    ap.add_argument("--height", type=int, default=0)
    ap.add_argument("--min", type=int, default=400)
    ap.add_argument("--names", default="")
    a = ap.parse_args()

    rgb = np.array(Image.open(a.sheet).convert("RGB"))
    bg = magenta_mask(rgb)
    fg = ~bg
    boxes, owner = find_blobs(fg, a.min)
    names = [x for x in a.names.split(",") if x]
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    for k, ((y0, y1, x0, x1), lab) in enumerate(boxes):
        keep = fg[y0:y1, x0:x1] & (owner[y0:y1, x0:x1] == lab)
        piece = np.dstack([rgb[y0:y1, x0:x1], (keep * 255).astype(np.uint8)])
        im = Image.fromarray(piece, "RGBA")
        if a.height:
            w = max(1, round(im.width * a.height / im.height))
            im = im.resize((w, a.height), Image.NEAREST)
        name = names[k] if k < len(names) else f"{Path(a.sheet).stem}_{k:02d}"
        im.save(out / f"{name}.png")
        print(f"{name}.png  {im.width}x{im.height}")
    print(f"{len(boxes)} pieces -> {out}")


if __name__ == "__main__":
    main()
