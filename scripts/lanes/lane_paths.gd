class_name LanePaths
extends RefCounted
## Pathing for the drowned, with AStarGrid2D. Two kinds of route:
##   WALK  shore walkers: beach, mud, reeds, dry ground, the dock and the cabin itself
##   SWIM  swimmers: the channel and deep water, ending at the dock
## Fog adds a little cost to a tile, so with two equal ways the drowned take the
## clearer one; mud costs more than firm ground. Paths always end at the cabin
## (walkers) or the dock (swimmers).

enum Route { WALK, SWIM }

## Extra path cost per fog level on a tile (1.0 = a clear, firm tile).
const FOG_COST_PER_LEVEL := 0.3
const MUD_COST := 1.6
const REEDS_COST := 1.3

var isle: IsleMap
var fog: FogGrid
var _grids := {}
## Spike Barricades by tile: walkers stop at one and bash it (Barricade), swimmers pass.
var blockers := {}


func _init(map: IsleMap, fog_grid: FogGrid) -> void:
	isle = map
	fog = fog_grid
	for route in [Route.WALK, Route.SWIM]:
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, IsleMap.WIDTH, IsleMap.HEIGHT)
		g.cell_size = Vector2.ONE
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
		for y in IsleMap.HEIGHT:
			for x in IsleMap.WIDTH:
				var c := Vector2i(x, y)
				g.set_point_solid(c, not can_use(route, c))
		_grids[route] = g
	update_costs()


func can_use(route: int, c: Vector2i) -> bool:
	var t := isle.tile_at(c)
	match route:
		Route.WALK:
			return t in [IsleMap.Tile.BEACH, IsleMap.Tile.MUD, IsleMap.Tile.REEDS,
					IsleMap.Tile.DRY, IsleMap.Tile.DOCK, IsleMap.Tile.CABIN, IsleMap.Tile.BRIDGE]
		Route.SWIM:
			return t in [IsleMap.Tile.CHANNEL, IsleMap.Tile.DEEP_WATER, IsleMap.Tile.DOCK]
	return false


## Refresh the fog part of every tile's cost. Cheap (192 tiles); call after fog steps.
func update_costs() -> void:
	for route in _grids:
		var g: AStarGrid2D = _grids[route]
		for y in IsleMap.HEIGHT:
			for x in IsleMap.WIDTH:
				var c := Vector2i(x, y)
				if g.is_point_solid(c):
					continue
				var base := 1.0
				match isle.tile_at(c):
					IsleMap.Tile.MUD: base = MUD_COST
					IsleMap.Tile.REEDS: base = REEDS_COST
				g.set_point_weight_scale(c, base + FOG_COST_PER_LEVEL * fog.level(c))


## Tiles from `from` to the route's goal (cabin for walkers, dock for swimmers),
## including both ends. Empty if there is no way through.
func path_to_goal(route: int, from: Vector2i) -> Array[Vector2i]:
	var goal := goal_tile(route, from)
	var g: AStarGrid2D = _grids[route]
	if g.is_point_solid(from) or g.is_point_solid(goal):
		return []
	return g.get_id_path(from, goal)


## The goal tile nearest to `from`: a cabin tile for walkers, a dock tile for swimmers.
func goal_tile(route: int, from: Vector2i) -> Vector2i:
	var want := IsleMap.Tile.CABIN if route == Route.WALK else IsleMap.Tile.DOCK
	var best := Vector2i(-1, -1)
	var best_d := INF
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if isle.tile_at(c) == want:
				var d := Vector2(c - from).length_squared()
				if d < best_d:
					best_d = d
					best = c
	return best


## Where each route's drowned come from: edge tiles of the map they can use.
## Walkers rise on the beach, swimmers come in up the channel.
func spawn_tiles(route: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			var edge := x == 0 or y == 0 or x == IsleMap.WIDTH - 1 or y == IsleMap.HEIGHT - 1
			if not edge:
				continue
			var t := isle.tile_at(c)
			if route == Route.WALK and t == IsleMap.Tile.BEACH:
				out.append(c)
			elif route == Route.SWIM and t == IsleMap.Tile.CHANNEL:
				out.append(c)
	return out


## Usable neighbours of a tile (4 directions), for wrong turns in the fog.
func neighbours(route: int, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if n.x >= 0 and n.y >= 0 and n.x < IsleMap.WIDTH and n.y < IsleMap.HEIGHT and can_use(route, n):
			out.append(n)
	return out
