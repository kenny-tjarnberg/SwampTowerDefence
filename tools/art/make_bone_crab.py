"""Build the Bone Crab's scuttle sheet from one Gemini sheet.

Input (one flash call, see art/ART_LOG.md, job tools/art/jobs/bone_crab.json):
  art/source/bone_crab.png  front view (faces down-right) and back view (faces up-left)

Output:
  art/enemies/bone_crab.png  8 columns x 4 rows of FRAME x FRAME frames at Gemini's own pixel
      size (1 art pixel = 1 texel), leg tips on FEET_Y, the skull centred on x = FRAME / 2.
      Rows: 0 walk_se (front), 1 walk_sw (mirrored), 2 walk_nw (back), 3 walk_ne (mirrored).
      Play at about 14 fps: it scuttles. Show it at DISPLAY_SCALE (printed; about 0.27,
      a crab about 30 px wide) with linear filtering and mipmaps.
  --preview DIR  also writes DIR/bone_crab_walk.gif, DIR/bone_crab_sheet.png, DIR/bone_crab_in_game.png

How (no extra Gemini calls): snap to Gemini's pixel grid and key the magenta (shared with
make_bloated_sailor.py). The skull (the yellow shell) is the body; every other pixel is leg or
claw. Left and right legs take turns: one side lifts and reaches forward while the other
pushes back, each pixel moved in proportion to its distance from the body so the joints
stay attached. The body bobs and rocks a little. No rotation, so the pixels stay hard.

Usage (from the project root): python tools/art/make_bone_crab.py [--preview preview]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_bloated_sailor import snap, to_rgba, trim, drop_specks, shrink  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "bone_crab.png"
OUT = ROOT / "art" / "enemies" / "bone_crab.png"

FRAME = 128
FEET_Y = 120
GAME_W = 30         # wanted width in game px (the sailor is 42 px tall)
COLS = 8
ROWS = ["walk_se", "walk_sw", "walk_nw", "walk_ne"]
SPLIT_X = 700       # the two views sit left and right of this source column
PAD = 12

REACH = 4           # how far a leg tip reaches forward / back, art px
LIFT = 4            # how high a stepping leg tip lifts
BOB = 1             # body bob


def skull_mask(img):
    """The yellow skull shell: saturated yellow pixels, closed and filled."""
    r, g, b = (img[..., i].astype(int) for i in range(3))
    a = img[..., 3] > 0
    yellow = a & (r - b > 55) & (g - b > 35)
    # keep the biggest blob, then fill it row by row and grow it a little
    from collections import deque
    seen = np.zeros_like(yellow); best = []
    h, w = yellow.shape
    for sy, sx in zip(*np.nonzero(yellow)):
        if seen[sy, sx]:
            continue
        comp, q = [], deque([(sy, sx)]); seen[sy, sx] = True
        while q:
            y, x = q.popleft(); comp.append((y, x))
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < h and 0 <= nx < w and yellow[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True; q.append((ny, nx))
        if len(comp) > len(best):
            best = comp
    m = np.zeros_like(yellow)
    ys, xs = zip(*best)
    m[list(ys), list(xs)] = True
    for y in range(h):
        row = np.nonzero(m[y])[0]
        if len(row):
            m[y, row.min():row.max() + 1] = True
    for x in range(w):
        col = np.nonzero(m[:, x])[0]
        if len(col):
            m[col.min():col.max() + 1, x] = True
    for _ in range(2):
        p = np.pad(m, 1)
        m = m | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    return m & a


def components(mask):
    from collections import deque
    seen = np.zeros_like(mask); h, w = mask.shape
    for sy, sx in zip(*np.nonzero(mask)):
        if seen[sy, sx]:
            continue
        comp, q = [], deque([(sy, sx)]); seen[sy, sx] = True
        while q:
            y, x = q.popleft(); comp.append((y, x))
            for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True; q.append((ny, nx))
        ys, xs = zip(*comp)
        yield np.array(ys), np.array(xs)


class Crab:
    def __init__(self, img, forward):
        self.img = np.zeros((img.shape[0] + 2 * PAD, img.shape[1] + 2 * PAD, 4), np.uint8)
        self.img[PAD:-PAD, PAD:-PAD] = img
        self.h, self.w = self.img.shape[:2]
        self.body = skull_mask(self.img)
        ys, xs = np.nonzero(self.body)
        self.cx, self.cy = xs.mean(), ys.mean()
        self.forward = np.array(forward, float) / np.hypot(*forward)
        legs = (self.img[..., 3] > 0) & ~self.body
        # each leg (a connected piece once the skull is taken out) moves as one, on the
        # side its middle is on, so a claw that crosses the middle never tears
        self.side = np.zeros_like(legs)
        for comp in components(legs):
            cys, cxs = comp
            self.side[cys, cxs] = cxs.mean() >= self.cx
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        d = np.hypot(xx - self.cx, (yy - self.cy) * 1.4)
        r0 = np.hypot(xs - self.cx, (ys - self.cy) * 1.4).max() * 0.6
        self.t = np.clip((d - r0) / max(d[legs].max() - r0, 1), 0, 1)
        self.legs = legs
        self.bottom = np.nonzero((self.img[..., 3] > 0).any(1))[0].max()

    def frame(self, i):
        ph = 2 * np.pi * i / COLS
        out = np.zeros_like(self.img)
        yy, xx = np.mgrid[0:self.h, 0:self.w]
        for side, phase in ((False, 0.0), (True, np.pi)):
            reach = REACH * np.cos(ph + phase)
            lift = LIFT * max(0.0, np.sin(ph + phase))
            ox = reach * self.forward[0]
            oy = reach * self.forward[1] - lift
            # inverse map: output q shows source q - offset * t(source); t is smooth,
            # so t at q is a good enough stand-in
            t = self.t
            sx = np.rint(xx - ox * t).astype(int)
            sy = np.rint(yy - oy * t).astype(int)
            ok = (sx >= 0) & (sx < self.w) & (sy >= 0) & (sy < self.h)
            sx, sy = np.clip(sx, 0, self.w - 1), np.clip(sy, 0, self.h - 1)
            take = ok & self.legs[sy, sx] & (self.side[sy, sx] == side)
            out[take] = self.img[sy[take], sx[take]]
        bob = int(round(BOB * (0.5 - 0.5 * np.cos(2 * ph))))
        body = np.zeros_like(self.img)
        body[self.body] = self.img[self.body]
        body = np.roll(body, -bob, axis=0)
        m = body[..., 3] > 0
        out[m] = body[m]
        return out


def place(img, cx, bottom):
    cell = np.zeros((FRAME, FRAME, 4), np.uint8)
    top = FEET_Y - bottom
    left = FRAME // 2 - int(round(cx))
    h, w = img.shape[:2]
    y0, x0 = max(0, top), max(0, left)
    sy0, sx0 = y0 - top, x0 - left
    y1, x1 = min(FRAME, top + h), min(FRAME, left + w)
    patch = img[sy0:sy0 + (y1 - y0), sx0:sx0 + (x1 - x0)]
    assert img[..., 3].sum() == patch[..., 3].sum(), "a frame does not fit its cell"
    m = patch[..., 3] > 0
    cell[y0:y1, x0:x1][m] = patch[m]
    return cell


def main():
    rgb = np.array(Image.open(SRC).convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    split = int(round(SPLIT_X / pitch))
    front = trim(drop_specks(trim(to_rgba(snapped[:, :split]))))
    back = trim(drop_specks(trim(to_rgba(snapped[:, split:]))))
    width = max(front.shape[1], back.shape[1])
    print(f"pixel pitch {pitch:.3f}; front {front.shape[1]}x{front.shape[0]}, back "
          f"{back.shape[1]}x{back.shape[0]} art px; DISPLAY_SCALE = {GAME_W / width:.3f}")
    cells = {}
    for name, img, fwd in (("walk_se", front, (2, 1)), ("walk_nw", back, (-2, -1))):
        c = Crab(img, fwd)
        cells[name] = [place(c.frame(i), c.cx, c.bottom) for i in range(COLS)]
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
        pdir = Path(sys.argv[sys.argv.index("--preview") + 1])
        if not pdir.is_absolute():
            pdir = ROOT / pdir
        pdir.mkdir(parents=True, exist_ok=True)
        bg = (58, 66, 52, 255)
        gif = []
        for c in range(COLS):
            im = Image.new("RGBA", (FRAME * len(ROWS), FRAME), bg)
            for r, name in enumerate(ROWS):
                im.alpha_composite(Image.fromarray(cells[name][c], "RGBA"), (r * FRAME, 0))
            gif.append(im.convert("RGB"))
        gif[0].save(pdir / "bone_crab_walk.gif", save_all=True, append_images=gif[1:], duration=70, loop=0)
        sh = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), bg)
        sh.alpha_composite(Image.fromarray(sheet, "RGBA"))
        sh.convert("RGB").save(pdir / "bone_crab_sheet.png")
        shot = ROOT / "preview" / "iso_night.png"
        if shot.exists():
            scene = Image.open(shot).convert("RGBA")
            ds = GAME_W / width
            for (fx, fy), name, c in (((440, 470), "walk_ne", 1), ((505, 458), "walk_nw", 4),
                                      ((575, 455), "walk_se", 6)):
                im = Image.fromarray(shrink(cells[name][c], ds), "RGBA")
                scene.alpha_composite(im, (int(fx - im.width / 2), int(fy - FEET_Y * ds)))
            crop = scene.crop((260, 330, 700, 530))
            crop.convert("RGB").resize((crop.width * 3, crop.height * 3), Image.NEAREST).save(pdir / "bone_crab_in_game.png")
        print("wrote previews to", pdir)


if __name__ == "__main__":
    main()
