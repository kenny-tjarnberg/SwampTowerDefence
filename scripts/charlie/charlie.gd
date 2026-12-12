class_name Charlie
extends Node2D
## Charlie walks the isles with his lantern staff (design doc: Charlie at night): his
## lantern clears a moving circle of fog, he picks up whatever he walks over (wreckage,
## drops) and mends Spike Barricades with Scrap.
## Art: SwampGame's own Charlie sheets (art/charlie/, art/CREDITS.md), the base body
## with the lantern staff layered over it, 8 frames a row: idle/walk, front/back.
## The front rows face right and the back rows face left; mirrored for the others.

signal picked_up(p: Pickup)

## A drowned shoved him (owner chose knockback over health or game over): he is thrown
## back, drops a little of what he carries (main.gd spills it as pickups) and his
## lantern gutters for a few seconds, so the fog closes in round him.
const HIT_REACH := 0.55        ## tiles: a drowned this close shoves him
const KNOCK_SPEED := 5.0       ## tiles per second at the start of the shove
const KNOCK_TIME := 0.35
const GUTTER_TIME := 4.0       ## seconds his lantern burns low afterwards
const HIT_COOLDOWN := 1.5      ## no second shove straight after the first

const BODY := preload("res://art/charlie/base.png")
const STAFF := preload("res://art/charlie/staff_lantern.png")
const FRAME := 256.0
const COLUMNS := 8
const FEET_Y := 240.0
const ROWS := {"idle_front": 0, "walk_front": 1, "idle_back": 2, "walk_back": 3}
## The sheets are 4x detail; shown at 1/4 Charlie stands about 40 px, the doc's size.
const SCALE := 0.25
const WALK_FPS := 15.0
const IDLE_FPS := 5.0

## Tiles per second (a bit quicker than a Bone Crab: he has to get around).
## Screen pixels per second, the same in every direction (SwampGame's player.gd moves
## in screen pixels too). Moving by grid tiles made up/down twice as fast as left/right
## on screen, because a tile is twice as wide as it is tall.
const SCREEN_SPEED := 86.0
const LANTERN_RADIUS := 1.8
const LANTERN_RATE := 1.6
## Picks up anything within this many tiles of his feet.
const REACH := 0.7
## Mending a barricade: within this many tiles, 1 Scrap for this much HP.
const MEND_REACH := 1.6
const MEND_COST := {"scrap": 1}
const MEND_HP := 60.0

const WALKABLE := [IsleMap.Tile.DRY, IsleMap.Tile.MUD, IsleMap.Tile.REEDS, IsleMap.Tile.BEACH,
		IsleMap.Tile.DOCK, IsleMap.Tile.BRIDGE]

var gpos := Vector2.ZERO
var isle: IsleMap
var fog: FogGrid
var light_index := -1
var facing_back := false
var flip := false
var walking := false
var _anim := 0.0
var _body: Sprite2D
var _staff: Sprite2D
var _glow: LanternGlow
var _knock := Vector2.ZERO   ## grid tiles per second, while being thrown back
var _knock_left := 0.0
var gutter_left := 0.0
var _hit_cool := 0.0
## Where the lantern hangs from his feet (SwampGame charlie_gear_data STAFF_LIGHTS),
## for the unflipped sheet: the front rows face right, the back rows face left.
const LAMP_FRONT := Vector2(16, -29)
const LAMP_BACK := Vector2(-16, -29)


func setup(p_isle: IsleMap, p_fog: FogGrid, at: Vector2) -> void:
	isle = p_isle
	fog = p_fog
	gpos = at
	_body = _layer(BODY)
	_staff = _layer(STAFF)
	_glow = LanternGlow.make(80.0, 0.7)  # SwampGame's Charlie lantern: warm, 80 px
	add_child(_glow)
	add_lantern()
	_place()


func _layer(tex: Texture2D) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.hframes = COLUMNS
	s.vframes = ROWS.size()
	s.centered = false
	s.offset = Vector2(-FRAME / 2.0, -FEET_Y)
	s.scale = Vector2(SCALE, SCALE)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(s)
	return s


## His lantern's light in the fog (call again after the fog's lights are cleared).
func add_lantern() -> void:
	light_index = fog.add_light(gpos, LANTERN_RADIUS * Mods.charlie_lantern, LANTERN_RATE)


