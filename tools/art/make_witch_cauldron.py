"""Witch Cauldron tower: three looks (base, brimming, hex), idle 6 + attack 6.

Sources (Gemini, art/source/towers/): cauldrons.png (3 cauldrons with a calm brew and
a small fire) and cauldron_parts.png (4x4 grid: bubble frames, steam wisps, fire
flickers, ladle poses). Code only scales, tints and places those drawings: bubbles
rise and burst on the brew, steam curls up, the fire flickers, and in the attack the
ladle scoops, swings and flings a glob (the glob is the shot, art/fx/sludge_glob.png).

Out: art/towers/witch_cauldron_<look>.png, 192 px frames, row 0 idle (6), row 1
attack (6), footing centre at (96, 184).

python3 tools/art/make_witch_cauldron.py
"""
import numpy as np

from tower_kit import (BASE_Y, FRAME, frame, grid, mirror, paste, pieces, save, scaled)

# height in frame px; brew surface centre and half width, fire centre, as fractions
# of the trimmed cauldron (x from the left, y from the top)
LOOKS = {
    "base": dict(h=100, surf=(0.47, 0.16), half=0.28, fire=(0.5, 0.7)),
    "brimming": dict(h=122, surf=(0.47, 0.17), half=0.32, fire=(0.5, 0.72)),
    "hex": dict(h=108, surf=(0.5, 0.16), half=0.29, fire=(0.5, 0.74)),
}
HEX_TINT = np.array([1.25, 1.05, 0.35])   # bubbles and steam take the hex brew's yellow-green


def tint(img, mul):
    out = img.copy()
    out[..., :3] = np.clip(out[..., :3] * mul, 0, 255).astype(np.uint8)
    return out


def build(look, body, parts):
    cfg = LOOKS[look]
    bh, bw = body.shape[:2]
    bx, by = FRAME // 2 - bw // 2, BASE_Y - bh + 1
    sx, sy = bx + cfg["surf"][0] * bw, by + cfg["surf"][1] * bh
    half = cfg["half"] * bw
    fx_, fy_ = bx + cfg["fire"][0] * bw, by + cfg["fire"][1] * bh
    k = bw / 88                                  # part sizes follow the pot's size
    bub = [scaled(p, s * k / p.shape[1]) for p, s in zip(parts[0:4], (8, 15, 16, 14))]
    steam = [scaled(p, 13 * k / p.shape[1]) for p in parts[4:8]]
    fire = [scaled(p, 30 * k / p.shape[1]) for p in parts[8:12]]
    ladle = [scaled(p, 52 * k / max(p.shape)) for p in parts[12:16]]
    if look == "hex":
        bub = [tint(b, HEX_TINT) for b in bub]
        steam = [tint(s, HEX_TINT) for s in steam]
    front = body.copy()
    front[: int(cfg["surf"][1] * bh)] = 0        # the pot below the brew line hides a ladle in it

    def put(f, img, cx, cy):
        h, w = img.shape[:2]
        paste(f, img, int(round(cx - w / 2)), int(round(cy - h / 2)))

    # three bubbles on the brew, each running its 4 frames at its own time (or resting)
    spots = [(-0.45, 0.05), (0.35, -0.05), (0.0, 0.08)]
    phase = [0, 2, 4]

    def bubbles(f, t):
        for (ox, oy), ph in zip(spots, phase):
            i = (t - ph) % 6
            if i < 4:
                b = bub[i]
                put(f, b, sx + ox * half, sy + oy * half - b.shape[0] / 2 + 2)

    def draw(t, ladle_pose=None, glob=None):
        f = frame()
        paste(f, body, bx, by)
        put(f, fire[t % 4], fx_, fy_ - fire[0].shape[0] * 0.25)
        bubbles(f, t)
        s = steam[t % 4]
        put(f, s, sx - half * 0.2 + (t % 2) * 2, sy - s.shape[0] / 2 - 4 - (t % 3) * 2)
        if ladle_pose is not None:
            lp, (lx, ly) = ladle_pose
            l = mirror(ladle[lp])                # handle towards the upper left
            put(f, l, sx + lx * half, sy + ly * half)
            paste(f, front, bx, by)
        if glob is not None:
            put(f, glob[0], sx + glob[1] * half, sy + glob[2] * half)
        return f

    rest = (0, (0.25, -0.35))
    idle = [draw(t, rest) for t in range(6)]
    attack = [draw(0, rest), draw(1, (1, (0.55, -0.95))), draw(2, (2, (0.2, -1.6))),
              draw(3, (3, (0.95, -0.9)), (parts[16], 1.5, -1.7)), draw(4, (3, (0.95, -0.9))),
              draw(5, rest)]
    return np.concatenate([np.concatenate(idle, 1), np.concatenate(attack, 1)], 0)


def main():
    bodies = [b for b, _ in sorted(pieces("cauldrons.png", 20000, rows_h=2000),
                                     key=lambda p: p[1][0])]
    parts = grid("cauldron_parts.png", 4, 4)
    glob = grid("sludge_fx.png", 4, 4)[0]
    for look, body in zip(LOOKS, bodies):
        b = scaled(body, LOOKS[look]["h"] / body.shape[0])
        g = scaled(glob, 14 * b.shape[1] / 88 / glob.shape[1])
        save(build(look, b, parts + [g]), f"art/towers/witch_cauldron_{look}.png")


if __name__ == "__main__":
    main()
