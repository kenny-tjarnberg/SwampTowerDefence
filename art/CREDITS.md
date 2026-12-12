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
| fx/lantern_pulse.png | Gemini Flash (`tools/art/jobs/lantern_pulse.json`, sheet `source/lantern_pulse.png`), traced over a grey 2:1 layout guide (`source/guide_lantern_pulse.png`); the first try drew the rings standing up |

Lantern Post: tier 1, 2, 3, then tier 4 path A (Lighthouse Lens) or path B (Burner Lantern),
as in the design doc. Each PNG's bottom middle is the front corner of its footing; the tile
centre is 14 art px above it. Draw all five at scale 1.071 so the footings fit a 64 x 32 tile.
All lanterns are drawn lit.

Light pulse: 4 frames of 71 x 43 in a row, the ring centred in each. Play them once per
shot, centred on the tower's tile, scaled so the last ring matches the tower's range
(that ring is 69 px wide in the art) and fading out. Owner's rule: no graphics drawn in
code, so the pulse is this art, only scaled, faded and swapped.
