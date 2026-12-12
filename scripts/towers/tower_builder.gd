class_name TowerBuilder
extends RefCounted
## Builds, upgrades and runs the towers. The rule from the design doc: you can only
## build on dry ground that is lit (clear of fog), and it costs what the Stock holds.

var isle: IsleMap
var fog: FogGrid
var stock: Stock
var parent: Node2D        ## the y-sorted layer the towers stand in, with the drowned
var pulse_layer: Node2D   ## above the fog, so the light shows through it
var towers: Array[Tower] = []


func _init(p_isle: IsleMap, p_fog: FogGrid, p_stock: Stock, p_parent: Node2D, p_pulse_layer: Node2D) -> void:
	isle = p_isle
	fog = p_fog
	stock = p_stock
	parent = p_parent
	pulse_layer = p_pulse_layer


func tower_at(cell: Vector2i) -> Tower:
	for t in towers:
		if t.cell == cell:
			return t
	return null


## Why a Lantern Post can't go here, or "" if it can.
func why_not(cell: Vector2i) -> String:
	if not fog.in_bounds(cell):
		return "off the map"
	var t := isle.tile_at(cell)
	if not (t == IsleMap.Tile.DRY or t == IsleMap.Tile.DOCK):
		return "needs dry ground"
	if tower_at(cell) != null:
		return "already built on"
	if fog.level(cell) > 0:
		return "too foggy: build only on lit ground"
	if not stock.can_pay(TowerTypes.LANTERN_COST):
		return "not enough (3 Planks, 1 Glow Dust)"
	return ""


func build(cell: Vector2i) -> Tower:
	if why_not(cell) != "":
		return null
	stock.pay(TowerTypes.LANTERN_COST)
	var tower := Tower.new()
	parent.add_child(tower)
	tower.setup(cell, isle, fog, pulse_layer)
	towers.append(tower)
	return tower


## Why this tower can't go up a stage (`alt` takes the Burner fork at tier 3), or "".
func why_not_upgrade(tower: Tower, alt := false) -> String:
	var next := TowerTypes.next_stage(tower.stage, alt)
	if next < 0:
		return "fully upgraded"
	var scrap: int = TowerTypes.UPGRADE_SCRAP[next]
	if stock.have.scrap < scrap:
		return "needs %d Scrap" % scrap
	return ""


func upgrade(tower: Tower, alt := false) -> bool:
	if why_not_upgrade(tower, alt) != "":
		return false
	var next := TowerTypes.next_stage(tower.stage, alt)
	stock.pay({"scrap": TowerTypes.UPGRADE_SCRAP[next]})
	tower.set_stage(next)
	return true


func tick(delta: float, enemies: Array[Enemy]) -> void:
	for t in towers:
		t.tick(delta, enemies)


## Pulls every tower down (a new run). The caller rebuilds the fog's lights.
func clear() -> void:
	for t in towers:
		t.queue_free()
	towers.clear()
