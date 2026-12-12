"""Build the Bone Crab's scuttle sheet from its Gemini sheets.

Inputs (see art/ART_LOG.md; jobs in tools/art/jobs/):
  art/source/bone_crab.png  front view (faces down-right) and back view (faces up-left), at rest
  art/source/bone_crab_l_lift.png, _l_spread, _r_lift, _r_spread  four edit calls on that sheet:
      the legs on one side lifted, then planted wide, for each side. These are the walk.
  The cycle is CYCLE below; code only cuts, keys, lines the poses up on the skull and mirrors.

Output:
  art/enemies/bone_crab.png  8 columns x 4 rows of FRAME x FRAME frames at Gemini's own pixel
      size (1 art pixel = 1 texel), leg tips on FEET_Y, the skull centred on x = FRAME / 2.
      Rows: 0 walk_se (front), 1 walk_sw (mirrored), 2 walk_nw (back), 3 walk_ne (mirrored).
      Play at about 10 fps. Show it at DISPLAY_SCALE (printed; about 0.27,
      a crab about 30 px wide) with linear filtering and mipmaps.
  --preview DIR  also writes DIR/bone_crab_walk.gif, DIR/bone_crab_sheet.png, DIR/bone_crab_in_game.png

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


POSES = ["bone_crab.png", "bone_crab_l_lift.png", "bone_crab_l_spread.png",
         "bone_crab_r_lift.png", "bone_crab_r_spread.png",
         "bone_crab_step_a.png", "bone_crab_step_b.png"]
# 8 frames per facing, by pose index.
# Front: only the edit-call poses (small leg moves): one side lifts, plants wide (held),
# rests; then the other side.
# Back: the two poses traced over grey leg guides (make_crab_guides.py), big clear steps:
# left legs up, rest, right legs up, rest. (The back r_lift pose grew an extra claw: unused.)
# Front: the two poses traced over a guide without the crab reference
# (bone_crab_front_steps.png: step A left, step B right). Their legs are thinner than the
# rest pose's, so the front walk uses only those two.
FRONT_STEPS = "bone_crab_front_steps.png"
CYCLES = {"walk_se": [7, 7, 8, 8, 7, 7, 8, 8], "walk_nw": [5, 5, 0, 0, 6, 6, 0, 0]}


def main_body(img):
    """Keep the crab: the biggest blob and anything inside its box (drops stray labels)."""
    comps = list(components(img[..., 3] > 0))
    big = max(comps, key=lambda c: len(c[0]))
    y0, y1, x0, x1 = big[0].min(), big[0].max(), big[1].min(), big[1].max()
    out = np.zeros_like(img)
    for ys, xs in comps:
        if ys.min() >= y0 - 4 and ys.max() <= y1 + 4 and xs.min() >= x0 - 4 and xs.max() <= x1 + 4:
            out[ys, xs] = img[ys, xs]
    return out


def views(path):
    rgb = np.array(Image.open(path).convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    split = int(round(SPLIT_X / pitch))
    front = main_body(to_rgba(snapped[:, :split]))
    back = main_body(to_rgba(snapped[:, split:]))
    return front, back, pitch


def align(base, img, search=10):
    """Shift img so its skull sits on base's skull (edit calls drift a few px)."""
    H = max(base.shape[0], img.shape[0]); W = max(base.shape[1], img.shape[1])
    pad = lambda a: np.pad(a, ((0, H - a.shape[0]), (0, W - a.shape[1]), (0, 0)))
    base, img = pad(base), pad(img)
    m0, m1 = skull_mask(base), skull_mask(img)
    best, shift = -1, (0, 0)
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            sc = (np.roll(np.roll(m1, dy, 0), dx, 1) & m0).sum()
            if sc > best:
                best, shift = sc, (dy, dx)
    return base, np.roll(np.roll(img, shift[0], 0), shift[1], 1), shift


def main():
    sets = [views(SRC.parent / n) for n in POSES]
    rgb = np.array(Image.open(SRC.parent / FRONT_STEPS).convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    half = int(round(688 / pitch))
    for part in (snapped[:, :half], snapped[:, half:]):
        sets.append((main_body(to_rgba(part)), None, pitch))
    print("pitches", [round(p, 2) for _, _, p in sets])
    cells, width = {}, 0
    for k, name in ((0, "walk_se"), (1, "walk_nw")):
        base = np.pad(sets[0][k], ((PAD, PAD), (PAD, PAD), (0, 0)))
        poses = [base]
        for st in sets[1:]:
            if st[k] is None:
                poses.append(None)
                continue
            b, moved, shift = align(base, np.pad(st[k], ((PAD, PAD), (PAD, PAD), (0, 0))))
            print(f"  {name}: pose aligned by {shift}")
            poses.append(moved[:base.shape[0], :base.shape[1]])
        a = base[..., 3] > 0
        xs = np.nonzero(a.any(0))[0]
        width = max(width, xs.max() - xs.min() + 1)
        bottom = np.nonzero(a.any(1))[0].max()
        cx = np.nonzero(skull_mask(base))[1].mean()
        cells[name] = [place(poses[i], cx, bottom) for i in CYCLES[name]]
    print(f"DISPLAY_SCALE = {GAME_W / width:.3f}")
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
