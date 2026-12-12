# Tower art the game needs

**Delivered** by the art thread (art/enemies 57051dd) and wired in; the list below is what was asked for. Final layout notes are in art/CREDITS.md "Animated towers".

Three towers (owner's picks from the concept sheet): the Crow Roost, the Harpoon Stump and
the Witch Cauldron. Until these land, map props stand in (TowerTypes.STAND_IN); each file
below drops straight in at its path. Style and light as the drowned; transparent PNG sheets,
frames in a row, left to right.

## Tower bodies: art/towers/
Each frame 192 x 192 px, the base centred on the bottom middle at y 184 (shown ~45-75 px tall).
Each tower has 3 looks: tier 1-3 (`_1`, also used for `_2`/`_3` until they exist) and the two forks.

| File | Idle | Attack |
|---|---|---|
| crow_roost_1, crow_roost_murder, crow_roost_raven | 6 frames: crows shuffle and ruffle | 6 frames: a crow launches |
| harpoon_stump_1, harpoon_stump_whaler, harpoon_stump_chain | 4 frames | 8 frames (crank back, fire), in 4 rows: SE, SW, NW, NE |
| witch_cauldron_1, witch_cauldron_brimming, witch_cauldron_hex | 6 frames: bubbling, steam | 6 frames: the ladle flings a glob |

Name sheets `<look>_idle.png` and `<look>_attack.png`; a single still `<look>.png` works too.

## Shots and hits: art/fx/
- crow_fly.png: 4 flap frames, 48 x 48, facing right
- harpoon_bolt.png: 1 frame, 72 x 18, pointing right (code turns it)
- sludge_glob.png: 4 tumble frames, 32 x 32
- hit_feathers.png: 4 frames, 48 x 48
- hit_harpoon.png: 4 frames, 64 x 64
- hit_sludge.png: 6 frames, 128 x 64, flat on the ground
- sludge_puddle.png: 1 frame, 96 x 48, flat (code fades it)

## HUD: art/hud/
- icon_crow_roost.png, icon_harpoon_stump.png, icon_witch_cauldron.png: 40 x 40
- digits.png (optional): 0-9 in a row, 14 x 20 each, so counts match the art
