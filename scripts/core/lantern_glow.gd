class_name LanternGlow
extends PointLight2D
## A warm lantern light that breathes and flickers, made the main game's way
## (SwampGame scripts/core/light_util.gd make_lantern: a soft radial PointLight2D with
## its heart dimmed so lanterns never blow out). Owner: "add some animation warm light
## around the lanterns". It only lights the art under it; nothing is drawn.

const WARM := Color(1.0, 0.75, 0.42)
const LANTERN_DIM := 0.62   ## SwampGame's LANTERN_DIM: Kenny found full hearts too bright

var base_energy := 0.9
var _t := 0.0
var _speed := 1.0


static func make(radius_px: float, energy := 0.9, color := WARM) -> LanternGlow:
	var g := Gradient.new()
	g.set_color(0, Color(LANTERN_DIM, LANTERN_DIM, LANTERN_DIM, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	var light := LanternGlow.new()
	light.texture = tex
	light.texture_scale = radius_px * 2.0 / 128.0
	light.color = color
	light.base_energy = energy
	light.energy = energy
	light._t = randf() * 100.0
	light._speed = randf_range(0.8, 1.25)
	return light


## A slow breath with a quick candle flicker on top.
func _process(delta: float) -> void:
	_t += delta * _speed
	var breath := 0.08 * sin(_t * 1.7)
	var flicker := 0.06 * sin(_t * 11.0 + sin(_t * 3.1) * 2.0) + 0.04 * sin(_t * 23.0)
	energy = base_energy * (1.0 + breath + flicker)
