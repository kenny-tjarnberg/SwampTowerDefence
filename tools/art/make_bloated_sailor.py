"""Build the Bloated Sailor's walk sheet from one Gemini sheet.

Input (one flash call, see art/ART_LOG.md, job tools/art/jobs/bloated_sailor.json):
  art/source/bloated_sailor.png  front view (faces down-right) and back view (faces up-left)

Output:
  art/enemies/bloated_sailor.png  8 columns x 4 rows of FRAME x FRAME frames at Gemini's own pixel
      size (1 art pixel = 1 texel), feet on FEET_Y, the body centred on x = FRAME / 2.
      The figure is about 198 px tall: show it at DISPLAY_SCALE (about 0.21) for a 42 px
      sailor on 64 x 32 tiles, with linear filtering and mipmaps so it shrinks cleanly.
      Rows: 0 walk_se (front), 1 walk_sw (front, mirrored), 2 walk_nw (back), 3 walk_ne (back, mirrored).
      Play at about 8 fps: he shambles.
  --preview DIR  also writes DIR/bloated_sailor_walk.gif and DIR/bloated_sailor_sheet.png

How (no extra Gemini calls, per the main game's rules):
  1. Snap the sheet to Gemini's own pixel grid (pitch found from the image), so every
     art pixel is one clean pixel, and key out the magenta.
  2. Animate at that native size: the legs (below the coat hem) are split into a near and
     a far leg; each one shears forward/back and lifts in turn, the body bobs down on
     each footfall and the whole figure waddles side to side, row by row (no rotation,
     so the pixels stay hard).
  3. Place each frame in its cell without any resampling; mirror for the other two diagonals.

Usage (from the project root): python tools/art/make_bloated_sailor.py [--preview preview]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_sheet import magenta_mask  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "bloated_sailor.png"
OUT = ROOT / "art" / "enemies" / "bloated_sailor.png"

FRAME = 224         # art px per frame
FEET_Y = 216        # feet baseline inside a frame
GAME_H = 42         # wanted height in game px (Charlie is 40)
COLS = 8
ROWS = ["walk_se", "walk_sw", "walk_nw", "walk_ne"]
SPLIT_X = 688       # the two views sit left and right of this source column

# Native-size motion, in art pixels (the figure is ~200 art px tall there).
STRIDE = 7          # how far a foot reaches forward / back
LIFT = 7            # how high a swinging foot lifts
BOB = 3             # body drops this much on each footfall
SWAY = 4            # waddle: the head leans this far to each side
HEM = 0.70          # legs start this far down the figure (below the coat)


# ---------------------------------------------------------------- 1. snap to the pixel grid
def find_pitch(rgb, axis):
    d = np.abs(np.diff(rgb.astype(int), axis=axis)).sum(2).sum(1 - axis)
    n = np.arange(len(d))
    best = (0, 0, 0)
    for p in np.arange(3.0, 9.0, 0.01):
        for o in np.arange(0, p, 0.25):
            s = (np.cos(2 * np.pi * (n - o) / p) * d).sum()
            if s > best[0]:
                best = (s, p, o)
    return best[1], best[2]


def snap(rgb):
    """Sample one colour per Gemini pixel (the median of its inner cell)."""
    px, ox = find_pitch(rgb, 1)
    py, oy = find_pitch(rgb, 0)
    p = (px + py) / 2
    # an edge at o + 0.5 (diff index) -> a cell starts at o + 1
    xs = np.arange(ox + 1, rgb.shape[1] - p, p)
    ys = np.arange(oy + 1, rgb.shape[0] - p, p)
    out = np.zeros((len(ys), len(xs), 3), np.uint8)
    for j, y in enumerate(ys):
        y0, y1 = int(round(y + p * 0.25)), int(round(y + p * 0.75))
        for i, x in enumerate(xs):
            x0, x1 = int(round(x + p * 0.25)), int(round(x + p * 0.75))
            cell = rgb[y0:max(y1, y0 + 1), x0:max(x1, x0 + 1)].reshape(-1, 3)
            out[j, i] = np.median(cell, axis=0)
    return out, p, xs[0]


OUTLINE = np.array([30, 24, 28], np.uint8)


def to_rgba(rgb):
    """Key out the magenta; dark purple fringe pixels on the edge become outline."""
    a = np.where(magenta_mask(rgb), 0, 255).astype(np.uint8)
    out = np.dstack([rgb, a])
    out[a == 0, :3] = 0
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    purple = (r - g > 30) & (b - g > 30) & (a > 0)
    clear = np.pad(a == 0, 2, constant_values=True)
    near = np.zeros_like(purple)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            near |= clear[2 + dy:2 + dy + a.shape[0], 2 + dx:2 + dx + a.shape[1]]
    out[purple & near, :3] = OUTLINE
    return out


def trim(img):
    ys, xs = np.nonzero(img[..., 3])
    return img[ys.min():ys.max() + 1, xs.min():xs.max() + 1]


def drop_specks(img, min_px=6):
    """Remove tiny islands left by the magenta key (keeps drips bigger than a few px)."""
    from collections import deque
    a = img[..., 3] > 0
    seen = np.zeros_like(a)
    h, w = a.shape
    for sy, sx in zip(*np.nonzero(a)):
        if seen[sy, sx]:
            continue
        comp, q = [], deque([(sy, sx)])
        seen[sy, sx] = True
        while q:
            y, x = q.popleft(); comp.append((y, x))
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < h and 0 <= nx < w and a[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True; q.append((ny, nx))
        if len(comp) < min_px:
            for y, x in comp:
                img[y, x] = 0
    return img


# ---------------------------------------------------------------- 2. animate
def foot(phase):
    """(forward, lift) of one foot at phase 0..1: planted for half, swinging for half."""
    phase %= 1.0
    if phase < 0.5:
        return STRIDE * (1 - 4 * phase), 0.0
    t = (phase - 0.5) * 2
    return STRIDE * (-1 + 2 * t), LIFT * np.sin(np.pi * t)


class View:
    def __init__(self, img, forward):
        """img: native RGBA of one view; forward: screen direction of a step (dx, dy)."""
        self.img = img
        self.h, self.w = img.shape[:2]
        self.forward = np.array(forward, float) / np.hypot(*forward)
        self.hip = int(self.h * HEM)
        legs = img[self.hip:, :, 3] > 0
        # split the legs at the emptiest column of the bottom fifth, between the two feet
        low = img[int(self.h * 0.85):, :, 3] > 0
        cols = low.sum(0)
        occupied = np.nonzero(cols)[0]
        a, b = occupied.min() + self.w // 5, occupied.max() - self.w // 5
        self.split = a + int(np.argmin(cols[a:b]))
        self.legs = legs

    def leg_layer(self, which, fwd, lift):
        """One leg (0 = left of the split, 1 = right), sheared forward and lifted.
        Rows near the hip stay put; the foot moves the full amount."""
        h = self.h - self.hip
        src = self.img[self.hip:].copy()
        if which == 0:
            src[:, self.split:] = 0
        else:
            src[:, :self.split] = 0
        out = np.zeros((self.h + 2 * LIFT, self.w + 4 * STRIDE, 4), np.uint8)
        off_x, off_y = 2 * STRIDE, LIFT
        for r in range(h):
            t = (r / max(h - 1, 1)) ** 1.3
            # lift: row r shows the source row r + lift*t (the leg bends up, no holes)
            sr = int(round(r + lift * t))
            dx = int(round(fwd * self.forward[0] * t))
            dy = int(round(fwd * self.forward[1] * t))
            if sr >= h:
                continue
            row = src[sr]
            y = self.hip + r + dy + off_y
            if 0 <= y < out.shape[0]:
                x0 = off_x + dx
                dst = out[y, x0:x0 + self.w]
                m = row[:, 3] > 0
                dst[m] = row[m]
        return out

    def frame(self, i, n=COLS):
        ph = i / n
        f0, l0 = foot(ph)
        f1, l1 = foot(ph + 0.5)
        # body lowest when a foot lands (phase 0 and 0.5), highest mid-swing
        bob = int(round(BOB * (0.5 + 0.5 * np.cos(4 * np.pi * ph))))
        sway = SWAY * np.sin(2 * np.pi * ph)
        canvas = np.zeros((self.h + 2 * LIFT, self.w + 4 * STRIDE, 4), np.uint8)
        off_x, off_y = 2 * STRIDE, LIFT
        # far leg first, then near leg, then the body over both
        for which, fwd, lift in ((0, f0, l0), (1, f1, l1)):
            leg = self.leg_layer(which, fwd, lift)
            m = leg[..., 3] > 0
            canvas[m] = leg[m]
        body = self.img[:self.hip + 4]
        for r in range(body.shape[0]):
            t = 1 - r / self.hip if r < self.hip else 0.0
            dx = int(round(sway * t))
            y = r + off_y + bob
            row = body[r]
            m = row[:, 3] > 0
            canvas[y, off_x + dx:off_x + dx + self.w][m] = row[m]
        return canvas


# ---------------------------------------------------------------- previews at game size
def shrink(img, scale):
    arr = img.astype(float)
    arr[..., :3] *= arr[..., 3:4] / 255.0
    im = Image.fromarray(arr.astype(np.uint8), "RGBA")
    w, h = max(1, round(im.width * scale)), max(1, round(im.height * scale))
    small = np.array(im.resize((w, h), Image.LANCZOS)).astype(float)
    a = small[..., 3]
    small[..., :3] = np.where(a[..., None] > 0, small[..., :3] * 255.0 / np.maximum(a[..., None], 1), 0)
    small = np.clip(small, 0, 255).astype(np.uint8)
    small[..., 3] = np.where(a > 110, 255, 0)
    small[small[..., 3] == 0, :3] = 0
    return small


def place(frame_img, centre_x):
    """Put a native frame in a FRAME x FRAME cell, its ground line on FEET_Y and the
    standing figure's middle (centre_x on the frame canvas) at FRAME / 2."""
    cell = np.zeros((FRAME, FRAME, 4), np.uint8)
    top = FEET_Y - (frame_img.shape[0] - LIFT)
    left = FRAME // 2 - centre_x
    h, w = frame_img.shape[:2]
    y0, x0 = max(0, top), max(0, left)
    sy0, sx0 = y0 - top, x0 - left
    y1, x1 = min(FRAME, top + h), min(FRAME, left + w)
    patch = frame_img[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)]
    lost = frame_img[..., 3].sum() - patch[..., 3].sum()
    assert lost == 0, "a frame does not fit its cell"
    m = patch[..., 3] > 0
    cell[y0:y1, x0:x1][m] = patch[m]
    return cell


