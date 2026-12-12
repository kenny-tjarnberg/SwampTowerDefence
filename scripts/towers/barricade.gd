class_name Barricade
extends Node2D
## A Spike Barricade across a walking lane (doc: 4 Planks, 200 HP, blocks the beach
## lane). Walkers that reach it stop and bash it until it breaks; swimmers pass under.
## Art (art/CREDITS.md): 2 frames, whole and damaged (under half its HP).

signal broken(barricade: Barricade)

const ART := preload("res://art/towers/spike_barricade.png")
const FRAME := Vector2(181, 178)
const FOOT_ROW := 177.0
const SCALE := 0.313

var cell := Vector2i.ZERO
var max_hp := 200.0
var hp := 200.0
var done := false
var lanes: LanePaths
var _sprite: Sprite2D


func setup(p_cell: Vector2i, p_lanes: LanePaths) -> void:
	cell = p_cell
	lanes = p_lanes
	max_hp = TowerTypes.BARRICADE.hp
	hp = max_hp
	position = lanes.isle.grid_to_local(Vector2(cell) + Vector2(0.5, 0.5))
	_sprite = Sprite2D.new()
	_sprite.texture = ART
	_sprite.hframes = 2
	_sprite.centered = false
	_sprite.offset = Vector2(-FRAME.x / 2.0, -FOOT_ROW)
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.modulate = IsleMap.NIGHT  # daylight art, dimmed like the isle
	add_child(_sprite)
	lanes.blockers[cell] = self


func hit(damage: float) -> void:
	if done:
		return
	hp -= damage
	_sprite.frame = 1 if hp < max_hp / 2.0 else 0
	if hp <= 0.0:
		done = true
		lanes.blockers.erase(cell)
		broken.emit(self)
		queue_free()


func tick(_delta: float, _enemies: Array[Enemy]) -> void:
	pass


## Charlie nails it back together.
func mend(amount: float) -> void:
	if done:
		return
	hp = minf(hp + amount, max_hp)
	_sprite.frame = 1 if hp < max_hp / 2.0 else 0
