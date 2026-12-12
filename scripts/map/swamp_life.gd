class_name SwampLife
extends Node2D
## Small swamp life, for mood only (owner: "add abit of the life from swampgame, its abit
## stale now"). Nothing here is a task, gives anything or gets in the way.
## All of it is the main game's own art, copied unchanged into art/life/ (art/CREDITS.md):
## its Murkwell water frames (rings, bubbles, a jumping fish, splashes, duckweed and
## leaves) and its wildlife strips (frogs, the heron). Code only places, moves, fades and
## swaps frames, as the main game's murkwell.gd and wildlife.gd do.
##
##   ripples    rings spread here and there on the open water; bubbles rise and pop
##   fish       now and then a fish jumps out of the water and splashes back
##   drift      duckweed and leaves float on the wind over the water
##   frogs      frogs sit on the banks croaking; one jumps into the water with a plop
##              when Charlie or a drowned comes close, and another climbs out later
##   fireflies  little amber sparks wander over the reeds, blinking, each with a tiny glow
##   heron      once in a while a heron flies over, high above the fog
## Put this node at the map's origin, between the isle and the standing things.

const DIR := "res://art/life/%s.png"
const SCALE := 0.5            ## the main game's fx and wildlife are 2x art at half size
const FROG_SIZE := 1.25       ## wildlife.gd: a touch bigger than life, so they read
const FROG_TINT := Color(0.84, 0.86, 0.78)
## Strips: frames, anchor in the cell (wildlife.gd STRIPS).
const FROG_SIT := [4, Vector2(10, 20)]
const FROG_JUMP := [4, Vector2(19, 12)]
const HERON_FRAMES := 3

const FROGS := 6
const DRIFTERS := 18
const FIREFLIES := 16
const FROG_SPOOK := 1.6       ## tiles: a frog dives in when anything walks this close

var isle: IsleMap
var fog: FogGrid
## Callable returning an Array of grid positions (Vector2) of things that walk about.
var walkers: Callable
var rng := RandomNumberGenerator.new()

var _tex := {}
var _water: Array[Vector2i] = []
var _banks: Array[Dictionary] = []   ## {cell, water_dir}
var _frogs: Array[Dictionary] = []
var _drift: Array[Dictionary] = []
var _flies: Array[Dictionary] = []
var _heron: Dictionary = {}
var _next_ripple := 0.0
var _next_fish := 4.0
var _next_heron := 20.0
var _fx_layer: Node2D
var _high: Node2D


func setup(p_isle: IsleMap, p_fog: FogGrid, p_walkers: Callable, high_layer: Node2D) -> void:
	isle = p_isle
	fog = p_fog
	walkers = p_walkers
	_high = high_layer
	rng.seed = 2207
	_fx_layer = Node2D.new()
	add_child(_fx_layer)
	_find_places()
	for i in DRIFTERS:
		var d := {"spr": _sprite(["duckweed_0", "duckweed_1", "duckweed_2", "duckweed_3", "duckweed_4",
				"leaf_0", "leaf_1", "leaf_2"][i % 8]), "g": Vector2.ZERO, "spin": rng.randf_range(-0.2, 0.2)}
		d.spr.modulate.a = 0.85
		_place_drifter(d)
		_drift.append(d)
	for i in FROGS:
		var f := {"spr": _strip_sprite("frog_sit", FROG_SIT), "state": "sit", "t": rng.randf() * 4.0,
				"cell": Vector2i.ZERO, "dir": Vector2.ZERO, "pos": Vector2.ZERO, "wait": 0.0}
		f.spr.modulate = FROG_TINT
		_frog_out(f)
		_frogs.append(f)
	for i in FIREFLIES:
		var fl := {"spr": _sprite("glint_amber_s"), "home": Vector2.ZERO, "t": rng.randf() * 10.0,
				"speed": rng.randf_range(0.4, 0.8), "glow": LanternGlow.make(16.0, 0.35, Color(1.0, 0.85, 0.45))}
		fl.spr.add_child(fl.glow)
		fl.spr.scale = Vector2.ONE * SCALE * 0.6
		var b: Dictionary = _banks[rng.randi() % _banks.size()]
		fl.home = Vector2(b.cell) + Vector2(rng.randf(), rng.randf())
		_flies.append(fl)


