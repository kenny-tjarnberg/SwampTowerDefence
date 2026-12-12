class_name IsleDecor
## Rotten trees on the isles and flooded things in the water (owner: "add some of the
## rotten trees ... and some in water flooded assets"). All of it is the main game's
## Gemini art (art/CREDITS.md), hand-placed off the lanes and the tiles you can build on,
## so it never blocks a path or a tower spot (tests check).

## 2x art from the main game, shown at the same size as the cabin.
const SCALE := 0.35
## Gnarled living trees (owner: "use a few of the gnarled trees instead") at their own sizes.
const SCALES := {"cypress": 0.26, "cypress_2": 0.33, "swamp_tree": 0.55, "swamp_tree_2": 0.55}

## [art, grid point where it stands, flip]. Trees stand on reeds or mud at the isles'
## edges; the flooded things stand in deep water, at the water's level.
const STANDING := [
	["dead_tree", Vector2(6.4, 3.5), false],          # the little north-west islet
	["cypress", Vector2(10.5, 15.4), false],  # main isle, south-west shore
	["swamp_tree_2", Vector2(20.6, 7.6), true],           # main isle, north-east shore
	["rotten_stump", Vector2(11.6, 6.6), false],
	["fallen_log", Vector2(31.3, 10.6), true],          # the east islet's far edge
	["dead_tree", Vector2(31.4, 13.6), true],
	["cypress_knees", Vector2(26.6, 5.6), false],
	["cypress_2", Vector2(6.6, 21.6), false],           # the south-west islet
	["rotten_stump", Vector2(14.6, 20.6), true],
	["swamp_tree", Vector2(9.5, 8.6), true],
	["dead_tree", Vector2(9.6, 14.6), false],
	["dead_snag", Vector2(21.6, 11.5), false],
	["cypress_2", Vector2(19.6, 6.6), false],
	["rotten_stump", Vector2(25.6, 8.6), false],
	["swamp_tree_2", Vector2(25.6, 14.5), true],
	["dead_tree", Vector2(9.6, 21.6), true],
	["swamp_tree", Vector2(26.6, 1.6), false],
	# in the water
	["village_roof", Vector2(21.0, 20.0), false],        # a drowned cottage, roof and all
	["village_chimney", Vector2(24.0, 21.6), false],
	["village_rowboat", Vector2(6.6, 8.6), true],
	["ferry_post_broken", Vector2(7.6, 11.4), false],   # by the channel's mouth at the dock
	["dead_snag", Vector2(17.6, 2.6), false],
	["dead_snag", Vector2(27.6, 18.6), true],
	["cypress_knees", Vector2(8.6, 4.6), false],
	["cypress_knees", Vector2(24.6, 16.6), true],
	["cypress_knees", Vector2(5.6, 16.6), false],
	["cypress", Vector2(12.6, 1.6), true],
	["dead_snag", Vector2(2.6, 6.6), false],
	["dead_tree", Vector2(30.6, 16.8), false],
	["dead_snag", Vector2(15.6, 18.6), true],
	["cypress_knees", Vector2(1.6, 15.6), true],
	["village_roof", Vector2(27.8, 22.2), true],
]
## Flat on the water: lily pads and scum.
const FLOATING := [
	["lily_pads", Vector2(14.5, 3.5)], ["lily_pads", Vector2(22.5, 4.5)],
	["lily_pads", Vector2(2.5, 9.5)], ["lily_pads", Vector2(19.5, 22.5)],
	["water_scum_1", Vector2(11.5, 19.5)], ["water_scum_2", Vector2(25.5, 6.5)],
	["water_scum_1", Vector2(28.5, 21.5)],
]


## Tiles that have something standing on them.
static func taken_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in STANDING:
		out.append(Vector2i(floor(d[1].x), floor(d[1].y)))
	return out


## Puts the standing things in `sorted` (the y-sorted layer, so the drowned pass behind
## and in front of them) and the floating ones in `flat`. Both sit at the map's origin.
static func build(isle: IsleMap, sorted: Node2D, flat: Node2D) -> void:
	for d in STANDING:
		var spr := _sprite(d[0], d[2])
		spr.position = isle.grid_to_local(d[1])
		sorted.add_child(spr)
	for d in FLOATING:
		var spr := _sprite(d[0], false)
		spr.centered = true
		spr.offset = Vector2.ZERO
		spr.position = isle.grid_to_local(d[1])
		flat.add_child(spr)


static func _sprite(art: String, flip: bool) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.texture = load("res://art/props/%s.png" % art)
	spr.centered = false
	spr.flip_h = flip
	var size := Vector2(spr.texture.get_size())
	spr.offset = Vector2(-size.x / 2.0, -size.y)  # bottom middle stands on the point
	var k: float = SCALES.get(art, SCALE)
	spr.scale = Vector2(k, k)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.modulate = IsleMap.NIGHT  # daylight art, dimmed like the isle
	return spr
