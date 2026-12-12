class_name IsleMap
extends Node2D
## The Dock shore of the isle: a 16 x 12 tile grid with the Keeper's cabin in the
## middle, one channel coming in from the west to the dock and one beach lane
## coming up from the south-east. Drawn in the main game's 2.5D isometric view
## (scripts/core/iso.gd) as placeholder diamonds; the cabin is a CabinBlock, so it
## sorts by depth with the drowned.

enum Tile { DEEP_WATER, CHANNEL, MUD, REEDS, DRY, BEACH, DOCK, CABIN }

const WIDTH := 16
const HEIGHT := 12

## One character per tile. ~ deep water, c channel, m mud, r reeds, . dry ground,
## b beach sand, D dock planks, C cabin.
const LAYOUT: Array[String] = [
	"~~~~~~~~~~~~~~~~",
	"~~~~rrmmmrr~~~~~",
	"~~~rmm...mmr~~~~",
	"~~rm.......mr~~~",
	"ccccD..CC..mmr~~",
	"~~rm...CC....m~~",
	"~~rmm.......mm~~",
	"~~~rm..mm...mb~~",
	"~~~~rmmm..mmbb~~",
	"~~~~~rrmm.bbb~~~",
	"~~~~~~~~rbbb~~~~",
	"~~~~~~~~~bb~~~~~",
]

const CHAR_TILES := {
	"~": Tile.DEEP_WATER, "c": Tile.CHANNEL, "m": Tile.MUD, "r": Tile.REEDS,
	".": Tile.DRY, "b": Tile.BEACH, "D": Tile.DOCK, "C": Tile.CABIN,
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


const BANK_COLORS := {
	Tile.MUD: Color("261f14"), Tile.REEDS: Color("22281a"), Tile.DRY: Color("2f2a1b"),
	Tile.BEACH: Color("4a4230"), Tile.CABIN: Color("2f2a1b"), Tile.DOCK: Color("2a2017"),
}


func _draw() -> void:
	# water first, a step below the land
	for y in HEIGHT:
		for x in WIDTH:
			var c := Vector2i(x, y)
			if is_water(c):
				var t := tile_at(c)
				draw_colored_polygon(Iso.diamond(c, Iso.WATER_DROP), TILE_COLORS[t])
				_draw_tile_detail(t, c)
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
			var d := Iso.diamond(c)
			var bank: Color = BANK_COLORS.get(t, Color("2f2a1b"))
			var drop := Vector2(0, Iso.WATER_DROP)
			if is_water(c + Vector2i(1, 0)):   # bank on the lower-right edge
				draw_colored_polygon(PackedVector2Array([d[1], d[2], d[2] + drop, d[1] + drop]), bank.darkened(0.25))
			if is_water(c + Vector2i(0, 1)):   # bank on the lower-left edge
				draw_colored_polygon(PackedVector2Array([d[3], d[2], d[2] + drop, d[3] + drop]), bank)
			var top: Color = TILE_COLORS[Tile.DRY] if t == Tile.CABIN else TILE_COLORS[t]
			draw_colored_polygon(d, top)
			draw_polyline(PackedVector2Array([d[3], d[0], d[1]]), top.lightened(0.08), 1.0)
			_draw_tile_detail(t, c)


## A point inside tile c, u and v from 0 to 1 across it, on screen.
func _at(c: Vector2i, u: float, v: float, drop: float = 0.0) -> Vector2:
	return Iso.to_screen(Vector2(c) + Vector2(u, v)) + Vector2(0, drop)


## A few chunky marks per tile so the placeholder ground reads at a glance.
func _draw_tile_detail(t: int, c: Vector2i) -> void:
	match t:
		Tile.DEEP_WATER, Tile.CHANNEL:
			var col := Color(1, 1, 1, 0.05 if t == Tile.DEEP_WATER else 0.09)
			var dr := Iso.WATER_DROP
			draw_line(_at(c, 0.2, 0.3, dr), _at(c, 0.45, 0.3, dr), col, 2.0)
			draw_line(_at(c, 0.55, 0.7, dr), _at(c, 0.8, 0.7, dr), col, 2.0)
		Tile.REEDS:
			var col := Color("4d6133")
			for i in 5:
				var base := _at(c, 0.2 + 0.15 * i, 0.75 - 0.12 * i)
				draw_line(base, base + Vector2(0, -12 - (i % 2) * 5), col, 2.0)
		Tile.MUD:
			draw_colored_polygon(Iso.ellipse(Vector2(c) + Vector2(0.35, 0.4), 0.15, 10), Color("2e2819"))
			draw_colored_polygon(Iso.ellipse(Vector2(c) + Vector2(0.7, 0.7), 0.1, 10), Color("2e2819"))
		Tile.BEACH:
			draw_rect(Rect2(_at(c, 0.3, 0.3), Vector2(3, 2)), Color("857a58"))
			draw_rect(Rect2(_at(c, 0.7, 0.6), Vector2(3, 2)), Color("857a58"))
		Tile.DOCK:
			for i in 4:
				var v := 0.125 + i * 0.25
				draw_line(_at(c, 0.0, v), _at(c, 1.0, v), Color("3b2d1f"), 1.5)
			# posts down into the water
			for p in [_at(c, 0.0, 1.0), _at(c, 1.0, 1.0)]:
				draw_line(p, p + Vector2(0, Iso.WATER_DROP), Color("2a2017"), 3.0)
