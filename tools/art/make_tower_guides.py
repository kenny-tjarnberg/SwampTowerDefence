"""Grey layout guides for the animated tower sheets (sent to Gemini, never used in game).

Each sheet is 6 columns x 2 rows of animation frames on magenta (1376x768, 16:9):
row 1 = idle frames, row 2 = attack frames. Every cell gets a flat grey 2:1 ground
ellipse where the tower stands, so all frames share one footing, plus grey hints for
the parts that must move (a launching crow, a harpoon, a ladle).

python3 tools/art/make_tower_guides.py
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "source" / "towers"
W, H, COLS, ROWS = 1376, 768, 6, 2
CW, CH = W // COLS, H // ROWS
GROUND_Y = CH - 34          # footing centre inside a cell
MAGENTA, GREY, DARK = (255, 0, 255), (150, 150, 150), (95, 95, 95)


def base():
    im = Image.new("RGB", (W, H), MAGENTA)
    d = ImageDraw.Draw(im)
    for r in range(ROWS):
        for c in range(COLS):
            cx, gy = c * CW + CW // 2, r * CH + GROUND_Y
            d.ellipse((cx - 52, gy - 20, cx + 52, gy + 20), fill=GREY)
    return im, d


def crow(d, x, y, pose):
    """A grey bird hint: 'sit' (oval), 'wings' (oval + raised wings), 'fly' (spread)."""
    d.ellipse((x - 11, y - 8, x + 11, y + 8), fill=DARK)
    d.ellipse((x + 6, y - 14, x + 16, y - 4), fill=DARK)  # head, facing right
    if pose == "wings":
        d.polygon([(x - 6, y - 4), (x - 26, y - 34), (x + 2, y - 8)], fill=DARK)
        d.polygon([(x + 2, y - 4), (x + 8, y - 38), (x + 10, y - 6)], fill=DARK)
    if pose == "fly":
        d.polygon([(x - 4, y - 2), (x - 36, y - 18), (x - 30, y + 2)], fill=DARK)
        d.polygon([(x + 4, y - 2), (x + 30, y - 26), (x + 26, y + 2)], fill=DARK)


def crow_roost():
    im, d = base()
    # attack row: one crow on the upper right branch launches up and to the right
    path = [("sit", 40, -215), ("wings", 42, -222), ("fly", 62, -262), None, None, ("wings", 42, -230)]
    for c, step in enumerate(path):
        if step:
            pose, dx, dy = step
            crow(d, c * CW + CW // 2 + dx, CH + GROUND_Y + dy, pose)
    im.save(OUT / "guide_crow_roost.png")


def harpoon():
    """Launcher parts sheet, 21:9: 7 columns (states) x 2 rows (SE facing, NE facing).
    Each cell: a grey mount block at the bottom and a grey line for the harpoon's
    direction (iso 2:1), shorter or missing where the harpoon is pulled back or gone."""
    w, h, cols = 1584, 672, 7
    cw, ch = w // cols, h // 2
    im = Image.new("RGB", (w, h), MAGENTA)
    d = ImageDraw.Draw(im)
    # harpoon line per state: (back, front) along the aim, in px from the mount
    states = [(-70, 95), (-70, 95), (-85, 80), None, None, (-70, 20), (-70, 95)]
    for r, up in enumerate((False, True)):
        for c, st in enumerate(states):
            mx, my = c * cw + cw // 2 - 10, r * ch + ch - 70
            d.rectangle((mx - 26, my, mx + 26, my + 40), fill=GREY)        # mount
            d.rectangle((mx - 8, my - 22, mx + 8, my), fill=GREY)
            sy = -0.5 if up else 0.5
            ax, ay = mx, my - 34
            d.line((ax - 60, ay - 60 * sy, ax + 60, ay + 60 * sy), fill=GREY, width=22)  # gun body
            if st:
                b, f = st
                d.line((ax + b, ay + b * sy, ax + f, ay + f * sy), fill=DARK, width=7)
    im.save(OUT / "guide_harpoon.png")


def harpoon_parts():
    """Parts sheet, 16:9, 4 x 2 cells. Row 1: the gun alone (no harpoon) aimed SE
    crank up, SE crank down, NE crank up, NE crank down. Row 2: the harpoon alone
    aimed SE, aimed NE, pointing right (the shot), and an empty cell."""
    cols = 4
    cw, ch = W // cols, H // 2
    im = Image.new("RGB", (W, H), MAGENTA)
    d = ImageDraw.Draw(im)
    for c, up in enumerate((False, False, True, True)):
        mx, my = c * cw + cw // 2, ch - 60
        d.rectangle((mx - 30, my, mx + 30, my + 44), fill=GREY)
        d.rectangle((mx - 9, my - 24, mx + 9, my), fill=GREY)
        sy = -0.5 if up else 0.5
        ax, ay = mx, my - 38
        d.line((ax - 75, ay - 75 * sy, ax + 75, ay + 75 * sy), fill=GREY, width=28)
    for c, sy in enumerate((0.5, -0.5, 0.0)):
        cx, cy = c * cw + cw // 2, ch + ch // 2
        d.line((cx - 120, cy - 120 * sy, cx + 120, cy + 120 * sy), fill=DARK, width=9)
    im.save(OUT / "guide_harpoon_parts.png")


if __name__ == "__main__":
    harpoon_parts()
    crow_roost()
    harpoon()
    print("wrote guides to", OUT.relative_to(ROOT))
