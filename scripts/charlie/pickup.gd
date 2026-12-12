class_name Pickup
extends Node2D
## Something lying on the isle for Charlie to pick up: wreckage washed up at dawn, a
## gas bubble jar by the shore, or what a drowned dropped. Nothing lands in the Stock by
## itself: he has to walk over it (owner's rule).
## Art: SwampGame's drift planks, drift scrap and its firefly and wisp jars (art/CREDITS.md).

const ART := {
	"planks": preload("res://art/pickups/drift_planks.png"),
	"scrap": preload("res://art/pickups/drift_scrap.png"),
	"glow_dust": preload("res://art/pickups/jar_fireflies.png"),
	"bog_gas": preload("res://art/pickups/jar_wisp.png"),
}
## On-screen size: the drift heaps are 2x art; the jars are drawn small already.
const SCALE := {"planks": 0.45, "scrap": 0.45, "glow_dust": 0.6, "bog_gas": 0.5}
const NAMES := {"planks": "Planks", "scrap": "Scrap", "glow_dust": "Glow Dust", "bog_gas": "Bog Gas"}

var kind := "planks"
var amount := 1
var gpos := Vector2.ZERO
var taken := false
var _sprite: Sprite2D
var _t := 0.0


func setup(p_kind: String, p_amount: int, at: Vector2, isle: IsleMap) -> void:
	kind = p_kind
	amount = p_amount
	gpos = at
	position = isle.grid_to_local(gpos)
	_sprite = Sprite2D.new()
	_sprite.texture = ART[kind]
	_sprite.centered = false
	var size := Vector2(_sprite.texture.get_size())
	_sprite.offset = Vector2(-size.x / 2.0, -size.y + 2.0)
	_sprite.scale = Vector2.ONE * SCALE[kind]
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_sprite)
	_t = randf() * TAU
	if kind == "glow_dust" or kind == "bog_gas":  # the jars glow a little through the dark
		var g := LanternGlow.make(26.0, 0.55, Color(0.75, 1.0, 0.55) if kind == "glow_dust" else Color(0.5, 0.95, 0.85))
		g.position = Vector2(0, -6)
		add_child(g)


## A slow brightening so pickups can be spotted in the dark (no drawn glow: the art's
## own colours, only brightened).
func _process(delta: float) -> void:
	_t += delta * 2.2
	var k := 0.85 + 0.25 * (0.5 + 0.5 * sin(_t))
	_sprite.modulate = Color(k, k, k)


func label() -> String:
	return "+%d %s" % [amount, NAMES[kind]]
