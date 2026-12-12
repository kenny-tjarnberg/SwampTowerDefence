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

`bloated_sailor.png`: 8 columns x 4 rows of 224 x 224 frames at Gemini's own pixel size
(1 art pixel = 1 texel). Rows: walk_se, walk_sw, walk_nw, walk_ne; play at about 8 fps.
Feet on y = 216, the body centred on x = 112. The figure is about 198 px tall: draw it at
scale 0.212 for a 42 px sailor (Charlie is 40), with linear filtering and mipmaps on
so it shrinks cleanly. The south-west and north-east rows are mirrors made in code; the
walk (stepping legs, footfall bob, waddle) is made in code from one still per view.

Lessons: the magenta key leaves dark purple pixels on the outline; the cutter turns edge
pixels of that hue into outline colour. Keep purple and pink out of the prompt for the
drowned (their skin is grey-green) so the key never eats them.
