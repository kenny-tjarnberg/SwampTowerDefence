class_name IsleMap
extends Node2D
## The Dock shore of the isle: a 16 x 12 tile grid with the Keeper's cabin in the
## middle, one channel coming in from the west to the dock and one beach lane
## coming up from the south-east. Placeholder art: flat coloured tiles.

enum Tile { DEEP_WATER, CHANNEL, MUD, REEDS, DRY, BEACH, DOCK, CABIN }

const TILE_PX := 48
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
## Set by main so the cabin windows show which lives are left.
var cabin: CabinLives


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


func cell_to_local(c: Vector2i) -> Vector2:
	return Vector2(c * TILE_PX)


## Tile units (fractional) of a point in this node's local space.
func local_to_tiles(p: Vector2) -> Vector2:
	return p / TILE_PX


func size_px() -> Vector2:
	return Vector2(WIDTH * TILE_PX, HEIGHT * TILE_PX)


func _draw() -> void:
	for y in HEIGHT:
		for x in WIDTH:
			var t: int = tiles[y * WIDTH + x]
			var r := Rect2(x * TILE_PX, y * TILE_PX, TILE_PX, TILE_PX)
			draw_rect(r, TILE_COLORS[t])
			_draw_tile_detail(t, r, Vector2i(x, y))
	# the Keeper's Light on the cabin roof
	var lc := cabin_centre() * TILE_PX
	draw_circle(lc, 30.0, Color(1.0, 0.8, 0.4, 0.10))
	draw_circle(lc, 16.0, Color(1.0, 0.82, 0.45, 0.25))
	draw_circle(lc, 6.0, Color(1.0, 0.88, 0.55, 0.9))


## A few chunky marks per tile so the placeholder ground reads at a glance.
func _draw_tile_detail(t: int, r: Rect2, cell: Vector2i) -> void:
	var p := r.position
	match t:
		Tile.DEEP_WATER, Tile.CHANNEL:
			var c := Color(1, 1, 1, 0.05 if t == Tile.DEEP_WATER else 0.09)
			draw_rect(Rect2(p + Vector2(6, 12), Vector2(12, 3)), c)
			draw_rect(Rect2(p + Vector2(27, 30), Vector2(12, 3)), c)
		Tile.REEDS:
			var c := Color("4d6133")
			for i in 4:
				draw_rect(Rect2(p + Vector2(6 + i * 11, 15 + (i % 2) * 9), Vector2(3, 21)), c)
		Tile.MUD:
			draw_rect(Rect2(p + Vector2(9, 18), Vector2(9, 6)), Color("2e2819"))
			draw_rect(Rect2(p + Vector2(30, 33), Vector2(6, 3)), Color("2e2819"))
		Tile.BEACH:
			draw_rect(Rect2(p + Vector2(12, 9), Vector2(3, 3)), Color("857a58"))
			draw_rect(Rect2(p + Vector2(33, 27), Vector2(3, 3)), Color("857a58"))
		Tile.DOCK:
			for i in 4:
				draw_rect(Rect2(p + Vector2(0, i * 12), Vector2(48, 2)), Color("3b2d1f"))
		Tile.CABIN:
			draw_rect(r.grow(-3), Color("3b2a1d"))
			var lit := true
			if cabin != null:
				var i := cabin.window_tiles.find(cell)
				lit = i < 0 or cabin.lit[i]
			draw_rect(Rect2(p + Vector2(18, 18), Vector2(12, 12)), Color("e0b060") if lit else Color("141110"))
			if not lit:
				draw_line(p + Vector2(18, 18), p + Vector2(30, 30), Color("3b2a1d"), 2.0)