def main():
    rgb = np.array(Image.open(SRC).convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    split = int(round(SPLIT_X / pitch))
    print(f"pixel pitch {pitch:.3f}, snapped sheet {snapped.shape[1]}x{snapped.shape[0]}")
    front = drop_specks(trim(to_rgba(snapped[:, :split])))
    back = drop_specks(trim(to_rgba(snapped[:, split:])))
    front, back = trim(front), trim(back)
    height = max(front.shape[0], back.shape[0])
    print(f"front {front.shape[1]}x{front.shape[0]}, back {back.shape[1]}x{back.shape[0]} art px; "
          f"DISPLAY_SCALE = {GAME_H / height:.3f}")
    views = {"walk_se": View(front, (2, 1)), "walk_nw": View(back, (-2, -1))}
    cells = {}
    for name, v in views.items():
        centre_x = 2 * STRIDE + v.w // 2
        cells[name] = [place(v.frame(i), centre_x) for i in range(COLS)]
    cells["walk_sw"] = [c[:, ::-1].copy() for c in cells["walk_se"]]
    cells["walk_ne"] = [c[:, ::-1].copy() for c in cells["walk_nw"]]
    sheet = np.zeros((FRAME * len(ROWS), FRAME * COLS, 4), np.uint8)
    for r, name in enumerate(ROWS):
        for c, cell in enumerate(cells[name]):
            sheet[r * FRAME:(r + 1) * FRAME, c * FRAME:(c + 1) * FRAME] = cell
    OUT.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet, "RGBA").save(OUT)
    print("wrote", OUT.relative_to(ROOT), sheet.shape[1], "x", sheet.shape[0])

    if "--preview" in sys.argv:
        pdir = ROOT / sys.argv[sys.argv.index("--preview") + 1]
        pdir.mkdir(parents=True, exist_ok=True)
        bg = (58, 66, 52, 255)
        big = 1
        gif = []
        for c in range(COLS):
            row = np.zeros((FRAME, FRAME * len(ROWS), 4), np.uint8)
            for r, name in enumerate(ROWS):
                row[:, r * FRAME:(r + 1) * FRAME] = cells[name][c]
            im = Image.new("RGBA", (row.shape[1], row.shape[0]), bg)
            im.alpha_composite(Image.fromarray(row, "RGBA"))
            gif.append(im.convert("RGB").resize((im.width * big, im.height * big), Image.NEAREST))
        gif[0].save(pdir / "bloated_sailor_walk.gif", save_all=True, append_images=gif[1:],
                    duration=125, loop=0)
        sh = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), bg)
        sh.alpha_composite(Image.fromarray(sheet, "RGBA"))
        sh.convert("RGB").save(pdir / "bloated_sailor_sheet.png")
        # in the game: a few sailors on the beach of the last screenshot, at DISPLAY_SCALE
        shot = ROOT / "preview" / "iso_night.png"
        if shot.exists():
            scene = Image.open(shot).convert("RGBA")
            ds = GAME_H / height
            for (fx, fy), name, c in (((363, 452), "walk_ne", 1), ((394, 439), "walk_ne", 5),
                                      ((478, 470), "walk_nw", 3), ((560, 452), "walk_se", 6)):
                cell = shrink(cells[name][c], ds)
                im = Image.fromarray(cell, "RGBA")
                scene.alpha_composite(im, (int(fx - im.width / 2), int(fy - FEET_Y * ds)))
            crop = scene.crop((260, 330, 700, 530))
            crop.convert("RGB").resize((crop.width * 3, crop.height * 3), Image.NEAREST).save(pdir / "bloated_sailor_in_game.png")
        print("wrote previews to", pdir)


if __name__ == "__main__":
    main()
