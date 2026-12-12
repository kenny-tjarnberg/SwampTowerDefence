class_name TowerBuilder
extends RefCounted
## Builds, upgrades and runs the Lantern Posts. The design doc's rule: build only on dry
## ground that is lit (clear of fog), paying Glow Dust from the Stock.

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


func lantern_at(cell: Vector2i) -> Tower:
	return tower_at(cell) as Tower


## Why a post can't go here, or "" if it can.
func why_not(cell: Vector2i, kind := TowerTypes.Kind.LANTERN_POST) -> String:
	if not fog.in_bounds(cell):
		return "off the map"
	var t := isle.tile_at(cell)
	if tower_at(cell) != null or IsleDecor.taken_tiles().has(cell):
		return "already taken"
	if not (t == IsleMap.Tile.DRY or t == IsleMap.Tile.DOCK):
		return "needs dry ground"
	if fog.level(cell) > 0:
		return "too foggy: build only on lit ground"
	if not stock.can_pay(TowerTypes.cost(kind)):
		return "needs %d Glow Dust" % TowerTypes.cost(kind)
	return ""


func build(cell: Vector2i, kind := TowerTypes.Kind.LANTERN_POST) -> Node2D:
	if why_not(cell, kind) != "":
		return null
	stock.pay(TowerTypes.cost(kind))
	var lp := Tower.new()
	parent.add_child(lp)
	lp.setup(cell, isle, fog, pulse_layer)
	towers.append(lp)
	return lp


## Why this tower can't go up a stage (`alt` takes the Burner fork at tier 3), or "".
func why_not_upgrade(tower: Node2D, alt := false) -> String:
	if not tower is Tower:
		return "only Lantern Posts upgrade"
	var next := TowerTypes.next_stage(tower.stage, alt)
	if next < 0:
		return "fully upgraded"
	if not stock.can_pay(TowerTypes.upgrade_cost(next)):
		return "needs %d Glow Dust" % TowerTypes.upgrade_cost(next)
	return ""


func upgrade(tower: Node2D, alt := false) -> bool:
	if why_not_upgrade(tower, alt) != "":
		return false
	var next := TowerTypes.next_stage(tower.stage, alt)
	stock.pay(TowerTypes.upgrade_cost(next))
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
			t.queue_free()
	towers.clear()
