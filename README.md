# What the Bog Takes (prototype)

Tower defence spin-off of *What the Bog Brings*: every night the drowned march on the
Keeper's cabin, and Charlie holds them off by bending the fog and lighting the dark.
This folder is the first playable prototype, built in Godot 4.6 (GL Compatibility).
The design lives in the concept doc ("First prototype plan" section).

Open the folder in Godot 4.6.2 and press F5.

## Milestones
1. **Fog grid** (done): the Dock shore tile map, fog values per tile with spread,
   wind drift and thinning, the Keeper's Light burning a clearing, the fog shader
   overlay and a debug brush.
2. Lanes and enemies: pathing on the beach and channel, Bloated Sailor and Bone Crab,
   window lives and a lose screen.
3. Towers and light: building on dry, lit tiles; Lantern Post, Fog Bellows, Spike Barricade.
4. Charlie at night.
5. A full Tide.
6. Retry loop: Marks, mini Lore tree, save file.

## Layout
```
project.godot
scenes/main.tscn              milestone test bed (builds everything in main.gd)
scripts/main.gd               sim loop, debug brush, HUD, wind vane, preview screenshots
scripts/fog/fog_grid.gd       FogGrid: the fog simulation, pure data, tested headless
scripts/fog/fog_overlay.gd    FogOverlay: copies the grid into a 16x12 texture for the shader
shaders/fog_overlay.gdshader  wispy, dithered fog drawn from that texture
scripts/map/isle_map.gd       IsleMap: the Dock shore layout and placeholder tile drawing
tests/run_tests.gd            headless test runner
docs/numbers.md               first-pass tuning numbers
preview/                      screenshots for check-ins
```

## Tests
```
Godot_v4.6.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
```
Exit code 0 means everything passed.

## Preview screenshots
```
Godot_v4.6.2-stable_win64_console.exe --path . -- --shot=res://preview/name.png --shot-wait=3 [--numbers]
```