func _find_places() -> void:
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if isle.is_water(c):
				_water.append(c)
				continue
			var t := isle.tile_at(c)
			if not (t in [IsleMap.Tile.DRY, IsleMap.Tile.MUD, IsleMap.Tile.REEDS, IsleMap.Tile.BEACH]):
				continue
			for dir in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				if isle.tile_at(c + dir) == IsleMap.Tile.DEEP_WATER:
					_banks.append({"cell": c, "water_dir": Vector2(dir)})
					break


func _tex_of(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(DIR % n)
	return _tex[n]


func _sprite(n: String, parent: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = _tex_of(n)
	s.scale = Vector2.ONE * SCALE
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	(parent if parent else self).add_child(s)
	return s


func _strip_sprite(n: String, strip: Array) -> Sprite2D:
	var s := _sprite(n)
	_set_strip(s, n, strip)
	return s


func _set_strip(s: Sprite2D, n: String, strip: Array) -> void:
	s.texture = _tex_of(n)
	s.hframes = strip[0]
	s.centered = false
	s.offset = -strip[1]
	s.scale = Vector2.ONE * SCALE * FROG_SIZE


## A screen spot on the water surface (grid position in tiles).
func _on_water(g: Vector2) -> Vector2:
	return Iso.to_screen(g) + Vector2(0, Iso.WATER_DROP)


func _process(delta: float) -> void:
	if isle == null:
		return
	_tick_ripples(delta)
	_tick_drift(delta)
	_tick_frogs(delta)
	_tick_flies(delta)
	_tick_heron(delta)


# --- ripples, bubbles and the jumping fish (Murkwell frames) ---

func _tick_ripples(delta: float) -> void:
	_next_ripple -= delta
	if _next_ripple <= 0.0:
		_next_ripple = rng.randf_range(0.25, 0.9)
		var c: Vector2i = _water[rng.randi() % _water.size()]
		var at := _on_water(Vector2(c) + Vector2(rng.randf(), rng.randf()))
		if rng.randf() < 0.35:
			play(["bubble_small", "bubble_big", "ring_0"], at, 1.3, 0.7, Vector2(0, -6))
		else:
			play(["ring_0", "ring_1", "ring_2", "ring_3", "ring_4"], at, rng.randf_range(1.2, 2.0), 0.45)
	_next_fish -= delta
	if _next_fish <= 0.0:
		_next_fish = rng.randf_range(6.0, 14.0)
		var c: Vector2i = _water[rng.randi() % _water.size()]
		var at := _on_water(Vector2(c) + Vector2(0.5, 0.5))
		var flip := rng.randf() < 0.5
		play(["fish_0", "fish_1", "fish_2"], at + Vector2(0, -10), 0.7, 0.9, Vector2(0, -10), flip)
		get_tree().create_timer(0.65).timeout.connect(func() -> void:
			if is_inside_tree():
				play(["splash_0", "splash_1", "splash_2"], at + Vector2(10 if not flip else -10, 0), 0.5, 0.8)
				play(["ring_0", "ring_1", "ring_2", "ring_3", "ring_4"], at + Vector2(10 if not flip else -10, 0), 1.6, 0.5))


## Plays art frames once at a spot, fading out over the last part, then frees itself.
func play(frames: Array, at: Vector2, life: float, alpha: float, rise := Vector2.ZERO, flip := false) -> Sprite2D:
	var s := _sprite(frames[0], _fx_layer)
	s.position = at
	s.flip_h = flip
	s.modulate.a = alpha
	var tw := s.create_tween()
	var step := life / frames.size()
	for i in range(1, frames.size()):
		tw.tween_interval(step)
		var n: String = frames[i]
		tw.tween_callback(func() -> void: s.texture = _tex_of(n))
	tw.parallel().tween_property(s, "position", at + rise, life)
	tw.tween_property(s, "modulate:a", 0.0, step)
	tw.tween_callback(s.queue_free)
	return s


# --- duckweed and leaves on the wind ---

func _wind() -> Vector2:
	if fog.wind_strength == 0:
		return Vector2(0.03, 0.01)
	return Vector2(fog.wind_vector()).normalized() * (0.05 + 0.04 * fog.wind_strength)


func _place_drifter(d: Dictionary) -> void:
	var c: Vector2i = _water[rng.randi() % _water.size()]
	d.g = Vector2(c) + Vector2(rng.randf(), rng.randf())
	d.spr.rotation = rng.randf() * TAU


func _tick_drift(delta: float) -> void:
	var w := _wind()
	for d in _drift:
		d.g += w * delta
		var c := Vector2i(floor(d.g.x), floor(d.g.y))
		if not isle.is_water(c):
			_place_drifter(d)
		d.spr.rotation += float(d.spin) * delta
		d.spr.position = _on_water(d.g).round()


# --- frogs on the banks ---

func _frog_out(f: Dictionary) -> void:
	var b: Dictionary = _banks[rng.randi() % _banks.size()]
	f.cell = b.cell
	f.dir = b.water_dir
	f.pos = Vector2(b.cell) + Vector2(0.5, 0.5) + b.water_dir * 0.32
	f.state = "sit"
	f.t = rng.randf() * 3.0
	f.spr.visible = true
	_set_strip(f.spr, "frog_sit", FROG_SIT)
	f.spr.flip_h = Iso.to_screen(b.water_dir).x < 0.0
	f.spr.position = Iso.to_screen(f.pos).round()


func _tick_frogs(delta: float) -> void:
	var near: Array = walkers.call() if walkers.is_valid() else []
	for f in _frogs:
		match f.state:
			"sit":
				f.t += delta
				# sits still, croaks now and then (the strip's throat frames)
				var k := fmod(f.t, 5.0)
				f.spr.frame = 1 + int(k * 6.0) % 3 if k > 4.2 else 0
				for g in near:
					if (g as Vector2).distance_to(f.pos) < FROG_SPOOK:
						_frog_jump(f)
						break
			"jump":
				f.t += delta
				var p := clampf(f.t / 0.45, 0.0, 1.0)
				f.spr.frame = mini(int(p * 4.0), 3)
				var g: Vector2 = f.pos + f.dir * 0.7 * p
				f.spr.position = (Iso.to_screen(g) + Vector2(0, Iso.WATER_DROP * p - sin(PI * p) * 10.0)).round()
				if p >= 1.0:
					f.spr.visible = false
					var at := _on_water(f.pos + f.dir * 0.7)
					play(["splash_0", "splash_1", "splash_2"], at, 0.45, 0.7)
					play(["ring_0", "ring_1", "ring_2", "ring_3", "ring_4"], at, 1.5, 0.5)
					f.state = "gone"
					f.wait = rng.randf_range(8.0, 20.0)
			"gone":
				f.wait -= delta
				if f.wait <= 0.0:
					_frog_out(f)


func _frog_jump(f: Dictionary) -> void:
	f.state = "jump"
	f.t = 0.0
	_set_strip(f.spr, "frog_jump", FROG_JUMP)


# --- fireflies over the reeds ---

func _tick_flies(delta: float) -> void:
	for fl in _flies:
		fl.t += delta * float(fl.speed)
		var t: float = fl.t
		var wander := Vector2(sin(t * 0.9) + 0.5 * sin(t * 2.3), cos(t * 0.7) + 0.5 * sin(t * 1.9)) * 0.45
		fl.spr.position = (Iso.to_screen(fl.home + wander) - Vector2(0, 14 + 6 * sin(t * 1.3))).round()
		var blink := clampf(0.5 + 0.8 * sin(t * 2.7 + fl.home.x), 0.0, 1.0)
		fl.spr.modulate.a = blink
		fl.glow.energy = 0.35 * blink


# --- the heron ---

func _tick_heron(delta: float) -> void:
	if _heron.is_empty():
		_next_heron -= delta
		if _next_heron > 0.0 or _high == null:
			return
		var s := Sprite2D.new()
		s.texture = _tex_of("heron_fly")
		s.hframes = HERON_FRAMES
		s.scale = Vector2.ONE * SCALE
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		s.modulate = Color(0.7, 0.75, 0.8, 0.9)
		_high.add_child(s)
		var b := isle.bounds_px()
		var left_to_right := rng.randf() < 0.5
		var y := b.position.y + rng.randf_range(0.15, 0.7) * b.size.y
		var from := Vector2(b.position.x - 200.0, y)
		var to := Vector2(b.end.x + 200.0, y - rng.randf_range(40.0, 160.0))
		if not left_to_right:
			var tmp := from
			from = to
			to = tmp
		s.flip_h = not left_to_right
		_heron = {"spr": s, "from": from, "to": to, "t": 0.0, "life": (to - from).length() / 70.0}
		return
	_heron.t += delta
	var p: float = _heron.t / _heron.life
	var hs: Sprite2D = _heron.spr
	hs.position = (_heron.from as Vector2).lerp(_heron.to, p).round()
	hs.frame = int(_heron.t * 5.0) % HERON_FRAMES
	if p >= 1.0:
		hs.queue_free()
		_heron = {}
		_next_heron = rng.randf_range(35.0, 80.0)
