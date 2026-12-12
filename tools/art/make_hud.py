"""Cut the HUD pieces listed in docs/hud_art.md from five Gemini sheets.

Inputs (art/source/hud/, one flash call each, see art/ART_LOG.md):
  hud_panels.png           five 9-slice panel frames (traced over guide_panels.png)
  hud_buttons.png          START, small button, build slot, menu row, bar groove, bar fill
  hud_buttons_pressed.png  an edit call of that sheet: the four buttons pressed / on
  hud_icons.png            ten icons (traced into guide_icons.png's boxes; labels ignored)
  hud_pips.png             three moon pips and three boss-night frames
The guide boxes are in guide_boxes.json (tools/art/make_hud_guides.py).

Outputs: art/hud/<name>.png at the listed on-screen size (1280 x 720, 1x). Hover is the
normal look brightened, disabled is it greyed and darkened: code only tints Gemini's art.
  --preview DIR  writes DIR/hud_pieces.png and DIR/hud_in_game.png (a mock-up over a shot)

Usage (from the project root): python tools/art/make_hud.py [--preview preview]
"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cut_sheet import magenta_mask, find_blobs  # noqa: E402
from make_bloated_sailor import trim, drop_specks, shrink  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "source" / "hud"
OUT = ROOT / "art" / "hud"
BOXES = json.loads((SRC / "guide_boxes.json").read_text())

SIZES = {
    "top_panel": (620, 84), "track_panel": (290, 70), "build_bar": (210, 84),
    "menu_panel": (250, 160), "tip_panel": (120, 60),
    "start_button": (190, 44), "small_button": (40, 40), "slot": (56, 56), "menu_row": (230, 40),
    "bar_back": (190, 8), "bar_fill": (190, 8),
    "icon_pause": (24, 24), "icon_speed": (24, 24), "icon_guide": (24, 24), "icon_fog": (24, 24),
    "icon_lights": (40, 40), "icon_dust": (40, 40), "icon_boss": (26, 26),
    "icon_lantern_post": (40, 40), "icon_fog_bellows": (40, 40), "icon_spike_barricade": (40, 40),
    "pip_done": (16, 16), "pip_now": (16, 16), "pip_next": (16, 16),
    "pip_done_boss": (30, 30), "pip_now_boss": (30, 30), "pip_next_boss": (30, 30),
}
BUTTONS = ["start_button", "small_button", "slot", "menu_row"]


def keyed(sheet_name):
    rgb = np.array(Image.open(SRC / sheet_name).convert("RGB"))
    a = np.where(magenta_mask(rgb), 0, 255).astype(np.uint8)
    # Magenta-tinted fringe left by the key: recolour to the dark outline.
    r, g, b = (rgb[..., i].astype(int) for i in range(3))
    fringe = (a > 0) & (r > g + 50) & (b > g + 50)
    rgb = rgb.copy()
    rgb[fringe] = (28, 20, 18)
    img = np.dstack([rgb, a])
    img[a == 0, :3] = 0
    return img


def cut_blob(img, box):
    """The piece Gemini drew for a guide box: the blob that overlaps the box most
    (Gemini sometimes draws a piece a little longer or lower than its box)."""
    fg = img[..., 3] > 0
    x0, y0, x1, y1 = box
    best, pick = 0, None
    blobs, owner = find_blobs(fg, 200)
    for (by0, by1, bx0, bx1), k in blobs:
        ov = max(0, min(x1, bx1) - max(x0, bx0)) * max(0, min(y1, by1) - max(y0, by0))
        if ov > best:
            best, pick = ov, ((by0, by1, bx0, bx1), k)
    (by0, by1, bx0, bx1), k = pick
    piece = img[by0:by1, bx0:bx1].copy()
    piece[owner[by0:by1, bx0:bx1] != k] = 0   # only this blob, not a neighbour's corner
    return trim(piece)


def cut_in_order(img, n):
    """The sheet's blobs in reading order (for sheets where Gemini moved pieces off
    their boxes but kept their order: the buttons sheets)."""
    blobs, owner = find_blobs(img[..., 3] > 0, 200)
    assert len(blobs) == n, f"expected {n} pieces, found {len(blobs)}"
    out = []
    for (by0, by1, bx0, bx1), k in blobs:
        piece = img[by0:by1, bx0:bx1].copy()
        piece[owner[by0:by1, bx0:bx1] != k] = 0
        out.append(trim(piece))
    return out


def cut(img, box, margin=24, inset=0):
    x0, y0, x1, y1 = box
    if inset:
        x0, y0, x1, y1 = x0 + inset, y0 + inset, x1 - inset, y1 - inset
        margin = 0
    H, W = img.shape[:2]
    piece = img[max(0, y0 - margin):min(H, y1 + margin), max(0, x0 - margin):min(W, x1 + margin)].copy()
    return trim(drop_specks(piece, 20))


def fit(piece, size):
    """Shrink a piece to its on-screen size (Lanczos on premultiplied colour, hard alpha)."""
    h, w = piece.shape[:2]
    small = shrink(piece, 1.0)  # premultiply/clean only
    im = Image.fromarray(small, "RGBA")
    arr = np.array(im).astype(float)
    arr[..., :3] *= arr[..., 3:4] / 255.0
    im = Image.fromarray(arr.astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)
    out = np.array(im).astype(float)
    a = out[..., 3]
    out[..., :3] = np.where(a[..., None] > 0, out[..., :3] * 255.0 / np.maximum(a[..., None], 1), 0)
    out = np.clip(out, 0, 255).astype(np.uint8)
    out[..., 3] = np.where(a > 100, 255, 0)
    out[out[..., 3] == 0, :3] = 0
    return out


def tint(img, mul, add=(0, 0, 0), grey=0.0):
    out = img.astype(float)
    rgb = out[..., :3]
    if grey:
        lum = rgb @ np.array([0.3, 0.59, 0.11])
        rgb = rgb * (1 - grey) + lum[..., None] * grey
    rgb = rgb * mul + np.array(add)
    out[..., :3] = np.clip(rgb, 0, 255)
    return out.astype(np.uint8)


def save(arr, name):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(arr, "RGBA").save(OUT / f"{name}.png")


def main():
    made = {}
    panels = keyed("hud_panels.png")
    for name, box in BOXES["panels"].items():
        made[name] = fit(cut_blob(panels, box), SIZES[name])
    names = list(BOXES["buttons"])
    normal = cut_in_order(keyed("hud_buttons.png"), len(names))
    pressed = cut_in_order(keyed("hud_buttons_pressed.png"), len(names))
    for i, name in enumerate(names):
        n = fit(normal[i], SIZES[name])
        if name in BUTTONS:
            made[f"{name}_normal"] = n
            made[f"{name}_pressed"] = fit(pressed[i], SIZES[name])
            made[f"{name}_hover"] = tint(n, 1.18, (10, 6, -4))
            made[f"{name}_disabled"] = tint(n, 0.6, grey=0.75)
        else:
            made[name] = n
    icons = keyed("hud_icons.png")
    for name, box in BOXES["icons"].items():
        made[name] = fit(cut(icons, box, inset=6), SIZES[name])
    pips = keyed("hud_pips.png")
    for name, box in BOXES["pips"].items():
        made[name] = fit(cut_blob(pips, box), SIZES[name])
    for name, arr in made.items():
        save(arr, name)
    print(f"wrote {len(made)} pieces to art/hud/")

    if "--preview" in sys.argv:
        pdir = Path(sys.argv[sys.argv.index("--preview") + 1])
        if not pdir.is_absolute():
            pdir = ROOT / pdir
        pdir.mkdir(parents=True, exist_ok=True)
        # every piece on a dark board, 2x
        names = sorted(made)
        x = y = 8; rowh = 0
        board = Image.new("RGBA", (700, 460), (24, 28, 26, 255))
        for n in names:
            im = Image.fromarray(made[n], "RGBA")
            if x + im.width > 692:
                x, y = 8, y + rowh + 8; rowh = 0
            board.alpha_composite(im, (x, y)); x += im.width + 8; rowh = max(rowh, im.height)
        board.convert("RGB").resize((1400, 920), Image.NEAREST).save(pdir / "hud_pieces.png")
        # a mock-up over the game's placeholder-HUD shot (preview/hud_dusk.png from main), at the same places
        shot = ROOT / "preview" / "hud_dusk.png"
        if shot.exists():
            sc = Image.open(shot).convert("RGBA")
            P = lambda n, xy: sc.alpha_composite(Image.fromarray(made[n], "RGBA"), xy)
            font = ImageFont.load_default(size=22)
            small = ImageFont.load_default(size=13)
            d = ImageDraw.Draw(sc)
            P("top_panel", (330, 6)); P("track_panel", (8, 6)); P("build_bar", (535, 628))
            for i, (n, ic) in enumerate((("small_button_normal", "icon_pause"), ("small_button_pressed", "icon_speed"))):
                P(n, (445 + i * 50, 28)); P(ic, (453 + i * 50, 36))
            for i, ic in enumerate(("icon_guide", "icon_fog")):
                P("small_button_normal", (745 + i * 50, 28)); P(ic, (753 + i * 50, 36))
            P("start_button_normal", (545, 20)); d.text((640, 42), "START", font=font, anchor="mm", fill=(240, 222, 170))
            P("bar_back", (545, 70)); P("bar_fill", (545, 70))
            P("icon_lights", (360, 22)); d.text((380, 76), "4", font=small, anchor="mm", fill=(240, 222, 170))
            P("icon_dust", (870, 22)); d.text((890, 76), "8", font=small, anchor="mm", fill=(240, 222, 170))
            pips = ["pip_now", "pip_next", "pip_next", "pip_next", "pip_next_boss", "pip_next", "pip_next", "pip_next", "pip_next", "pip_next_boss"]
            px = 24
            for p in pips:
                im = made[p]; yy = 40 - im.shape[0] // 2
                P(p, (px, yy))
                if p.endswith("boss"):
                    P("icon_boss", (px + 2, yy + 2))
                px += im.shape[1] + 6
            for i, ic in enumerate(("icon_lantern_post", "icon_fog_bellows", "icon_spike_barricade")):
                P("slot_pressed" if i == 0 else "slot_normal", (545 + i * 66, 636)); P(ic, (553 + i * 66, 644))
            P("menu_panel", (716, 296))
            for i, (ic, t) in enumerate((("icon_lantern_post", "Lantern Post  3"), ("icon_fog_bellows", "Fog Bellows  4"),
                                         ("icon_spike_barricade", "Spike Barricade  3"))):
                P("menu_row_hover" if i == 0 else "menu_row_normal", (726, 326 + i * 44))
                im = Image.fromarray(made[ic], "RGBA").resize((28, 28), Image.LANCZOS)
                sc.alpha_composite(im, (734, 332 + i * 44))
                d.text((772, 346 + i * 44), t, font=small, anchor="lm", fill=(240, 222, 170))
            sc.convert("RGB").save(pdir / "hud_in_game.png")
        print("wrote previews to", pdir)


if __name__ == "__main__":
    main()
