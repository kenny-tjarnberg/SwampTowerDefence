"""Cut the Lantern Post towers and the light pulse from their Gemini sheets.

Inputs (one flash call each, see art/ART_LOG.md):
  art/source/lantern_post.png   five towers left to right: tier 1, 2, 3, 4A Lighthouse Lens, 4B Burner Lantern
  art/source/lantern_pulse.png  four frames of a ring of light spreading flat on the ground (2:1)

Outputs, all at Gemini's own pixel size (1 art pixel = 1 texel), magenta keyed out:
  art/towers/lantern_post_1.png, _2, _3, _lens, _burner
      Anchor: the bottom middle of the image is the front corner of the footing; the tile
      centre is TOWER_TILE_DY px above it (in these art pixels). All five share one scale:
      draw them at TOWER_SCALE (printed) so the footings fit a 64 x 32 tile.
  art/fx/lantern_pulse.png  4 frames in a row, FX_FRAME_W x FX_FRAME_H each, ring centred
      in each frame. Draw it centred on the tile under the lantern, scaled to the tower's
      range (the art ring is FX_RING_W px wide in the last frame), fading out as it plays.
  --preview DIR  writes DIR/lantern_post_sheet.png and DIR/lantern_post_in_game.png

No art is drawn here: code only cuts, keys, places and (in the preview) scales and fades.

Usage (from the project root): python tools/art/make_lantern_post.py [--preview preview]
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_bloated_sailor import snap, to_rgba, trim, drop_specks, shrink  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
TOWERS = ["lantern_post_1", "lantern_post_2", "lantern_post_3", "lantern_post_lens", "lantern_post_burner"]
TILE_W = 64     # game px


def columns_of(img_a, n, min_gap=3):
    """Split an alpha mask into n pieces at the n-1 widest empty column gaps."""
    cols = img_a.any(0)
    gaps, x = [], 0
    w = len(cols)
    while x < w:
        if not cols[x]:
            s = x
            while x < w and not cols[x]:
                x += 1
            if s > 0 and x < w and x - s >= min_gap:
                gaps.append((x - s, s, x))
        else:
            x += 1
    cuts = sorted(sorted(gaps, reverse=True)[:n - 1], key=lambda g: g[1])
    edges = [0] + [(s + e) // 2 for _, s, e in cuts] + [w]
    return list(zip(edges[:-1], edges[1:]))


def footing_width(img):
    """Width of the opaque pixels in the bottom fifth: the footing."""
    a = img[..., 3] > 0
    low = a[int(a.shape[0] * 0.8):]
    xs = np.nonzero(low.any(0))[0]
    return xs.max() - xs.min() + 1, (xs.max() + xs.min()) / 2


def clean_pulse(img):
    """The ring is amber on magenta, so the key leaves pink pixels where the two blended:
    near-magenta ones go, pinkish ones are put back on the ring's orange ramp."""
    r, g, b = (img[..., i].astype(int) for i in range(3))
    a = img[..., 3] > 0
    magenta = a & (r > 150) & (b > 120) & (g < 90)
    img[magenta] = 0
    pink = a & ~magenta & (b > g + 5)
    nb = np.minimum(b, (g * 0.45).astype(int))
    img[..., 2] = np.where(pink, nb, img[..., 2]).astype(np.uint8)
    return img


