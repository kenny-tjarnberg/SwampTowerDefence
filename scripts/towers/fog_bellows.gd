class_name FogBellows
extends Node2D
## The Fog Bellows: built beside a lane, it squeezes out bog gas that thickens the fog
## along 6 tiles of that lane (doc: +2 fog levels). Fog slows the drowned and turns
## them round, but it also hides them from the Lantern Posts: that is the trade-off.
## It burns 1 Bog Gas a night; without one it sits idle that night.
## Art (art/CREDITS.md): 3 frames (idle, half, shut with a puff) and a 4-frame fog
## blast that streams out of its nozzle down the lane; code only swaps, flips and fades.

const ART := preload("res://art/towers/fog_bellows.png")
const BLAST := preload("res://art/fx/fog_blast.png")
const FRAMES := 3
const FRAME := Vector2(193, 173)
const FOOT_ROW := 167.0           # the footing's front corner, centred in the frame
const SCALE := 0.326
const BLAST_FRAMES := 4
const BLAST_W := 90.0
const NOZZLE := Vector2(10, -24)  # from the tile centre, on screen (pick, matches the art)
const PUFF_ANIM := [0, 1, 2, 1, 0]
const PUFF_TIME := 0.7

var cell := Vector2i.ZERO
var lane_tiles: Array[Vector2i] = []   ## the 6 lane tiles it fills with fog
var active := false                     ## paid its Bog Gas tonight
var cooldown := 0.0
var puffs := 0
var fog: FogGrid
var isle: IsleMap
var fx_layer: Node2D
var _sprite: Sprite2D


func setup(p_cell: Vector2i, p_isle: IsleMap, p_fog: FogGrid, p_fx_layer: Node2D, lane: Array[Vector2i]) -> void:
	cell = p_cell
	isle = p_isle
	fog = p_fog
	fx_layer = p_fx_layer
	lane_tiles = lane
	position = isle.grid_to_local(Vector2(cell) + Vector2(0.5, 0.5))
	_sprite = Sprite2D.new()
	_sprite.texture = ART
	_sprite.hframes = FRAMES
	_sprite.centered = false
	_sprite.offset = Vector2(-FRAME.x / 2.0, -FOOT_ROW)
	_sprite.scale = Vector2(SCALE, SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sprite.modulate = IsleMap.NIGHT  # daylight art, dimmed like the isle
	# faces the way it blows: the art blows to the right on screen
	_sprite.flip_h = _blow_dir().x < 0.0
	add_child(_sprite)


## Which way the push runs on screen, from the first lane tile to the last.
func _blow_dir() -> Vector2:
	if lane_tiles.is_empty():
		return Vector2.RIGHT
	return Iso.to_screen(Vector2(lane_tiles[-1] - cell)).normalized()


func tick(delta: float, _enemies: Array[Enemy]) -> void:
	if not active:
		return
	cooldown = maxf(cooldown - delta, 0.0)
	if cooldown > 0.0:
		return
	cooldown = TowerTypes.BELLOWS.every
	puff()


## One squeeze: +2 fog on each of its lane tiles, with the art playing.
func puff() -> void:
	puffs += 1
	for c in lane_tiles:
		fog.add_fog(c, TowerTypes.BELLOWS.fog)
	_play()


func _play() -> void:
	var tw := create_tween()
	for f in PUFF_ANIM:
		tw.tween_callback(func() -> void: _sprite.frame = f)
		tw.tween_interval(PUFF_TIME / PUFF_ANIM.size())
	if fx_layer == null or lane_tiles.is_empty():
		return
	var blast := Sprite2D.new()
	blast.texture = BLAST
	blast.hframes = BLAST_FRAMES
	blast.centered = false
	blast.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var dir := _blow_dir()
	var nozzle := position + Vector2(NOZZLE.x * signf(dir.x if dir.x != 0.0 else 1.0), NOZZLE.y)
	var reach_px := (isle.grid_to_local(Vector2(lane_tiles[-1]) + Vector2(0.5, 0.5)) - nozzle).length()
	var k := reach_px / BLAST_W
	blast.flip_h = dir.x < 0.0
	blast.offset = Vector2(-BLAST_W if blast.flip_h else 0.0, -43.0 / 2.0)
	blast.position = nozzle
	blast.scale = Vector2(k, k * 0.8)
	fx_layer.add_child(blast)
	var bt := blast.create_tween()
	bt.tween_property(blast, "frame", BLAST_FRAMES - 1, PUFF_TIME).from(0)
	bt.parallel().tween_property(blast, "modulate:a", 0.0, PUFF_TIME * 1.4).from(0.9) \
			.set_ease(Tween.EASE_IN)
	bt.tween_callback(blast.queue_free)
