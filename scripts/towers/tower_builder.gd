class_name TowerBuilder
extends RefCounted
## Builds, upgrades and runs the towers. The design doc's rule: build only on dry ground
## that is lit (clear of fog), paying from the Stock. The Spike Barricade goes on a
## walking lane instead (it blocks it); the Fog Bellows must stand beside one.

var isle: IsleMap
var fog: FogGrid
var stock: Stock
var lanes: LanePaths
var parent: Node2D        ## the y-sorted layer the towers stand in, with the drowned
var pulse_layer: Node2D   ## above the fog, so the light shows through it
var towers: Array[Node2D] = []


func _init(p_isle: IsleMap, p_fog: FogGrid, p_stock: Stock, p_parent: Node2D, p_pulse_layer: Node2D,
		p_lanes: LanePaths = null) -> void:
	isle = p_isle
	fog = p_fog
	stock = p_stock
	parent = p_parent
	pulse_layer = p_pulse_layer
	lanes = p_lanes


func tower_at(cell: Vector2i) -> Node2D:
	for t in towers:
		if is_instance_valid(t) and t.cell == cell:
			return t
	return null


## Lantern Posts only (the ones you pick and upgrade).
func lantern_at(cell: Vector2i) -> Tower:
	return tower_at(cell) as Tower


## Why this kind can't go here, or "" if it can.
func why_not(cell: Vector2i, kind := TowerTypes.Kind.LANTERN_POST) -> String:
	if not fog.in_bounds(cell):
		return "off the map"
	var t := isle.tile_at(cell)
	if tower_at(cell) != null or IsleDecor.taken_tiles().has(cell):
		return "already taken"
	if kind == TowerTypes.Kind.SPIKE_BARRICADE:
		if not (t in [IsleMap.Tile.DRY, IsleMap.Tile.BEACH, IsleMap.Tile.MUD, IsleMap.Tile.BRIDGE]):
			return "needs a walking lane: ground, beach, mud or a bridge"
	elif not (t == IsleMap.Tile.DRY or t == IsleMap.Tile.DOCK):
		return "needs dry ground"
	if fog.level(cell) > 0:
		return "too foggy: build only on lit ground"
	if kind == TowerTypes.Kind.FOG_BELLOWS and lane_for(cell).is_empty():
		return "must stand beside a walking lane"
	if not stock.can_pay(TowerTypes.COSTS[kind]):
		return "not enough (%s)" % TowerTypes.COST_TEXT[kind]
	return ""


## The 6 lane tiles a Fog Bellows at `cell` would fill: the stretch of the nearest
## walking lane that starts beside it and runs on toward the cabin.
func lane_for(cell: Vector2i) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	if lanes == null:
		return best
	var best_d := INF
	for s in lanes.spawn_tiles(LanePaths.Route.WALK):
		var path := lanes.path_to_goal(LanePaths.Route.WALK, s)
		for i in path.size():
			var d := Vector2(path[i]).distance_to(Vector2(cell))
			if d < best_d and d <= TowerTypes.BELLOWS.near and path[i] != cell:
				best_d = d
				best = []
				for j in range(i, mini(i + TowerTypes.BELLOWS.lane_len, path.size())):
					best.append(path[j])
	return best


func build(cell: Vector2i, kind := TowerTypes.Kind.LANTERN_POST) -> Node2D:
	if why_not(cell, kind) != "":
		return null
	stock.pay(TowerTypes.COSTS[kind])
	var tower: Node2D
	match kind:
		TowerTypes.Kind.LANTERN_POST:
			var lp := Tower.new()
			parent.add_child(lp)
			lp.setup(cell, isle, fog, pulse_layer)
			tower = lp
		TowerTypes.Kind.FOG_BELLOWS:
			var fb := FogBellows.new()
			parent.add_child(fb)
			fb.setup(cell, isle, fog, pulse_layer, lane_for(cell))
			tower = fb
		TowerTypes.Kind.SPIKE_BARRICADE:
			var sb := Barricade.new()
			parent.add_child(sb)
			sb.setup(cell, lanes)
			sb.broken.connect(func(b: Barricade) -> void: towers.erase(b))
			tower = sb
	towers.append(tower)
	return tower


## Each night every Fog Bellows burns 1 Bog Gas; one that can't is idle tonight.
## Returns how many went idle.
func start_night(night := 1) -> int:
	var idle := 0
	for t in towers:
		if t is FogBellows:
			t.active = night <= Mods.free_gas_nights \
					or stock.pay({"bog_gas": TowerTypes.BELLOWS.gas_per_night})
			t.cooldown = 2.0
			if not t.active:
				idle += 1
	return idle


## Why this tower can't go up a stage (`alt` takes the Burner fork at tier 3), or "".
func why_not_upgrade(tower: Node2D, alt := false) -> String:
	if not tower is Tower:
		return "only Lantern Posts upgrade"
	var next := TowerTypes.next_stage(tower.stage, alt)
	if next < 0:
		return "fully upgraded"
	var scrap: int = TowerTypes.UPGRADE_SCRAP[next]
	if stock.have.scrap < scrap:
		return "needs %d Scrap" % scrap
	return ""


func upgrade(tower: Node2D, alt := false) -> bool:
	if why_not_upgrade(tower, alt) != "":
		return false
	var next := TowerTypes.next_stage(tower.stage, alt)
	stock.pay({"scrap": TowerTypes.UPGRADE_SCRAP[next]})
	tower.set_stage(next)
	return true


func tick(delta: float, enemies: Array[Enemy]) -> void:
	for t in towers.duplicate():
		if is_instance_valid(t):
			t.tick(delta, enemies)


## Pulls every tower down (a new run). The caller rebuilds the fog's lights.
func clear() -> void:
	for t in towers:
		if is_instance_valid(t):
			if t is Barricade and lanes != null:
				lanes.blockers.erase(t.cell)
			t.queue_free()
	towers.clear()
