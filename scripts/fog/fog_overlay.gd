class_name FogOverlay
extends Node2D
## Shows a FogGrid the way the main game shows its Bogbreath (SwampGame
## scripts/world/bogbreath.gd): Gemini's fog pieces (art/fog/, copied from the main game)
## drifting on the wind, thick where the grid is thick and gone where it is clear.
## Owner: "go grab the fog generator from swampgame". No drawn fog, no dither: this only
## moves, flips and fades the pieces.
##
## - One bank or puff per tile, each drifting a little way down the wind and fading out
##   and in again, so the fog creeps without ever running out. Its opacity follows the
##   grid's fog read smoothly at where the piece is, so clearings have soft edges.
## - Thin wisps rise off the open water and drift away, as in the main game.

const BANKS := [preload("res://art/fog/fog_bank_1.png"), preload("res://art/fog/fog_bank_2.png"),
		preload("res://art/fog/fog_bank_3.png")]
const PUFFS := [preload("res://art/fog/fog_puff_1.png"), preload("res://art/fog/fog_puff_2.png"),
		preload("res://art/fog/fog_puff_3.png"), preload("res://art/fog/fog_puff_4.png")]
const WISPS := [preload("res://art/fog/fog_wisp_1.png"), preload("res://art/fog/fog_wisp_2.png"),
		preload("res://art/fog/fog_wisp_3.png"), preload("res://art/fog/fog_wisp_4.png"),
		preload("res://art/fog/fog_wisp_5.png")]
const PIECE_SCALE := 0.5      ## the pieces are 2x art: one art pixel = one world pixel
## How opaque one piece is at full fog. Pieces overlap about three deep, so Thick fog
## hides what is under it and Haze is a thin veil.
const PIECE_ALPHA := 0.62
const LIFT := 14.0            ## px the fog floats above the ground
const DRIFT := 0.9            ## tiles a piece travels down the wind over its life
const STILL_DRIFT := 0.25     ## ... with no wind it just sways
const LIFE := Vector2(7.0, 13.0)
const FADE_RATE := 1.5        ## how fast a piece follows the grid (alpha per second)
const WISP_COUNT := 14
const WISP_ALPHA := 0.35

var grid: FogGrid
var isle: IsleMap
var _pieces: Array[Dictionary] = []
var _wisps: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


## bounds: kept for the old call (the map's box); the pieces are placed by tile.
func setup(fog: FogGrid, _bounds: Rect2, p_isle: IsleMap = null) -> void:
	grid = fog
	isle = p_isle
	_rng.seed = 4111
	for y in fog.height:
		for x in fog.width:
			var big := _rng.randf() < 0.55
			var tex: Texture2D = BANKS[_rng.randi() % BANKS.size()] if big else PUFFS[_rng.randi() % PUFFS.size()]
			var d := {"spr": _sprite(tex), "home": Vector2(x, y) + Vector2(0.5, 0.5),
				"jitter": Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35)),
				"life": _rng.randf_range(LIFE.x, LIFE.y), "age": 0.0, "shown": 0.0,
				"base": _rng.randf_range(0.8, 1.0)}
			d.age = d.life * _rng.randf()
			_pieces.append(d)
	for i in WISP_COUNT:
		var d := {"spr": _sprite(WISPS[i % WISPS.size()]), "pos": Vector2.ZERO, "life": 1.0, "age": 0.0}
		_respawn_wisp(d, _rng.randf())
		_wisps.append(d)
	refresh()


func _sprite(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.scale = Vector2.ONE * PIECE_SCALE
	s.flip_h = _rng.randf() < 0.5
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.modulate.a = 0.0
	add_child(s)
	return s


## The pieces read the grid as they move; this makes them snap to it at once (after
## the fog is reset or painted by hand).
func refresh() -> void:
	if grid == null:
		return
	for d in _pieces:
		d.shown = _target(d)
		_show(d)


## The grid's fog at a point (in tiles), read smoothly between tile centres, 0..1.
func sample(g: Vector2) -> float:
	var p := g - Vector2(0.5, 0.5)
	var c := Vector2i(floor(p.x), floor(p.y))
	var f := p - Vector2(c)
	var a := lerpf(grid.get_fog(c), grid.get_fog(c + Vector2i(1, 0)), f.x)
	var b := lerpf(grid.get_fog(c + Vector2i(0, 1)), grid.get_fog(c + Vector2i(1, 1)), f.x)
	return clampf(lerpf(a, b, f.y) / FogGrid.MAX_FOG, 0.0, 1.0)


func _wind_tiles() -> Vector2:
	if grid.wind_strength == 0:
		return Vector2.ZERO
	return Vector2(grid.wind_vector()).normalized()


func _where(d: Dictionary) -> Vector2:
	var t: float = d.age / d.life
	var w := _wind_tiles()
	var run := w * DRIFT * (0.6 + 0.4 * grid.wind_strength) if w != Vector2.ZERO \
			else Vector2(sin(d.life), cos(d.life)) * STILL_DRIFT
	return d.home + d.jitter + run * (t - 0.5)


func _target(d: Dictionary) -> float:
	var t: float = d.age / d.life
	var envelope := sin(PI * t)  # fades in, drifts, fades out, starts over
	return pow(sample(_where(d)), 0.75) * envelope * float(d.base)


func _show(d: Dictionary) -> void:
	var s: Sprite2D = d.spr
	s.position = (Iso.to_screen(_where(d)) - Vector2(0, LIFT)).round()
	s.modulate.a = float(d.shown) * PIECE_ALPHA


func _process(delta: float) -> void:
	if grid == null:
		return
	for d in _pieces:
		d.age += delta * (0.7 + 0.3 * grid.wind_strength)
		if d.age >= d.life:
			d.age = 0.0
			d.life = _rng.randf_range(LIFE.x, LIFE.y)
			d.jitter = Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.35, 0.35))
			(d.spr as Sprite2D).flip_h = _rng.randf() < 0.5
		d.shown = move_toward(d.shown, _target(d), FADE_RATE * delta)
		_show(d)
	_move_wisps(delta)


func _move_wisps(delta: float) -> void:
	var w := Iso.to_screen(_wind_tiles()) * (6.0 + 4.0 * grid.wind_strength)
	for d in _wisps:
		var s: Sprite2D = d.spr
		d.age += delta
		if d.age >= d.life:
			_respawn_wisp(d, 0.0)
			continue
		var t: float = d.age / d.life
		d.pos += w * delta + Vector2(0, -1.2 * delta)  # rising off the water
		s.position = d.pos.round()
		# a wisp unrolls as it drifts: a little longer and flatter over its life
		s.scale = Vector2(PIECE_SCALE * (0.85 + 0.35 * t), PIECE_SCALE * (1.05 - 0.2 * t))
		var fade := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.65, 1.0, t))
		s.modulate.a = fade * float(d.base) * WISP_ALPHA


## A wisp starts over open water somewhere on the map.
func _respawn_wisp(d: Dictionary, age_frac: float) -> void:
	var g := Vector2.ZERO
	for tries in 16:
		g = Vector2(_rng.randf() * grid.width, _rng.randf() * grid.height)
		if isle == null or isle.is_water(Vector2i(floor(g.x), floor(g.y))):
			break
	d.pos = Iso.to_screen(g) + Vector2(0, Iso.WATER_DROP - 6.0)
	d.life = _rng.randf_range(9.0, 18.0)
	d.age = d.life * age_frac
	d.base = _rng.randf_range(0.55, 0.95)
	(d.spr as Sprite2D).flip_h = _rng.randf() < 0.5
