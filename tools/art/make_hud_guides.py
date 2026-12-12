"""Grey layout guides for the HUD sheets (docs/hud_art.md on main lists the pieces).

Each grey box is one piece at its on-screen aspect ratio, about 2.5x its 1280x720 size,
so Gemini paints every piece at the right shape. Writes art/source/hud/guide_*.png and
the boxes to art/source/hud/guide_boxes.json for the cutter.
"""
import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "source" / "hud"
W, H = 1376, 768
GREY, DARK = (128, 128, 128), (90, 90, 90)

SHEETS = {
    "panels": {
        "top_panel": (40, 30, 1336, 206),        # 620 x 84 -> x2.09
        "track_panel": (40, 260, 646, 406),      # 290 x 70
        "build_bar": (720, 240, 1159, 416),      # 210 x 84
        "menu_panel": (40, 460, 470, 735),       # 250 x 160
        "tip_panel": (680, 500, 1000, 660),      # 2:1
    },
    "buttons": {
        "start_button": (40, 40, 515, 150),      # 190 x 44 x2.5
        "small_button": (600, 40, 700, 140),     # 40 x 40
        "slot": (780, 30, 920, 170),             # 56 x 56
        "menu_row": (40, 240, 615, 340),         # 230 x 40
        "bar_back": (40, 420, 515, 440),         # 190 x 8
        "bar_fill": (40, 500, 515, 520),
    },
    "icons": {n: (60 + (i % 5) * 260, 80 + (i // 5) * 330, 60 + (i % 5) * 260 + 200, 80 + (i // 5) * 330 + 200)
              for i, n in enumerate(["icon_pause", "icon_speed", "icon_guide", "icon_fog", "icon_lights",
                                     "icon_dust", "icon_boss", "icon_lantern_post", "icon_fog_bellows",
                                     "icon_spike_barricade"])},
    "pips": {
        "pip_done": (120, 130, 280, 290), "pip_now": (560, 130, 720, 290), "pip_next": (1000, 130, 1160, 290),
        "pip_done_boss": (80, 400, 380, 700), "pip_now_boss": (520, 400, 820, 700), "pip_next_boss": (960, 400, 1260, 700),
    },
}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for sheet, boxes in SHEETS.items():
        im = Image.new("RGB", (W, H), (255, 0, 255))
        d = ImageDraw.Draw(im)
        for name, (x0, y0, x1, y1) in boxes.items():
            if sheet == "pips":
                d.ellipse((x0, y0, x1, y1), fill=GREY)
            elif sheet == "icons":
                d.rectangle((x0, y0, x1, y1), outline=GREY, width=4)
            else:
                d.rectangle((x0, y0, x1, y1), fill=GREY)
                if sheet == "panels":  # the plain middle that stretches
                    m = 34
                    d.rectangle((x0 + m, y0 + m, x1 - m, y1 - m), fill=DARK)
        im.save(OUT / f"guide_{sheet}.png")
    (OUT / "guide_boxes.json").write_text(json.dumps(SHEETS, indent=1))
    print("guides written")


if __name__ == "__main__":
    main()
