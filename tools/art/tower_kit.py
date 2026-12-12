"""Shared helpers for the animated tower cutters (crow roost, harpoon stump, cauldron).

Code here only cuts Gemini art, scales it, mirrors it and places parts of it in frames.
"""
from pathlib import Path

import numpy as np
from PIL import Image

from cut_sheet import find_blobs
from make_bloated_sailor import drop_specks, shrink, to_rgba, trim

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "towers"
FRAME = 192          # tower frame size (game spec)
BASE_Y = 184         # tower footing line inside a frame
GAME_H = 70          # wanted on-screen height of a base tower


def pieces(name, min_px=4000, rows_h=256, degrey=None):
    """Every object on a Gemini sheet (labels and specks dropped), in reading order,
    each trimmed to its own pixels on a clear background."""
    rgb = np.array(Image.open(SRC / name).convert("RGB"))
    img = to_rgba(rgb)
    # pink-purple specks left inside the art by the magenta key become outline
    r, g, b = (img[..., i].astype(int) for i in range(3))
    img[(img[..., 3] > 0) & (r - g > 30) & (b - g > 30), :3] = (30, 24, 28)
    if degrey:  # leftovers of the grey layout guide (degrey = the guide's file name)
        img = unguide(img, degrey)
    boxes, owner = find_blobs(img[..., 3] > 0, min_px // 16)
    out = []
    for (y0, y1, x0, x1), k in sorted(boxes, key=lambda e: (int((e[0][0] + e[0][1]) / 2 // rows_h), e[0][2])):
        p = img[y0:y1, x0:x1].copy()
        p[owner[y0:y1, x0:x1] != k] = 0
        if (p[..., 3] > 0).sum() >= min_px:
            out.append((trim(drop_specks(p)), (x0, y0)))
    return out


def _dilate(m, n):
    out = m.copy()
    for _ in range(n):
        o = out.copy()
        o[1:] |= out[:-1]; o[:-1] |= out[1:]; o[:, 1:] |= out[:, :-1]; o[:, :-1] |= out[:, 1:]
        out = o
    return out


def _erode(m, n):
    return ~_dilate(~m, n)


def unguide(img, guide_name):
    """Clear what Gemini left of a grey layout guide: flat grey pixels where the guide
    had grey, then the thin edge lines around them (an opening drops 1-2 px lines)."""
    g = np.array(Image.open(SRC / guide_name).convert("RGB").resize(img.shape[1::-1])).astype(int)
    gmask = _dilate((abs(g[..., 0] - g[..., 1]) < 8) & (g[..., 0] < 200), 6)
    r, gg, b = (img[..., i].astype(int) for i in range(3))
    flat = (abs(r - gg) < 8) & (abs(gg - b) < 8) & (r > 115) & (r < 185)
    img = img.copy()
    img[gmask & flat] = 0
    a = img[..., 3] > 0
    core = _dilate(_erode(a, 2), 2)
    img[gmask & a & ~core] = 0
    return img


def scaled(img, scale):
    return trim(shrink(img, scale))


def mirror(img):
    return img[:, ::-1].copy()


def paste(canvas, img, x, y):
    """Paste img with its top-left at (x, y), clipping at the canvas edge."""
    h, w = img.shape[:2]
    H, W = canvas.shape[:2]
    y0, x0 = max(0, y), max(0, x)
    y1, x1 = min(H, y + h), min(W, x + w)
    if y1 <= y0 or x1 <= x0:
        return
    patch = img[y0 - y:y1 - y, x0 - x:x1 - x]
    m = patch[..., 3] > 0
    canvas[y0:y1, x0:x1][m] = patch[m]


def paste_feet(canvas, img, fx, fy):
    """Paste img so the middle of its bottom row lands on (fx, fy)."""
    h, w = img.shape[:2]
    paste(canvas, img, int(round(fx - w / 2)), int(round(fy - h + 1)))


def frame():
    return np.zeros((FRAME, FRAME, 4), np.uint8)


def strip(frames):
    return np.concatenate(frames, axis=1)


def save(arr, rel):
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(p)
    print("wrote", rel, f"{arr.shape[1]}x{arr.shape[0]}")


def cells(arr, size):
    """Fit a piece into a size x size cell, centred, for small effect frames."""
    c = np.zeros((size[1], size[0], 4), np.uint8)
    h, w = arr.shape[:2]
    paste(c, arr, (size[0] - w) // 2, (size[1] - h) // 2)
    return c


def grid(name, cols, rows):
    """Cut a sheet laid out in an even grid: one trimmed piece per cell (None if empty)."""
    rgb = np.array(Image.open(SRC / name).convert("RGB"))
    img = to_rgba(rgb)
    r, g, b = (img[..., i].astype(int) for i in range(3))
    img[(img[..., 3] > 0) & (r - g > 30) & (b - g > 30), :3] = (30, 24, 28)
    H, W = img.shape[:2]
    out = []
    for j in range(rows):
        for i in range(cols):
            c = drop_specks(img[j * H // rows:(j + 1) * H // rows, i * W // cols:(i + 1) * W // cols].copy(), 4)
            out.append(trim(c) if (c[..., 3] > 0).any() else None)
    return out


def boxes(name, bxs):
    """Cut hand-measured boxes (x0, y0, x1, y1) out of a sheet, keyed and trimmed."""
    rgb = np.array(Image.open(SRC / name).convert("RGB"))
    img = to_rgba(rgb)
    r, g, b = (img[..., i].astype(int) for i in range(3))
    img[(img[..., 3] > 0) & (r - g > 30) & (b - g > 30), :3] = (30, 24, 28)
    out = []
    for x0, y0, x1, y1 in bxs:
        c = drop_specks(img[y0:y1, x0:x1].copy(), 4)
        out.append(trim(c))
    return out


def only_green(img, reach=2):
    """Keep the green sludge and its dark outline, dropping a ground tile drawn under it."""
    r, g, b = (img[..., i].astype(int) for i in range(3))
    a = img[..., 3] > 0
    green = a & (g > r + 30) & (g > b + 30)
    keep = green | (_dilate(green, reach) & a & (r + g + b < 140))
    out = img.copy()
    out[~keep] = 0
    return trim(drop_specks(out, 3))