func can_stand(g: Vector2) -> bool:
	var c := Vector2i(floor(g.x), floor(g.y))
	return isle.tile_at(c) in WALKABLE if fog.in_bounds(c) else false


## Walks toward a direction given on screen (WASD): up, down, left, right as you see them.
func walk(screen_dir: Vector2, delta: float) -> void:
	_tick_hit(delta)
	if _knock_left > 0.0:
		screen_dir = Vector2.ZERO  # no steering while thrown back
		_knock_left -= delta
		var k := _knock * delta * (_knock_left / KNOCK_TIME + 0.3)
		if can_stand(gpos + k):
			gpos += k
	walking = screen_dir != Vector2.ZERO
	if walking:
		var g := Iso.to_grid(screen_dir.normalized() * SCREEN_SPEED * Mods.charlie_speed * delta)
		# slide along shores: try the whole step, then each half of it
		if can_stand(gpos + g):
			gpos += g
		elif can_stand(gpos + Vector2(g.x, 0)):
			gpos += Vector2(g.x, 0)
		elif can_stand(gpos + Vector2(0, g.y)):
			gpos += Vector2(0, g.y)
		facing_back = screen_dir.y < 0.0
		if screen_dir.x != 0.0:
			# front rows face right, back rows face left
			flip = screen_dir.x < 0.0 if not facing_back else screen_dir.x > 0.0
	_anim += delta * (WALK_FPS if walking else IDLE_FPS)
	_place()


func _place() -> void:
	position = isle.grid_to_local(gpos)
	if light_index >= 0 and light_index < fog.lights.size():
		fog.lights[light_index]["pos"] = gpos
	var row: int = ROWS[("walk_" if walking else "idle_") + ("back" if facing_back else "front")]
	var f := row * COLUMNS + int(_anim) % COLUMNS
	if _glow:
		var lamp := LAMP_BACK if facing_back else LAMP_FRONT
		_glow.position = Vector2(-lamp.x if flip else lamp.x, lamp.y)
	for s in [_body, _staff]:
		s.frame = f
		s.flip_h = flip
		s.offset.x = -FRAME / 2.0


## Picks up every pickup within reach; returns how many.
func gather(pickups: Array[Pickup]) -> int:
	var n := 0
	for p in pickups:
		if is_instance_valid(p) and not p.taken and p.gpos.distance_to(gpos) <= REACH:
			p.taken = true
			picked_up.emit(p)
			n += 1
	return n


## The nearest damaged barricade in reach, or null.
func barricade_to_mend(towers: Array[Node2D]) -> Barricade:
	var best: Barricade = null
	var best_d := MEND_REACH
	for t in towers:
		if t is Barricade and is_instance_valid(t) and not t.done and t.hp < t.max_hp:
			var d := (Vector2(t.cell) + Vector2(0.5, 0.5)).distance_to(gpos)
			if d <= best_d:
				best_d = d
				best = t
	return best


## A drowned at `from` (grid) shoves him. Returns false while he is still reeling
## from the last shove.
func knock(from: Vector2) -> bool:
	if _hit_cool > 0.0:
		return false
	var away := gpos - from
	if away.length() < 0.01:
		away = Vector2(1, 1)
	_knock = away.normalized() * KNOCK_SPEED
	_knock_left = KNOCK_TIME
	gutter_left = GUTTER_TIME
	_hit_cool = HIT_COOLDOWN
	return true


func _tick_hit(delta: float) -> void:
	_hit_cool = maxf(_hit_cool - delta, 0.0)
	var was := gutter_left > 0.0
	gutter_left = maxf(gutter_left - delta, 0.0)
	var low := gutter_left > 0.0
	# the lantern gutters: hardly any light, coming back over the last second
	var k := 1.0 if not low else clampf(1.0 - gutter_left, 0.0, 1.0) * 0.85 + 0.15
	if light_index >= 0 and light_index < fog.lights.size():
		fog.lights[light_index]["rate"] = LANTERN_RATE * k
		fog.lights[light_index]["radius"] = LANTERN_RADIUS * Mods.charlie_lantern * (0.4 + 0.6 * k)
	if _glow:
		_glow.scale = Vector2.ONE * (0.4 + 0.6 * k)
		_glow.base_energy = 0.7 * k
	# a short red flash on the shove itself
	modulate = Color(1.0, 0.55, 0.5) if _knock_left > 0.0 else Color.WHITE
	if was and not low:
		modulate = Color.WHITE