def main():
    # ---- towers
    rgb = np.array(Image.open(ROOT / "art/source/lantern_post.png").convert("RGB"))
    snapped, pitch, _ = snap(rgb)
    sheet = to_rgba(snapped)
    pieces = []
    for x0, x1 in columns_of(sheet[..., 3] > 0, len(TOWERS)):
        pieces.append(trim(drop_specks(trim(sheet[:, x0:x1].copy()))))
    widths = [footing_width(p)[0] for p in pieces]
    scale = (TILE_W - 4) / max(widths)
    out_dir = ROOT / "art" / "towers"
    out_dir.mkdir(parents=True, exist_ok=True)
    centred = []
    for name, p, fw in zip(TOWERS, pieces, widths):
        _, mid = footing_width(p)
        # pad so the footing's middle is the image's middle (the anchor is bottom middle)
        half = int(np.ceil(max(mid, p.shape[1] - 1 - mid)))
        img = np.zeros((p.shape[0], 2 * half + 1, 4), np.uint8)
        off = half - int(round(mid))
        img[:, off:off + p.shape[1]] = p
        Image.fromarray(img, "RGBA").save(out_dir / f"{name}.png")
        centred.append(img)
        print(f"{name}: {img.shape[1]}x{img.shape[0]} art px, footing {fw} px")
    dy = max(widths) / 4   # a 2:1 diamond's centre sits a quarter of its width above its front corner
    print(f"pitch {pitch:.3f}; TOWER_SCALE = {scale:.3f}; TOWER_TILE_DY = {dy:.0f} art px")

    # ---- pulse
    rgb = np.array(Image.open(ROOT / "art/source/lantern_pulse.png").convert("RGB"))
    psnap, ppitch, _ = snap(rgb)
    psheet = clean_pulse(to_rgba(psnap))
    frames = [trim(psheet[:, x0:x1].copy()) for x0, x1 in columns_of(psheet[..., 3] > 0, 4, min_gap=2)]
    fw = max(f.shape[1] for f in frames) + 2
    fh = max(f.shape[0] for f in frames) + 2
    strip = np.zeros((fh, fw * 4, 4), np.uint8)
    for i, f in enumerate(frames):
        y, x = (fh - f.shape[0]) // 2, i * fw + (fw - f.shape[1]) // 2
        strip[y:y + f.shape[0], x:x + f.shape[1]] = f
    (ROOT / "art" / "fx").mkdir(parents=True, exist_ok=True)
    Image.fromarray(strip, "RGBA").save(ROOT / "art/fx/lantern_pulse.png")
    print(f"pulse pitch {ppitch:.3f}; FX_FRAME_W = {fw}, FX_FRAME_H = {fh}, FX_RING_W = {frames[-1].shape[1]}")

    if "--preview" in sys.argv:
        pdir = Path(sys.argv[sys.argv.index("--preview") + 1])
        if not pdir.is_absolute():
            pdir = ROOT / pdir
        pdir.mkdir(parents=True, exist_ok=True)
        bg = (58, 66, 52, 255)
        gap = 16
        W = sum(c.shape[1] for c in centred) + gap * (len(centred) + 1)
        H = max(c.shape[0] for c in centred) + 2 * gap + fh + gap
        sh = Image.new("RGBA", (W, H), bg)
        x = gap
        top = max(c.shape[0] for c in centred)
        for c in centred:
            sh.alpha_composite(Image.fromarray(c, "RGBA"), (x, gap + top - c.shape[0]))
            x += c.shape[1] + gap
        pulse_y = gap + top + gap
        for i in range(4):
            sh.alpha_composite(Image.fromarray(strip[:, i * fw:(i + 1) * fw], "RGBA"), (gap + i * fw, pulse_y))
        sh.convert("RGB").resize((W * 2, H * 2), Image.NEAREST).save(pdir / "lantern_post_sheet.png")

        shot = ROOT / "preview" / "iso_night.png"
        if shot.exists():
            scene = Image.open(shot).convert("RGBA")
            # tile centres on the land of that screenshot, one tower each
            spots = [(424, 408), (488, 408), (552, 408), (616, 408), (680, 408)]
            # a pulse under the tier 3 post, frame 2, sized to a 1.5-tile radius, at 70%
            ring = strip[:, 1 * fw:2 * fw]
            ring_scale = (TILE_W * 3) / frames[-1].shape[1]
            r = Image.fromarray(ring, "RGBA")
            r = r.resize((round(r.width * ring_scale), round(r.height * ring_scale)), Image.NEAREST)
            ra = np.array(r); ra[..., 3] = (ra[..., 3] * 0.7).astype(np.uint8); r = Image.fromarray(ra)
            cx, cy = spots[2]
            scene.alpha_composite(r, (int(cx - r.width / 2), int(cy - r.height / 2)))
            for (cx, cy), c in zip(spots, centred):
                im = Image.fromarray(shrink(c, scale), "RGBA")
                foot_y = cy + (TILE_W / 4)  # front corner of the tile
                scene.alpha_composite(im, (int(cx - im.width / 2), int(foot_y - im.height)))
            crop = scene.crop((340, 230, 770, 470))
            crop.convert("RGB").resize((crop.width * 3, crop.height * 3), Image.NEAREST).save(pdir / "lantern_post_in_game.png")
        print("wrote previews to", pdir)


if __name__ == "__main__":
    main()
