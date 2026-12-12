# Where the art comes from

Every picture here so far is copied unchanged from the main game, What the Bog Brings
(D:\Projects\SwampGame), where it was made with Gemini in the raft's style:

| Here | From SwampGame |
|---|---|
| tiles/banks.png | art/tiles/banks.png (isometric ground with earth banks, tools/art/make_edges.py) |
| tiles/water_surface.png | art/tiles/water_surface.png |
| tiles/dock.png | art/tiles/dock.png |
| props/*.png | art/props/raft/ (2x art, shown at half size or smaller) |

New art for the tower defence (towers, the drowned) comes from Gemini through the same
pipeline as the main game, run in a cloud session; every call goes in art/ART_LOG.md.

## The drowned

| File | Made by |
|---|---|
| enemies/bloated_sailor.png | One Gemini Flash call (`tools/art/jobs/bloated_sailor.json`, sheet `source/bloated_sailor.png`, raft style reference `source/ref_scrap_raft.png`), cut and animated by `tools/art/make_bloated_sailor.py` |
| enemies/bone_crab.png | One Gemini Flash call (`tools/art/jobs/bone_crab.json`, sheet `source/bone_crab.png`), cut and animated by `tools/art/make_bone_crab.py` |

`bloated_sailor.png`: 8 columns x 4 rows of 224 x 224 frames at Gemini's own pixel size
(1 art pixel = 1 texel). Rows: walk_se, walk_sw, walk_nw, walk_ne; play at about 8 fps.
Feet on y = 216, the body centred on x = 112. The figure is about 198 px tall: draw it at
scale 0.212 for a 42 px sailor (Charlie is 40), with linear filtering and mipmaps on
so it shrinks cleanly. The south-west and north-east rows are mirrors made in code; the
walk (stepping legs, footfall bob, waddle) is made in code from one still per view.

`bone_crab.png`: 8 columns x 4 rows of 128 x 128 frames, same rows, leg tips on y = 120,
the skull centred on x = 64. Play at about 14 fps; draw at scale 0.268 for a crab about
30 px wide. The scuttle (left and right legs taking turns, a small bob) is made in code.
Its Gemini pixels are bigger (5.7 source px against the sailor's 3.6), so it shows at a
larger scale; both end up with about the same on-screen pixel size.

Lessons: the magenta key leaves dark purple pixels on the outline; the cutter turns edge
pixels of that hue into outline colour. Keep purple and pink out of the prompt for the
drowned (their skin is grey-green) so the key never eats them.

## Towers and effects

| File | Made by |
|---|---|
| towers/lantern_post_1, _2, _3, _lens, _burner.png | One Gemini Flash call (`tools/art/jobs/lantern_post.json`, sheet `source/lantern_post.png`; refs: the raft and the main game's folk lantern pole, `source/ref_folk_lantern_pole.png`), cut by `tools/art/make_lantern_post.py` |
| fx/lantern_pulse.png | Gemini Flash (`tools/art/jobs/lantern_pulse_2.json`, sheet `source/lantern_pulse_2.png`), traced over a grey 2:1 layout guide (`source/guide_lantern_pulse_2.png`). Replaces the first pulse (`source/lantern_pulse.png`, too small: its thin rings broke up when scaled) |
| fx/range_ring.png | Gemini Flash (`tools/art/jobs/range_ring.json`), traced over `source/guide_range_ring.png` |
| towers/fog_bellows.png | Gemini Flash idle (`jobs/fog_bellows.json`), then two edit calls for the puff (`fog_bellows_half`, `fog_bellows_shut`) |
| towers/spike_barricade.png | Gemini Flash (`jobs/spike_barricade.json`), then an edit call for the damaged look (`spike_barricade_damaged`) |
| fx/fog_blast.png | Gemini Flash (`jobs/fog_blast.json`) |

Milestone 3 art is cut by `tools/art/make_milestone3_art.py`.

Lantern Post: tier 1, 2, 3, then tier 4 path A (Lighthouse Lens) or path B (Burner Lantern),
as in the design doc. Each PNG's bottom middle is the front corner of its footing; the tile
centre is 14 art px above it. Draw all five at scale 1.071 so the footings fit a 64 x 32 tile.
All lanterns are drawn lit.

Light pulse: 4 frames of 122 x 66 in a row, the ring centred in each (all four rings
are about the same size, 120 px wide, getting thinner and dimmer: grow the sprite while
it plays). Play once per shot, centred on the tower's tile, scaled to the tower's range
and fading out.

Range ring (`fx/range_ring.png`): one thin flat ring, 232 x 124, centred on the tower.

Fog Bellows (`towers/fog_bellows.png`): 3 frames of 193 x 173 in a row: idle, half
squeezed with a small puff, shut with a big puff (play idle, half, shut, half, idle).
Spike Barricade (`towers/spike_barricade.png`): 2 frames of 181 x 178: whole, damaged.
For both, the footing's front corner is at the middle of the frame, row 167 for the
bellows (its puff hangs 5 px lower) and row 177, the bottom, for the barricade; draw the bellows
at scale 0.326 and the barricade at 0.313 (footing 56 game px wide). They stand about
54 to 56 game px tall: under the cabin, a bit taller than Charlie (40).
Fog blast (`fx/fog_blast.png`): 4 frames of 90 x 43, bottoms on one line, the cloud's
left end at x = 0 of each frame: put that end at the bellows' nozzle and let it stream
out down the lane, scaled to the push's reach.

Size rule from the owner (2026-12-12): towers must read clearly smaller than the cabin,
about Charlie's height or a bit taller. The Lantern Post sizes above are too big; the
game rescales them. Owner's rule: no graphics drawn in
code, so the pulse is this art, only scaled, faded and swapped.

| ui/planks, glow_dust, scrap, slot | SwampGame art/ui/pack/ (copied unchanged) |
| ui/bog_gas.png | SwampGame art/props/raft/jar_wisp.png (copied unchanged) |
| charlie/base.png, charlie/staff_lantern.png | SwampGame art/characters/charlie/ (copied unchanged; shown at 1/4) |
| pickups/drift_planks, drift_scrap, jar_fireflies, jar_wisp | SwampGame art/props/raft/ (copied unchanged) |
| fog/fog_bank_*, fog_puff_*, fog_wisp_* | SwampGame art/props/raft/ (copied unchanged; moved and faded like its Bogbreath) |
| life/frog_sit, frog_jump, heron_fly | SwampGame art/props/raft/ and art/props/hd/ (copied unchanged) |
| life/ring_*, bubble_*, fish_*, splash_*, duckweed_*, leaf_*, glint_amber_s | SwampGame art/fx/murk_*.png (copied unchanged, murk_ prefix dropped) |

## HUD (art/hud/)

- 39 pieces named and sized exactly as listed in docs/hud_art.md on main; they drop into art/hud/ by file name.
- Drawn by Gemini in 5 calls (panels, buttons, pressed buttons, icons, moon pips) over grey layout guides from tools/art/make_hud_guides.py; sources in art/source/hud/.
- Cut by tools/art/make_hud.py: magenta keyed, each piece is the blob nearest its guide box, shrunk to its on-screen size (no rescale needed in Godot, use NEAREST or linear as for the rest of the UI).
- Panels and bars are 9-slice: use the corner sizes from docs/hud_art.md.
- `_hover` = the normal art brightened, `_disabled` = darkened and greyed (made in code from the Gemini art, nothing drawn).

## Fonts (art/ui/fonts/)

| File | Source |
|---|---|
| im_fell_english.ttf, im_fell_english_italic.ttf | SwampGame art/ui/fonts/ (copied unchanged). IM Fell English by Igino Marini, SIL Open Font License (OFL_IM_Fell.txt). |
## Animated towers (art/towers/, art/fx/, art/hud/)

The owner picked three towers from the concept sheet: Crow Roost, Harpoon Stump and Witch Cauldron.
Gemini drew the bodies and the moving parts as separate sheets (art/source/towers/). The cutter
scripts only scale, mirror, tint and place those parts frame by frame: crows on branches, the gun
on its stump with the harpoon sliding along the barrel, and bubbles, steam, fire and the ladle on
the pot. Nothing is drawn in code.

- Frames are 192x192 with the footing centre at (96, 184). Show them at about 0.47 scale: the crow
  tree is 150 px in the frame and about 70 px on screen.
- `crow_roost_{base,murder,raven}.png`: row 0 is the idle (6 frames), row 1 the attack (6 frames).
  The attacking crow leaves its branch on frame 3 and is gone for frames 4 and 5, so spawn the shot
  (`fx/crow_flight.png`) on frame 3.
- `harpoon_stump_{base,whaler,chain}.png`: 8 columns. Rows 0 to 3 are the idle (4 frames, padded) for
  SE, SW, NW and NE. Rows 4 to 7 are the attack (8 frames) in the same facing order. The shot leaves
  on frame 3 (muzzle smoke). The shots are `fx/harpoon_bolt[_whaler|_chain].png`.
- `witch_cauldron_{base,brimming,hex}.png`: row 0 is the idle (6 frames), row 1 the attack (6 frames).
  The glob leaves the ladle on frame 3, so spawn `fx/sludge_glob.png` there.
- fx: `crow_flight` (4 frames, 48x48), `feather_puff` (4 frames, 48x48), `harpoon_impact` (4 frames,
  64x64), `sludge_glob` (4 frames, 32x32), `sludge_splash` (6 frames, 128x64, flat) and `sludge_splat`
  (96x48). These are drawn at their cell size.
- hud: `icon_tower_*.png` (40x40) and `digits_bone.png` (0 to 9, each 14x20).
- Scripts: make_crow_roost.py, make_harpoon_stump.py, make_witch_cauldron.py, make_tower_fx.py,
  make_tower_guides.py and tower_kit.py. preview_towers.py makes preview/towers_animated.gif.
