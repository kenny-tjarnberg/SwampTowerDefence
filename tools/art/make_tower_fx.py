"""Shots and hits for the three towers, cut from Gemini sheets (art/source/towers/).

fx_sheet.png (4x3 grid): feather puff 4, harpoon impact 4, muzzle smoke 3.
sludge_fx.png: glob tumble 4 (row 1), splash frames and a splat (measured boxes; the
ground tiles Gemini drew under them are dropped, keeping only the green and its outline).
The crow in flight and the harpoon bolts are made by make_crow_roost.py and
make_harpoon_stump.py.

python3 tools/art/make_tower_fx.py
"""
import numpy as np

from tower_kit import boxes, cells, grid, only_green, save, scaled


def fit(img, size, margin=2):
    s = min((size[0] - margin) / img.shape[1], (size[1] - margin) / img.shape[0])
    return scaled(img, s)


def row(frames, size, common=True):
    """One strip, every frame scaled by the same factor (the biggest frame fits)."""
    if common:
        s = min(min((size[0] - 2) / f.shape[1], (size[1] - 2) / f.shape[0]) for f in frames)
        frames = [scaled(f, s) for f in frames]
    else:
        frames = [fit(f, size) for f in frames]
    return np.concatenate([cells(f, size) for f in frames], 1)


def main():
    fx = grid("fx_sheet.png", 4, 3)
    save(row(fx[0:4], (48, 48)), "art/fx/feather_puff.png")
    save(row(fx[4:8], (64, 64)), "art/fx/harpoon_impact.png")
    sl = grid("sludge_fx.png", 4, 4)
    save(row(sl[0:4], (32, 32)), "art/fx/sludge_glob.png")
    B = [(0, 300, 340, 520), (345, 300, 680, 520), (690, 300, 1024, 520), (0, 545, 340, 770),
         (345, 545, 680, 770), (730, 590, 1000, 710), (0, 820, 340, 1000), (345, 820, 680, 1000)]
    sp = [only_green(p) for p in boxes("sludge_fx.png", B)]
    save(row([sp[i] for i in (0, 1, 2, 3, 6, 7)], (128, 64)), "art/fx/sludge_splash.png")
    save(cells(fit(sp[5], (96, 48)), (96, 48)), "art/fx/sludge_splat.png")


if __name__ == "__main__":
    main()


def icons():
    """tower_icons.png: 3 build-bar icons (40x40) and the digits 0-9 (14x20 each)."""
    B = [(i * 240 + 6, 4, i * 240 + 234, 236) for i in range(3)]
    for name, ic in zip(["crow_roost", "harpoon_stump", "witch_cauldron"], boxes("tower_icons.png", B)):
        save(cells(fit(ic, (40, 40), 2), (40, 40)), f"art/hud/icon_tower_{name}.png")
    D = [(i * 240 + 6, y0, i * 240 + 234, y1) for y0, y1 in ((248, 568), (578, 894)) for i in range(5)]
    digits = boxes("tower_icons.png", D)
    s = min(min(12 / d.shape[1], 20 / d.shape[0]) for d in digits)
    save(np.concatenate([cells(scaled(d, s), (14, 20)) for d in digits], 1), "art/hud/digits_bone.png")


if __name__ == "__main__":
    icons()
