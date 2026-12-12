"""Cut milestone 3's tower and effect art from its Gemini sheets (see art/ART_LOG.md).

Inputs (art/source/):
  fog_bellows.png, fog_bellows_half.png, fog_bellows_shut.png   idle, then two edit calls (puff)
  spike_barricade.png, spike_barricade_damaged.png              whole, then an edit call
  fog_blast.png       4 frames in a 2 x 2 grid: fog blown out along the ground
  lantern_pulse_2.png 4 frames in a 2 x 2 grid (traced over guide_lantern_pulse_2.png)
  range_ring.png      1 thin flat ring (traced over guide_range_ring.png)

Outputs, all at Gemini's own pixel size (1 art pixel = 1 texel), magenta keyed out:
  art/towers/fog_bellows.png      3 frames in a row: idle, half squeezed, shut with a puff
  art/towers/spike_barricade.png  2 frames in a row: whole, damaged
      Each frame of one tower has the same size and the footing in the same place: the
      footing's front corner is at the bottom middle of the frame's FOOT_Y row (printed), the
      tile centre is TILE_DY px above it. Draw at the printed scale (footing 56 game px wide,
      inside a 64 x 32 tile; the towers stand about Charlie's height).
  art/fx/fog_blast.png       4 frames in a row, bottoms on one line, the cloud's left end at
                             the same x (it streams out to the right of the nozzle)
  art/fx/lantern_pulse.png   4 frames in a row, each ring centred (replaces the first pulse)
  art/fx/range_ring.png      one ring
  --preview DIR  writes DIR/milestone3_art.png and DIR/milestone3_in_game.png

No art is drawn here: code only cuts, keys, cleans, aligns and (in the previews) scales.

Usage (from the project root): python tools/art/make_milestone3_art.py [--preview preview]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_bloated_sailor import snap, to_rgba, trim, drop_specks, shrink  # noqa: E402
from make_lantern_post import columns_of, clean_pulse  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source"
FOOTING_GAME_W = 56


def load(name):
    rgb = np.array(Image.open(SRC / name).convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    return to_rgba(snapped), pitch


def footing(img):
    """(left x, right x, bottom y) of the footing: the widest opaque row span in the lower third."""
    a = img[..., 3] > 0
    h = a.shape[0]
    best = (0, 0, 0)
    for y in range(h * 2 // 3, h):
        xs = np.nonzero(a[y])[0]
        if len(xs) and xs.max() - xs.min() > best[1] - best[0]:
            best = (xs.min(), xs.max(), y)
    ys = np.nonzero(a.any(1))[0]
    return best[0], best[1], ys.max()


def align_to(base, img, search=8):
    """Shift img so its footing overlaps base's best (the edit calls move a few px)."""
    a0 = base[..., 3] > 0
    a1 = img[..., 3] > 0
    h = a0.shape[0]
    lo = h * 3 // 5
    best, shift = -1, (0, 0)
    for dy in range(-search, search + 1):
        for dx in range(-search, search + 1):
            s = np.roll(np.roll(a1, dy, 0), dx, 1)
            score = (s[lo:] & a0[lo:]).sum() - 0.5 * (s[lo:] ^ a0[lo:]).sum()
            if score > best:
                best, shift = score, (dy, dx)
    return np.roll(np.roll(img, shift[0], 0), shift[1], 1), shift


def tower_strip(names):
    imgs = []
    for n in names:
        img, pitch = load(n)
        imgs.append(drop_specks(img))
    sizes = {i.shape for i in imgs}
    if len(sizes) > 1:  # pad to one size
        H = max(i.shape[0] for i in imgs); W = max(i.shape[1] for i in imgs)
        imgs = [np.pad(i, ((0, H - i.shape[0]), (0, W - i.shape[1]), (0, 0))) for i in imgs]
    base = imgs[0]
    out = [base]
    for img in imgs[1:]:
        moved, shift = align_to(base, img)
        print(f"  aligned a frame by {shift}")
        out.append(moved)
    # one box for every frame, centred on the idle frame's footing
    l, r, bottom = footing(base)
    mid = (l + r) / 2
    union = np.zeros(base.shape[:2], bool)
    for f in out:
        union |= f[..., 3] > 0
    ys, xs = np.nonzero(union)
    half = int(np.ceil(max(mid - xs.min(), xs.max() - mid))) + 1
    x0 = int(round(mid)) - half
    y0 = ys.min()
    frames = []
    for f in out:
        c = np.zeros((bottom + 1 - y0 + max(0, ys.max() - bottom), 2 * half + 1, 4), np.uint8)
        src = f[y0:y0 + c.shape[0], max(0, x0):x0 + c.shape[1]]
        c[:src.shape[0], max(0, -x0):max(0, -x0) + src.shape[1]] = src
        frames.append(c)
    foot_y = bottom - y0
    width = r - l + 1
    return frames, foot_y, width


def row(frames):
    h = max(f.shape[0] for f in frames); w = max(f.shape[1] for f in frames)
    strip = np.zeros((h, w * len(frames), 4), np.uint8)
    for i, f in enumerate(frames):
        strip[:f.shape[0], i * w:i * w + f.shape[1]] = f
    return strip


