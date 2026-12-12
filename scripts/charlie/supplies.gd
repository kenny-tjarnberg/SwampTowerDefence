class_name Supplies
extends RefCounted
## Where the towers' materials come from until the day trip exists: at dawn wreckage
## washes up on the shores (planks, scrap, a firefly jar, a jar of bog gas), and at
## night a drowned that is put down may drop Scrap or Glow Dust where it fell. All of it
## lies there until Charlie walks over it (design doc: "walk Charlie over it").

## What washes up each dawn: [kind, piles, per pile]. Same totals as the old dawn pay
## (6 Planks, 2 Glow Dust, 2 Bog Gas) plus 2 to 4 Scrap.
const WASH_UP := [["planks", 3, 2], ["glow_dust", 2, 1], ["bog_gas", 2, 1]]
const SCRAP_PILES := Vector2i(2, 4)
## Chance a put-down drowned drops something (pick): sailors carry scrap, crabs glow.
const DROPS := {
	EnemyTypes.Kind.BLOATED_SAILOR: ["scrap", 0.4],
	EnemyTypes.Kind.BONE_CRAB: ["glow_dust", 0.3],
}

var isle: IsleMap
var parent: Node2D
var pickups: Array[Pickup] = []


func _init(p_isle: IsleMap, p_parent: Node2D) -> void:
	isle = p_isle
	parent = p_parent


## Land tiles at the water's edge where wreckage can wash up (not the cabin, dock or
## bridges, nor a tile already taken).
func shore_tiles(taken: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			var t := isle.tile_at(c)
			if t in [IsleMap.Tile.DRY, IsleMap.Tile.MUD, IsleMap.Tile.REEDS, IsleMap.Tile.BEACH] \
					and isle.shore_mask(c) != 0 and not taken.has(c):
				out.append(c)
	return out


## Wreckage washes up on random shore tiles. Returns the pickups made.
func wash_up(rng: RandomNumberGenerator, taken := {}) -> Array[Pickup]:
	var spots := shore_tiles(taken)
	for p in pickups:
		spots.erase(Vector2i(floor(p.gpos.x), floor(p.gpos.y)))
	var made: Array[Pickup] = []
	var piles := WASH_UP.duplicate()
	piles.append(["scrap", rng.randi_range(SCRAP_PILES.x, SCRAP_PILES.y), 1])
	for i in Mods.washup_planks:  # Tide Chart, Salted Wreckage
		piles.append(["planks", 1, 1])
	for pile in piles:
		for i in pile[1]:
			if spots.is_empty():
				return made
			var c: Vector2i = spots.pop_at(rng.randi_range(0, spots.size() - 1))
			made.append(add(pile[0], pile[2], Vector2(c) + Vector2(0.5, 0.5)))
	return made


## Maybe drop something where a drowned was put down (moved onto land if it fell in
## the water, or nothing if there is no land near).
func drop_from(kind: int, at: Vector2, rng: RandomNumberGenerator) -> Pickup:
	if not DROPS.has(kind) or rng.randf() >= DROPS[kind][1] * Mods.drop_chance:
		return null
	var spot := nearest_land(at)
	if spot.x < 0.0:
		return null
	return add(DROPS[kind][0], 1, spot)


func nearest_land(at: Vector2) -> Vector2:
	var best := Vector2(-1, -1)
	var best_d := 2.5
	var c0 := Vector2i(floor(at.x), floor(at.y))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var c := c0 + Vector2i(dx, dy)
			if isle.tile_at(c) in Charlie.WALKABLE:
				var p := Vector2(c) + Vector2(0.5, 0.5)
				if dx == 0 and dy == 0:
					p = at
				var d := p.distance_to(at)
				if d < best_d:
					best_d = d
					best = p
	return best


func add(kind: String, amount: int, at: Vector2) -> Pickup:
	var p := Pickup.new()
	parent.add_child(p)
	p.setup(kind, amount, at, isle)
	pickups.append(p)
	return p


## Charlie picked it up: into the Stock, off the isle.
func take(p: Pickup, stock: Stock) -> void:
	stock.have[p.kind] += p.amount
	pickups.erase(p)
	p.queue_free()


func clear() -> void:
	for p in pickups:
		if is_instance_valid(p):
			p.queue_free()
	pickups.clear()
