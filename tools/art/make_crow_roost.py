"""Crow Roost tower: three looks (roost, murder, raven), each an idle and an attack strip.

Sources (Gemini, art/source/towers/): crow_trees.png (3 bare trees: roost, murder,
raven) and crows.png (18 crow poses: 6 perched idle, 6 perched attack, 6 flying).
Code only scales, mirrors and places those drawings: each frame is a tree with crows
set on its branches, and a crow's pose is swapped from frame to frame.

Out: art/towers/crow_roost_{base,murder,raven}.png, 192 px frames,
row 0 = idle (6), row 1 = attack (6, padded), footing centre at (96, 184).
art/fx/crow_flight.png: 4 flap frames, 48x48, facing right.

python3 tools/art/make_crow_roost.py
"""
import numpy as np

from tower_kit import (BASE_Y, FRAME, frame, mirror, paste, paste_feet, pieces, save,
                       scaled, cells)

TREE_H = 150                 # roost tree height in frame px (shown ~70 px in game)
CROW_SCALE_OF_TREE = 0.16    # a sitting crow is this tall against the roost tree
# crows.png order
SIT, ALERT, PREEN, PUFF, TURN, CAW = range(6)
CROUCH, RAISE, THREAT, LEAP, AGGRO, LAND = range(6, 12)
FLY = [12, 13, 14, 16]       # wings up high, up mid, flat, down low

# perches: (x, y) of a crow's feet in tree px (top-left of the trimmed tree), facing
# +1 right / -1 left. The first perch is the one that launches in the attack.
PERCHES = {
    "base": [((92, 31), 1), ((20, 22), -1), ((57, 12), 1), ((26, 64), -1), ((96, 70), 1),
],
    "murder": [((106, 40), 1), ((16, 44), -1), ((40, 18), -1), ((64, 6), 1), ((88, 18), 1),
               ((12, 74), -1), ((112, 72), 1), ((32, 58), 1), ((84, 50), -1)],
    "raven": [((35, 37), 1)],
}
RAVEN_SIZE = 1.8             # the raven is this many times a crow


RAVEN_IDLE = [ALERT, ALERT, TURN, TURN, ALERT, CAW]


def idle_pose(i, f, look=""):
    """Each crow does one move per loop, at its own time (the lone raven does more)."""
    if look == "raven":
        return RAVEN_IDLE[f]
    acts = [PREEN, TURN, CAW, PUFF, TURN, PREEN]
    rest = SIT if i % 2 else ALERT
    return acts[i % len(acts)] if f == (i * 2 + i // 3) % 6 else rest


def build(look, tree, crows, crow_scale):
    th, tw = tree.shape[:2]
    tx, ty = FRAME // 2 - tw // 2, BASE_Y - th + 1
    perches = PERCHES[look]
    size = crow_scale * (RAVEN_SIZE if look == "raven" else 1)
    sprite = {}

    def crow(pose, face):
        key = (pose, face)
        if key not in sprite:
            img = scaled(crows[pose], size)
            sprite[key] = img if face > 0 else mirror(img)
        return sprite[key]

    def draw(poses):
        f = frame()
        paste(f, tree, tx, ty)
        for ((px, py), face), pose in zip(perches, poses):
            if pose is None:
                continue
            dx, dy = 0, 0
            if pose == LEAP:  # off the branch, up and away
                dx, dy = 4 * face, -int(10 * size / crow_scale)
            paste_feet(f, crow(pose, face), tx + px + dx, ty + py + dy)
        return f

    n = len(perches)
    idle = [draw([idle_pose(i, k, look) for i in range(n)]) for k in range(6)]
    launch = [CROUCH, RAISE, LEAP, None, None, LAND]
    flinch = [None, None, None, CAW, PUFF, None]
    attack = []
    for k in range(6):
        poses = [launch[k]]
        for i in range(1, n):
            poses.append(flinch[k] if flinch[k] is not None and i % 2 else
                         (THREAT if k == 2 and i % 3 == 0 else idle_pose(i, 0)))
        attack.append(draw(poses))
    return np.concatenate([np.concatenate(idle, 1), np.concatenate(attack, 1)], 0)


def main():
    trees = [t for t, _ in pieces("crow_trees.png", 20000)]
    crows = [c for c, _ in pieces("crows.png", 3000)]
    assert len(trees) == 3 and len(crows) == 18, (len(trees), len(crows))
    tree_scale = TREE_H / trees[0].shape[0]
    crow_scale = CROW_SCALE_OF_TREE * TREE_H / crows[SIT].shape[0]
    for look, tree in zip(["base", "murder", "raven"], trees):
        # the raven tree is drawn taller: keep it low enough for the big bird on top
        t = scaled(tree, 128 / tree.shape[0]) if look == "raven" else scaled(tree, tree_scale)
        save(build(look, t, crows, crow_scale), f"art/towers/crow_roost_{look}.png")
    # the crow in flight (shot): same drawing, sized to fill a 48 px cell
    fs = 44 / max(crows[i].shape[1] for i in FLY)
    save(np.concatenate([cells(scaled(crows[i], fs), (48, 48)) for i in FLY], 1),
         "art/fx/crow_flight.png")


if __name__ == "__main__":
    main()
