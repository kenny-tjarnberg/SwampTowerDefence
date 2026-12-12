"""Animated preview of every tower look: idle loop twice, then the attack.
python3 tools/art/preview_towers.py out.gif out_sheet.png"""
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
F = 192
LOOKS = [("crow_roost", l, 6, 6, 0, 1) for l in ("base", "murder", "raven")] + \
        [("harpoon_stump", l, 4, 8, 0, 4) for l in ("base", "whaler", "chain")] + \
        [("witch_cauldron", l, 6, 6, 0, 1) for l in ("base", "brimming", "hex")]


def seq(sheet, n_idle, n_att, r_idle, r_att):
    idle = [sheet.crop((i * F, r_idle * F, (i + 1) * F, (r_idle + 1) * F)) for i in range(n_idle)]
    att = [sheet.crop((i * F, r_att * F, (i + 1) * F, (r_att + 1) * F)) for i in range(n_att)]
    return idle * 2 + att


seqs = [seq(Image.open(ROOT / f"art/towers/{t}_{l}.png"), *a) for t, l, *a in LOOKS]
n = 24
frames = []
for k in range(n):
    c = Image.new("RGBA", (F * 3, F * 3), (34, 44, 36, 255))
    for j, s in enumerate(seqs):
        c.alpha_composite(s[k % len(s)], ((j % 3) * F, (j // 3) * F))
    frames.append(c.convert("RGB"))
frames[0].save(sys.argv[1], save_all=True, append_images=frames[1:], duration=120, loop=0)
frames[0].save(sys.argv[2])
