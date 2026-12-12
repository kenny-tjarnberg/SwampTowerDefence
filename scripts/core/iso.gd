class_name Iso
extends RefCounted
## Isometric (diagonal 2:1) helpers, the same as the main game's scripts/core/iso.gd.
## The simulation (fog, paths, enemies) works on a flat grid of tiles; only drawing
## and the mouse go through here. One tile is a 64x32 pixel diamond. Grid +x runs
## down-right on screen, grid +y runs down-left.

const TILE_W := 64.0
const TILE_H := 32.0
## Water is drawn this many pixels lower than land, so the isle stands up out of it
## on earth banks (as in the main game).
const WATER_DROP := 16.0


## Grid position (in tiles) -> screen position (in pixels), on the land's level.
static func to_screen(grid: Vector2) -> Vector2:
	return Vector2((grid.x - grid.y) * TILE_W / 2.0, (grid.x + grid.y) * TILE_H / 2.0)


## Screen position (in pixels, on the land's level) -> grid position (in tiles).
static func to_grid(screen: Vector2) -> Vector2:
	var a := screen.x / (TILE_W / 2.0)
	var b := screen.y / (TILE_H / 2.0)
	return Vector2((a + b) / 2.0, (b - a) / 2.0)


## The four corners of a tile's diamond: top, right, bottom, left.
static func diamond(c: Vector2i, drop: float = 0.0) -> PackedVector2Array:
	var d := Vector2(0, drop)
	var g := Vector2(c)
	return PackedVector2Array([
		to_screen(g) + d, to_screen(g + Vector2(1, 0)) + d,
		to_screen(g + Vector2(1, 1)) + d, to_screen(g + Vector2(0, 1)) + d,
	])


## Points of a circle of `radius` tiles round `centre` (grid), as it looks on screen.
static func ellipse(centre: Vector2, radius: float, segments: int = 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments + 1:
		var a := TAU * i / segments
		pts.append(to_screen(centre + Vector2(cos(a), sin(a)) * radius))
	return pts
