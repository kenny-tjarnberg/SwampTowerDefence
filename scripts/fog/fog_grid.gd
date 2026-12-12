class_name FogGrid
extends RefCounted
## The Bogbreath as numbers: one fog value per tile, from 0 (clear) to 3 (thick).
##
## Pure simulation, no drawing, so it can be tested headless. Each step:
##   1. spread: fog flows from thicker tiles to thinner neighbours (diffusion),
##   2. drift: the wind carries part of every tile's fog one tile downwind;
##      fog blown off the edge of the map is gone,
##   3. thin: every tile loses a little fog on its own,
##   4. light: light sources burn fog away in a circle round them.
## Game rules read whole levels with level(): 0 Clear, 1 Haze, 2 Fog, 3 Thick.

const MAX_FOG := 3.0

## The 8 wind directions, clockwise from north. Index with wind_index.
const WIND_DIRS: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
	Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]
const WIND_NAMES: Array[String] = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
const LEVEL_NAMES: Array[String] = ["Clear", "Haze", "Fog", "Thick"]

# --- first-pass tuning (see docs/numbers.md) ---
## How fast fog evens out with its neighbours (per second, per neighbour).
var spread_rate := 0.12
## Fog levels every tile loses per second on its own (a level-3 bank thins out in ~4 min).
var thin_rate := 0.012
## Share of a tile's fog carried one tile downwind per second, per wind strength step.
var drift_per_strength := 0.06

var width: int
var height: int
var values := PackedFloat32Array()
## Which way the wind blows (index into WIND_DIRS) and how hard, 0 (still) to 3.
var wind_index := 2
var wind_strength := 1
## Lights burning fog: each is {"pos": Vector2 (tile units, centre of a tile = x + 0.5),
## "radius": float (tiles), "rate": float (fog levels burned per second at the centre)}.
var lights: Array[Dictionary] = []


func _init(w: int = 16, h: int = 12) -> void:
	width = w
	height = h
	values.resize(w * h)
	values.fill(0.0)


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func get_fog(c: Vector2i) -> float:
	if not in_bounds(c):
		return 0.0
	return values[c.y * width + c.x]


func set_fog(c: Vector2i, v: float) -> void:
	if in_bounds(c):
		values[c.y * width + c.x] = clampf(v, 0.0, MAX_FOG)


func add_fog(c: Vector2i, amount: float) -> void:
	set_fog(c, get_fog(c) + amount)


## The whole fog level a tile counts as for the rules: 0 Clear .. 3 Thick.
## Rounded, so 0.5 already counts as Haze and 2.5 as Thick.
func level(c: Vector2i) -> int:
	return clampi(int(floor(get_fog(c) + 0.5)), 0, 3)


func fill(v: float) -> void:
	values.fill(clampf(v, 0.0, MAX_FOG))


func total() -> float:
	var t := 0.0
	for v in values:
		t += v
	return t


## Tiles at each level, [clear, haze, fog, thick].
func level_counts() -> Array[int]:
	var counts: Array[int] = [0, 0, 0, 0]
	for y in height:
		for x in width:
			counts[level(Vector2i(x, y))] += 1
	return counts


func wind_vector() -> Vector2i:
	return WIND_DIRS[wind_index]


## Add (or with a negative amount, remove) fog in a soft circle. centre is in tile
## units; the tile under the centre always gets the full amount.
func paint(centre: Vector2, radius: float, amount: float) -> void:
	var r := int(ceil(radius)) + 1
	var cc := Vector2i(floor(centre.x), floor(centre.y))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := cc + Vector2i(dx, dy)
			if not in_bounds(c):
				continue
			var w := _falloff(Vector2(c) + Vector2(0.5, 0.5), centre, radius)
			if w > 0.0:
				add_fog(c, amount * w)


func add_light(pos: Vector2, radius: float, rate: float) -> int:
	lights.append({"pos": pos, "radius": radius, "rate": rate})
	return lights.size() - 1


func step(dt: float) -> void:
	_spread(dt)
	_drift(dt)
	_thin_and_light(dt)


func _falloff(tile_centre: Vector2, centre: Vector2, radius: float) -> float:
	var d := tile_centre.distance_to(centre)
	if d <= 0.5:
		return 1.0
	if radius <= 0.0:
		return 0.0
	return clampf(1.0 - (d - 0.5) / radius, 0.0, 1.0)


func _spread(dt: float) -> void:
	var k := minf(spread_rate * dt, 0.2)  # stays stable with big steps
	var out := values.duplicate()
	for y in height:
		for x in width:
			var i := y * width + x
			var v := values[i]
			var flux := 0.0
			if x > 0: flux += values[i - 1] - v
			if x < width - 1: flux += values[i + 1] - v
			if y > 0: flux += values[i - width] - v
			if y < height - 1: flux += values[i + width] - v
			out[i] = v + k * flux
	values = out


func _drift(dt: float) -> void:
	if wind_strength <= 0:
		return
	var dir := wind_vector()
	var share := minf(drift_per_strength * wind_strength * dt, 0.5)
	# a diagonal wind splits the moving fog between its two sides, so the total
	# moved is the same whichever way it blows
	var parts := absi(dir.x) + absi(dir.y)
	var out := values.duplicate()
	for y in height:
		for x in width:
			var i := y * width + x
			var moved := values[i] * share
			if moved <= 0.0:
				continue
			out[i] -= moved
			var each := moved / parts
			if dir.x != 0:
				var tx := x + dir.x
				if tx >= 0 and tx < width:
					out[y * width + tx] += each
			if dir.y != 0:
				var ty := y + dir.y
				if ty >= 0 and ty < height:
					out[ty * width + x] += each
	values = out


func _thin_and_light(dt: float) -> void:
	for y in height:
		for x in width:
			var i := y * width + x
			var v := values[i] - thin_rate * dt
			if not lights.is_empty():
				var tc := Vector2(x + 0.5, y + 0.5)
				for l in lights:
					var w := _falloff(tc, l.pos, l.radius)
					if w > 0.0:
						v -= l.rate * w * dt
			values[i] = clampf(v, 0.0, MAX_FOG)
