class_name Tower
extends Node2D
## A Lantern Post on one tile. Every few seconds, if any drowned are in reach, its
## lantern flares: a pulse of light hurts every drowned in range at once. Fog shortens
## its reach (Haze -20%, Fog -50% around the post), and drowned standing in Thick fog
## are hidden from it. Its light also burns the fog back around it.
## Art (art/CREDITS.md): one picture per stage, and a 4-frame light pulse that code
## only scales, fades and swaps (the owner's rule: no graphics drawn in code).

signal pulsed(tower: Tower, hits: int)

## Tier 1's scale; each stage is scaled to its own height (TowerTypes.LANTERN).
const ART_SCALE := 0.44
const FOOT_TO_CENTRE := 14.0      # art px from the picture's bottom to the tile centre
const PULSE := preload("res://art/fx/lantern_pulse.png")
const PULSE_FRAMES := 4
const PULSE_RING_PX := 120.0      # width of the ring in every frame of the art
const PULSE_TIME := 0.4           # seconds the pulse plays
const LIGHT_RATE := 1.0           # fog levels per second its light burns

var kind := TowerTypes.Kind.LANTERN_POST
var stage := TowerTypes.Stage.T1
var cell := Vector2i.ZERO
var stats: Dictionary
var fog: FogGrid
var isle: IsleMap
var pulse_layer: Node2D
var cooldown := 0.0
var pulses := 0                   # counted for tests and tuning
var _sprite: Sprite2D
var _light := -1
var _glow: LanternGlow
const GLOW_RADIUS := 80.0       # px of warm light round the lamp


func setup(p_cell: Vector2i, p_isle: IsleMap, p_fog: FogGrid, p_pulse_layer: Node2D) -> void:
	cell = p_cell
	isle = p_isle
	fog = p_fog
	pulse_layer = p_pulse_layer
	position = isle.grid_to_local(centre())
	_sprite = Sprite2D.new()
	_sprite.centered = false
	_sprite.scale = Vector2(ART_SCALE, ART_SCALE)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # shrunk art stays clean
	add_child(_sprite)
	_light = fog.add_light(centre(), 1.0, LIGHT_RATE)
	_glow = LanternGlow.make(GLOW_RADIUS, 0.85)
	add_child(_glow)
	set_stage(TowerTypes.Stage.T1)


func centre() -> Vector2:
	return Vector2(cell) + Vector2(0.5, 0.5)


func set_stage(s: int) -> void:
	stage = s as TowerTypes.Stage
	stats = TowerTypes.LANTERN[s]
	var tex: Texture2D = load(stats.art)
	_sprite.texture = tex
	var size := Vector2(tex.get_size())
	var k: float = stats.height / size.y
	_sprite.scale = Vector2(k, k)
	# bottom middle of the art on the tile's front corner, i.e. FOOT_TO_CENTRE below the centre
	_sprite.offset = Vector2(-size.x / 2.0, -size.y + FOOT_TO_CENTRE)
	fog.lights[_light]["radius"] = stats.burn * Mods.post_burn
	# the warm glow sits at the lamp, near the top of the post; the Burner burns hotter
	_glow.position = Vector2(0, FOOT_TO_CENTRE - stats.height * 0.82)
	_glow.texture_scale = GLOW_RADIUS * (1.0 + 0.12 * stats.burn) * 2.0 / 128.0
	_glow.color = LanternGlow.WARM if s != TowerTypes.Stage.BURNER else Color(1.0, 0.55, 0.3)
	_glow.base_energy = 0.75 + 0.08 * level_of(s)


## Reach in tiles right now: shorter when the post stands in fog.
func reach() -> float:
	return stats.range * Mods.post_reach * TowerTypes.FOG_RANGE[fog.level(cell)]


## Can the lantern's light reach this drowned?
func can_hit(e: Enemy) -> bool:
	if e.done or fog.level(e.current_tile()) >= 3:
		return false
	return e.gpos.distance_to(centre()) <= reach()


func tick(delta: float, enemies: Array[Enemy]) -> void:
	cooldown = maxf(cooldown - delta, 0.0)
	if cooldown > 0.0:
		return
	var targets: Array[Enemy] = []
	for e in enemies:
		if can_hit(e):
			targets.append(e)
	if targets.is_empty():
		return
	cooldown = stats.every / Mods.post_speed
	pulses += 1
	for e in targets:
		e.hit(stats.damage * Mods.post_damage)
	_show_pulse()
	pulsed.emit(self, targets.size())


## The pulse art, centred on the tile, grown to the reach and fading out.
func _show_pulse() -> void:
	if pulse_layer == null:
		return
	var fx := Sprite2D.new()
	fx.texture = PULSE
	fx.hframes = PULSE_FRAMES
	fx.position = position
	# a ground circle of radius r tiles is r * sqrt(2) * 64 px wide on screen
	var s := reach() * sqrt(2.0) * Iso.TILE_W / PULSE_RING_PX
	fx.scale = Vector2(s, s) * 0.25
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pulse_layer.add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "frame", PULSE_FRAMES - 1, PULSE_TIME).from(0)
	# the rings are all one size, thinning: the sprite grows out to the reach
	tw.parallel().tween_property(fx, "scale", Vector2(s, s), PULSE_TIME).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(fx, "modulate:a", 0.0, PULSE_TIME).from(1.0) \
			.set_ease(Tween.EASE_IN)
	tw.tween_callback(fx.queue_free)


## 0 for tier 1 up to 3 for the tier-4 forks (a brighter lamp each step).
static func level_of(s: int) -> int:
	return mini(s, 3)
