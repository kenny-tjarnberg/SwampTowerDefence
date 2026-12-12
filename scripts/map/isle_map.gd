class_name IsleMap
extends Node2D
## The Dock shore: a 32 x 24 tile grid. The Keeper's cabin stands on the main isle;
## the drowned wade ashore on two far islets (north-east and south-west) and cross
## two plank bridges each, over a middle islet, to reach it; a channel winds in from the west to the dock. Drawn in the
## main game's 2.5D isometric view (scripts/core/iso.gd) with its art; the cabin is a CabinBlock, so it
## sorts by depth with the drowned.

enum Tile { DEEP_WATER, CHANNEL, MUD, REEDS, DRY, BEACH, DOCK, CABIN, BRIDGE }

const WIDTH := 32
const HEIGHT := 24

## One character per tile. ~ deep water, c channel, m mud, r reeds, . dry ground,
## b beach sand, D dock planks, C cabin, B plank bridge over the water.
const LAYOUT: Array[String] = [
	"~~~~~~~~~~~~~~~~~~~~~~~~~~~rm.bb",
	"~~~~~~~~~~~~~~~~~~~~~~~~~~rm..bb",
	"~~~rr~~~~~~~~~~~~~~~~~~~~~m....b",
	"~~rm.mr~~~~~~~~~~~~~~~~~~rrm...b",
	"~~~rmmrr~~~~~~~~~~~~~~~~~~rm..mb",
	"~~~~~r~~~~~~~~~~~~~~~~~~~~~rm.mr",
	"~~~~~~~~~~~~rm.mr~~~~~~~~~~~B~~~",
	"~~~~~~~~~~~rm......mrr~~~~~~B~~~",
	"~~~~~~~~~rm.........mr~~~~rrm.mr",
	"~~~~~~~~rrm.........mr~~rm.....r",
	"~~~~~~~~~rm....CC....mr~~m.....r",
	"~~~~~~~~~rm....CC...mr~~~m.....r",
	"~~~~cccccD..........m.BBB....m.r",
	"ccccc~~~~~rm........mr~~~~rm..mr",
	"~~~~~~~~~rrm.......mr~~~~~rrmrr~",
	"~~~~~~~~~~~rm.....mrr~~~~~~~~~~~",
	"~~~~~~~~~~~~rm.r~~B~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~B~~~~B~~~~~~~~~~~~~",
	"~~~~~~~~~~~~~B~~~rm.mr~~~~~~~~~~",
	"~m....mBBm..m.mr~rm....mrr~~~~~~",
	"m.....r~~rm..rr~~~m......mr~~~~~",
	"bb...mr~~~rmr~~~~~rm.....bbr~~~~",
	"bbb.mr~~~~~~~~~~~~~rm..bbbb~~~~~",
	"bbbb~~~~~~~~~~~~~~~~~rbbbb~~~~~~",
]

## The south islet: its beach sleeps until a few nights into the Tide (owner: "maybe we
## want a new isle aswell? so enemies can come from more places?"; doc: shores wake
## one by one). NightDirector keeps the drowned off it until SOUTH_WAKES.
const SOUTH_SHORE := Rect2i(17, 18, 11, 6)
const SOUTH_WAKES := 3

const CHAR_TILES := {
	"~": Tile.DEEP_WATER, "c": Tile.CHANNEL, "m": Tile.MUD, "r": Tile.REEDS,
	".": Tile.DRY, "b": Tile.BEACH, "D": Tile.DOCK, "C": Tile.CABIN, "B": Tile.BRIDGE,
}

# murky night palette
const TILE_COLORS := {
	Tile.DEEP_WATER: Color("10201f"),
	Tile.CHANNEL: Color("1b3633"),
	Tile.MUD: Color("3a3222"),
	Tile.REEDS: Color("2e3b22"),
	Tile.DRY: Color("4a4a30"),
	Tile.BEACH: Color("6b6245"),
	Tile.DOCK: Color("5a4630"),
	Tile.CABIN: Color("2a1f17"),
	Tile.BRIDGE: Color("5a4630"),
}

var tiles: Array[int] = []


func _init() -> void:
	tiles.resize(WIDTH * HEIGHT)
	for y in HEIGHT:
		var row: String = LAYOUT[y]
		for x in WIDTH:
			tiles[y * WIDTH + x] = CHAR_TILES[row[x]]


