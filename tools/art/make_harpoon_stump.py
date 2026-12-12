"""Harpoon Stump tower: three looks (base, whaler, chain), 4 facings, idle 4 + attack 8.

Sources (Gemini, art/source/towers/): harpoon_stumps.png (3 bare stumps) and
harpoon_parts_<look>.png (the gun alone aimed SE crank up, SE crank down, NE crank up,
NE crank down or a spare, then the harpoon alone aimed SE, NE and flat right).
Code only scales, mirrors and places those drawings: the gun sits on the stump, the
harpoon slides along the barrel's aim, the gun kicks back when it fires, and the muzzle
smoke comes from fx_sheet.png. SW and NW are mirrors of SE and NE.

Out: art/towers/harpoon_stump_<look>.png, 192 px frames, 8 columns, rows:
idle_se, idle_sw, idle_nw, idle_ne (4 frames each, padded), then attack_se, attack_sw,
attack_nw, attack_ne (8 frames). Footing centre at (96, 184).
art/fx/harpoon_bolt[_whaler|_chain].png: the shot, 72x18, pointing right.

python3 tools/art/make_harpoon_stump.py
"""
import numpy as np

from tower_kit import (BASE_Y, FRAME, frame, grid, mirror, paste, pieces, save, scaled,
                       cells)

LOOKS = {  # stump height and gun width (SE, crank up) in frame px,
           # which parts sheet cell is NE crank down (3 = its own, 2 = reuse crank up)
    "base": dict(stump_h=62, gun_w=94, ne2=2, drop=13),
    "whaler": dict(stump_h=72, gun_w=114, ne2=3, drop=8),
    "chain": dict(stump_h=68, gun_w=100, ne2=3, drop=8),
}
SE, NE = np.array([2.0, 1.0]) / 5 ** .5, np.array([2.0, -1.0]) / 5 ** .5
TOP = 0.13                 # gun bracket stands this far down the stump (its sawn top)


def ends(img, d):
    """(min point, max point) of the opaque pixels along direction d (x, y)."""
    ys, xs = np.nonzero(img[..., 3] > 0)
    proj = xs * d[0] + ys * d[1]
    def mean_at(sel):
        return np.array([xs[sel].mean(), ys[sel].mean()])
    return mean_at(proj <= proj.min() + 3), mean_at(proj >= proj.max() - 3)


def muzzle(gun, d):
    """Centre of the barrel's open end: the far end along the aim, averaged over a band."""
    ys, xs = np.nonzero(gun[..., 3] > 0)
    proj = xs * d[0] + ys * d[1]
    sel = proj >= proj.max() - 6
    return np.array([xs[sel].mean(), ys[sel].mean()])


def build(look, stump, guns, harps, smoke):
    cfg = LOOKS[look]
    sh, sw = stump.shape[:2]
    sx, sy = FRAME // 2 - sw // 2, BASE_Y - sh + 1
    mount = (FRAME / 2, sy + TOP * sh + cfg["drop"])
    rows = {}
    for face, d, g_up, g_dn, harp in (("se", SE, guns[0], guns[1], harps[0]),
                                       ("ne", NE, guns[2], guns[cfg["ne2"]], harps[1])):
        gh, gw = g_up.shape[:2]
        gx, gy = int(round(mount[0] - gw / 2)), int(round(mount[1] - gh + 1))
        mz = muzzle(g_up, d) + (gx, gy)
        tail, tip = ends(harp, d)
        length = np.linalg.norm(tip - tail)

        def draw(gun, kick=0.0, harp_tip=None, puff=None):
            f = frame()
            paste(f, stump, sx, sy)
            off = -d * kick
            if harp_tip is not None:
                # the harpoon first, so the barrel hides the part inside it
                pos = mz + d * harp_tip + off - tip
                paste(f, harp, int(round(pos[0])), int(round(pos[1])))
            paste(f, gun, int(round(gx + off[0])), int(round(gy + off[1])))
            if puff is not None:
                p = mz + off + d * 6
                ph, pw = puff.shape[:2]
                paste(f, puff, int(round(p[0] - pw / 2)), int(round(p[1] - ph / 2)))
            return f

        out = 0.38 * length          # how far a loaded harpoon sticks out
        idle = [draw(g_up, 0, out), draw(g_up, 0, out - 1), draw(g_dn, 0, out - 1),
                draw(g_dn, 0, out)]
        attack = [draw(g_up, 0, out), draw(g_dn, 1, out - 3), draw(g_up, 2, out - 6),
                  draw(g_up, 5, None, smoke[0]), draw(g_up, 3, None, smoke[1]),
                  draw(g_dn, 1, None, smoke[2]), draw(g_dn, 0, -0.45 * length),
                  draw(g_up, 0, out)]
        rows[face] = (idle, attack)
    flip = lambda fs: [mirror(f) for f in fs]
    pad = lambda fs: fs + [frame()] * (8 - len(fs))
    order = [rows["se"][0], flip(rows["se"][0]), flip(rows["ne"][0]), rows["ne"][0],
             rows["se"][1], flip(rows["se"][1]), flip(rows["ne"][1]), rows["ne"][1]]
    return np.concatenate([np.concatenate(pad(r), 1) for r in order], 0)


def main():
    stumps = sorted(pieces("harpoon_stumps.png", 20000, rows_h=2000), key=lambda p: p[1][0])
    stumps = [s for s, _ in stumps]
    fx = grid("fx_sheet.png", 4, 3)
    for i, look in enumerate(LOOKS):
        cfg = LOOKS[look]
        parts = [p for p, _ in pieces(f"harpoon_parts_{look}.png", 3000, rows_h=384, degrey="guide_harpoon_parts.png")]
        assert len(parts) == 7, (look, len(parts))
        s = scaled(stumps[i], cfg["stump_h"] / stumps[i].shape[0])
        gscale = cfg["gun_w"] / parts[0].shape[1]
        guns = [scaled(p, gscale) for p in parts[:4]]
        harps = [scaled(p, gscale) for p in parts[4:6]]
        smoke = [scaled(p, SMOKE_W[k] / p.shape[1]) for k, p in enumerate(fx[8:11])]
        save(build(look, s, guns, harps, smoke), f"art/towers/harpoon_stump_{look}.png")
        bolt = parts[6]
        b = scaled(bolt, min(70 / bolt.shape[1], 16 / bolt.shape[0]))
        name = "harpoon_bolt" + ("" if look == "base" else f"_{look}")
        save(cells(b, (72, 18)), f"art/fx/{name}.png")


SMOKE_W = [22, 30, 26]   # muzzle smoke widths in frame px (fx_sheet.png row 3)

if __name__ == "__main__":
    main()