def save(arr, rel):
    p = ROOT / rel
    p.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(p)
    print("wrote", rel, f"{arr.shape[1]}x{arr.shape[0]}")


def main():
    towers = {}
    for name, files in (("fog_bellows", ["fog_bellows.png", "fog_bellows_half.png", "fog_bellows_shut.png"]),
                        ("spike_barricade", ["spike_barricade.png", "spike_barricade_damaged.png"])):
        frames, foot_y, fw = tower_strip(files)
        scale = FOOTING_GAME_W / fw
        a = frames[0][..., 3] > 0
        body_h = foot_y - np.nonzero(a.any(1))[0].min() + 1
        print(f"{name}: frame {frames[0].shape[1]}x{frames[0].shape[0]}, FOOT_Y = {foot_y}, "
              f"footing {fw} art px, TILE_DY = {fw / 4:.0f}, scale {scale:.3f} "
              f"-> about {body_h * scale:.0f} game px tall")
        save(row(frames), f"art/towers/{name}.png")
        towers[name] = (frames, foot_y, scale)

    # fog blast: Gemini drew the 4 frames as a 2 x 2 grid; to a row, bottoms on one line,
    # left ends lined up
    sheet, pitch = load("fog_blast.png")
    H, W = sheet.shape[:2]
    quads = [sheet[:H // 2, :W // 2], sheet[:H // 2, W // 2:], sheet[H // 2:, :W // 2], sheet[H // 2:, W // 2:]]
    parts = [trim(drop_specks(trim(q.copy()))) for q in quads]
    h = max(p.shape[0] for p in parts); w = max(p.shape[1] for p in parts)
    blast = [np.pad(p, ((h - p.shape[0], 0), (0, w - p.shape[1]), (0, 0))) for p in parts]
    save(row(blast), "art/fx/fog_blast.png")
    print(f"  fog blast frame {w}x{h}")

    # pulse: 2 x 2 grid -> a row, rings centred
    sheet, pitch = load("lantern_pulse_2.png")
    sheet = clean_pulse(sheet)
    H, W = sheet.shape[:2]
    quads = [sheet[:H // 2, :W // 2], sheet[:H // 2, W // 2:], sheet[H // 2:, :W // 2], sheet[H // 2:, W // 2:]]
    rings = [trim(q.copy()) for q in quads]
    fh = max(r.shape[0] for r in rings) + 2; fw = max(r.shape[1] for r in rings) + 2
    cells = []
    for r in rings:
        c = np.zeros((fh, fw, 4), np.uint8)
        y, x = (fh - r.shape[0]) // 2, (fw - r.shape[1]) // 2
        c[y:y + r.shape[0], x:x + r.shape[1]] = r
        cells.append(c)
    save(row(cells), "art/fx/lantern_pulse.png")
    print(f"  pulse frame {fw}x{fh}, PULSE_RING_PX = {rings[-1].shape[1]} (widest ring {max(r.shape[1] for r in rings)})")

    sheet, pitch = load("range_ring.png")
    ring = trim(clean_pulse(sheet))
    save(ring, "art/fx/range_ring.png")
    print(f"  RING_PX = {ring.shape[1]}")

    if "--preview" in sys.argv:
        pdir = Path(sys.argv[sys.argv.index("--preview") + 1])
        if not pdir.is_absolute():
            pdir = ROOT / pdir
        pdir.mkdir(parents=True, exist_ok=True)
        bg = (58, 66, 52, 255)
        pieces = [row(towers["fog_bellows"][0]), row(towers["spike_barricade"][0]), row(blast), row(cells), ring]
        gap = 12
        Wd = max(p.shape[1] for p in pieces) + 2 * gap
        Hd = sum(p.shape[0] for p in pieces) + gap * (len(pieces) + 1)
        im = Image.new("RGBA", (Wd, Hd), bg)
        y = gap
        for p in pieces:
            im.alpha_composite(Image.fromarray(p, "RGBA"), (gap, y)); y += p.shape[0] + gap
        im.convert("RGB").save(pdir / "milestone3_art.png")

        shot = ROOT / "preview" / "iso_night.png"
        if shot.exists():
            scene = Image.open(shot).convert("RGBA")
            # the range ring round the bellows, 2 tiles
            rr = Image.fromarray(ring, "RGBA")
            s = 64 * 4 / ring.shape[1]
            rr = rr.resize((round(rr.width * s), round(rr.height * s)), Image.NEAREST)
            bx, by = 520, 408
            scene.alpha_composite(rr, (int(bx - rr.width / 2), int(by - rr.height / 2)))
            for (cx, cy), name, k in (((456, 408), "spike_barricade", 0), ((584, 408), "spike_barricade", 1),
                                      ((bx, by), "fog_bellows", 2)):
                frames, foot_y, sc = towers[name]
                img = Image.fromarray(shrink(frames[k], sc), "RGBA")
                foot = cy + 16
                scene.alpha_composite(img, (int(cx - img.width / 2), int(foot - (foot_y + 1) * sc)))
            crop = scene.crop((360, 290, 700, 470))
            crop.convert("RGB").resize((crop.width * 3, crop.height * 3), Image.NEAREST).save(pdir / "milestone3_in_game.png")
        print("wrote previews to", pdir)


if __name__ == "__main__":
    main()