func tile_at(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= WIDTH or c.y >= HEIGHT:
		return Tile.DEEP_WATER
	return tiles[c.y * WIDTH + c.x]


func is_water(c: Vector2i) -> bool:
	var t := tile_at(c)
	return t == Tile.DEEP_WATER or t == Tile.CHANNEL


## Dry ground you could build on later (milestone 3 adds the lit-ground rule).
func is_dry(c: Vector2i) -> bool:
	var t := tile_at(c)
	return t == Tile.DRY or t == Tile.DOCK


## The middle of the cabin, in tile units (the cabin is 2 x 2).
func cabin_centre() -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for y in HEIGHT:
		for x in WIDTH:
			if tiles[y * WIDTH + x] == Tile.CABIN:
				sum += Vector2(x + 0.5, y + 0.5)
				n += 1
	return sum / maxi(n, 1)


## The cabin's tiles, top-left first. Each has one window (one life).
func cabin_tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in HEIGHT:
		for x in WIDTH:
			if tiles[y * WIDTH + x] == Tile.CABIN:
				out.append(Vector2i(x, y))
	return out


## Screen position (this node's local space) of a point on the grid. Water tiles sit
## Iso.WATER_DROP lower than land.
func grid_to_local(g: Vector2) -> Vector2:
	var c := Vector2i(floor(g.x), floor(g.y))
	return Iso.to_screen(g) + Vector2(0, Iso.WATER_DROP if is_water(c) else 0.0)


## Grid position (fractional tiles) under a point in this node's local space,
## read on the land's level.
func local_to_tiles(p: Vector2) -> Vector2:
	return Iso.to_grid(p)


## The map's box on screen, in this node's local space (water drop included).
func bounds_px() -> Rect2:
	var left := -HEIGHT * Iso.TILE_W / 2.0
	var right := WIDTH * Iso.TILE_W / 2.0
	var bottom := (WIDTH + HEIGHT) * Iso.TILE_H / 2.0 + Iso.WATER_DROP
	return Rect2(left, 0.0, right - left, bottom)


# --- art from the main game (art/CREDITS.md) ---
## The ground with its earth banks: one row per ground look (6 x 6 looks that join up
## seamlessly), one column per mask of sides facing water. Cells 64 x 60, the tile's
## top corner at x 32. Same atlas and layout as SwampGame's world_grid.gd.
const BANKS := preload("res://art/tiles/banks.png")
const BANK_CELL := Vector2(64, 60)
const GROUND_P := 6
const WATER := preload("res://art/tiles/water_surface.png")
const DOCK := preload("res://art/tiles/dock.png")
const DOCK_CELL := Vector2(128, 88)   # 2x art, drawn at half size
const REEDS := preload("res://art/props/reeds.png")
const CATTAILS := preload("res://art/props/cattails.png")
const TUFT := preload("res://art/props/grass_tuft.png")
## No tints by tile kind: flat tinted squares of mud, reeds and beach looked pasted on
## (owner: "what are the dark green squares? they dont fit in"). Every land tile shows
## the main game's ground as painted; the reeds and the lanes tell the tiles apart.
const GROUND_TINT := {}
## Night falls over the whole isle (the main game's art is painted in daylight): main.gd puts
## this on a CanvasModulate, as the main game does, so lanterns (LanternGlow) light it up.
const NIGHT := Color(0.58, 0.64, 0.68)
const DEEP_SHADE := Color(0.7, 0.75, 0.78)
## How far the open water runs past the map, in px (well past the widest zoom-out).
const SEA_MARGIN := 4000.0


var _plants: Node2D


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# 2x art shown smaller is drawn smooth, on its own layer above the ground
	_plants = Node2D.new()
	_plants.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_plants.draw.connect(_draw_plants)
	add_child(_plants)


## Which sides of a land tile face water (or the dock), as the banks atlas numbers them:
## 1 = up-right (y-1), 2 = down-right (x+1), 4 = down-left (y+1), 8 = up-left (x-1).
func shore_mask(c: Vector2i) -> int:
	var m := 0
	var sides := [[Vector2i(0, -1), 1], [Vector2i(1, 0), 2], [Vector2i(0, 1), 4], [Vector2i(-1, 0), 8]]
	for s in sides:
		var n: Vector2i = c + s[0]
		if is_water(n) or tile_at(n) in [Tile.DOCK, Tile.BRIDGE]:
			m |= s[1]
	return m


func _draw() -> void:
	# water first, a step below the land, the main game's water picture laid by screen position
	var wsize := Vector2(WATER.get_size())
	# open water far past the map on every side, so no screen edge ever shows bare
	# background at any zoom or pan (owner: "add water to fill the screen"); the
	# picture is laid by screen position, so it joins the map's own water seamlessly
	var sea := bounds_px().grow(SEA_MARGIN)
	var sea_pts := PackedVector2Array([sea.position, Vector2(sea.end.x, sea.position.y), sea.end,
			Vector2(sea.position.x, sea.end.y)])
	var sea_uv := PackedVector2Array()
	for p in sea_pts:
		sea_uv.append(p / wsize)
	draw_colored_polygon(sea_pts, DEEP_SHADE, sea_uv, WATER)
	for y in HEIGHT:
		for x in WIDTH:
			var c := Vector2i(x, y)
			if is_water(c) or tile_at(c) in [Tile.DOCK, Tile.BRIDGE]:
				var d := Iso.diamond(c, Iso.WATER_DROP)
				var uv := PackedVector2Array()
				for p in d:
					uv.append(p / wsize)
				var shade := Color(0.85, 0.95, 0.95) if tile_at(c) == Tile.CHANNEL else DEEP_SHADE
				draw_colored_polygon(d, shade, uv, WATER)
	# then land, back to front, each with its earth bank where it meets water
	for s in WIDTH + HEIGHT - 1:
		for x in WIDTH:
			var y := s - x
			if y < 0 or y >= HEIGHT:
				continue
			var c := Vector2i(x, y)
			if is_water(c):
				continue
			var t := tile_at(c)
			var top := Iso.to_screen(Vector2(c)) - Vector2(32, 0)
			if t == Tile.DOCK or t == Tile.BRIDGE:
				# the deck art runs along grid x; a bridge running along y shows it mirrored
				var look := Vector2(absi(hash(c)) % 2 * 3, 0)
				var along_y := t == Tile.BRIDGE and tile_at(c + Vector2i(0, 1)) != Tile.DEEP_WATER \
						and tile_at(c - Vector2i(0, 1)) != Tile.DEEP_WATER
				# a deck along y is the same art mirrored about the tile's middle (a negative
				# rect size does not mirror it, which left the south bridge pointing the wrong
				# way and short of the far shore)
				if along_y:
					draw_set_transform(Vector2(2.0 * (top.x + 32.0), 0.0), 0.0, Vector2(-1, 1))
				draw_texture_rect_region(DOCK, Rect2(top, DOCK_CELL / 2.0), Rect2(look * DOCK_CELL, DOCK_CELL))
				draw_set_transform(Vector2.ZERO)
				continue
			var row := posmod(x, GROUND_P) * GROUND_P + posmod(y, GROUND_P)
			var region := Rect2(Vector2(shore_mask(c), row) * BANK_CELL, BANK_CELL)
			draw_texture_rect_region(BANKS, Rect2(top, BANK_CELL), region, GROUND_TINT.get(t, Color.WHITE))


func _draw_plants() -> void:
	for s in WIDTH + HEIGHT - 1:
		for x in WIDTH:
			var y := s - x
			if y >= 0 and y < HEIGHT:
				_draw_tile_detail(tile_at(Vector2i(x, y)), Vector2i(x, y))


## A point inside tile c, u and v from 0 to 1 across it, on screen.
func _at(c: Vector2i, u: float, v: float) -> Vector2:
	return Iso.to_screen(Vector2(c) + Vector2(u, v))


## Draws a 2x art prop standing with its bottom middle at `foot`, at `scale`.
func _prop(tex: Texture2D, foot: Vector2, k: float) -> void:
	var size := Vector2(tex.get_size()) * k
	_plants.draw_texture_rect(tex, Rect2((foot - Vector2(size.x / 2.0, size.y)).round(), size), false)


## What grows on a tile: reeds and cattails, the odd tuft (no mud pools: owner said they did not fit).
func _draw_tile_detail(t: int, c: Vector2i) -> void:
	var h := absi(hash(c))
	match t:
		Tile.REEDS:
			_prop(REEDS if h % 2 == 0 else CATTAILS, _at(c, 0.55, 0.55), 0.45)
		Tile.DRY:
			if h % 5 == 0:
				_prop(TUFT, _at(c, 0.4 + (h % 7) * 0.05, 0.5), 0.4)
