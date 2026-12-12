class_name Enemy
extends Node2D
## One of the drowned. Walks tile to tile along its lane towards the cabin.
## Fog slows it and, in Fog or Thick, can send it the wrong way. The night
## director moves it with advance(), so pausing and speed-up work for free.
## It moves on the flat grid (gpos, in tiles); its node position is only where it is
## drawn, through the isometric view (the parent sits at the map origin).

signal reached_goal(enemy: Enemy)
signal died(enemy: Enemy)

var kind: int
var stats: Dictionary
var max_hp := 1.0
var hp := 1.0
var route: int
var tile: Vector2i          # the tile it last stood in the middle of
var next_tile: Vector2i     # where it is heading now
var lanes: LanePaths
var fog: FogGrid
var rng: RandomNumberGenerator
var wrong_turns := 0        # counted for tests and tuning
var _prev_tile := Vector2i(-1, -1)
var _step_time := 0.0
var _flash := 0.0
var _bob := 0.0
## Sprite sheets (art/CREDITS.md): 8 frames x 4 facings of 224 px, feet at y 216.
const SAILOR_SHEET := preload("res://art/enemies/bloated_sailor.png")
const FRAME := 224.0
const FEET_Y := 216.0
const SAILOR_SCALE := 0.212   # 42 px tall, beside Charlie's 40
const WALK_FPS := 8.0
enum Facing { SE, SW, NW, NE }   # the sheet's rows, in order
var facing := Facing.SE
var _anim := 0.0
var done := false
## Where it is on the grid, in tiles (the middle of a tile is x + 0.5).
var gpos := Vector2.ZERO


func setup(p_kind: int, spawn: Vector2i, p_lanes: LanePaths, p_fog: FogGrid,
		hp_mult: float, p_rng: RandomNumberGenerator) -> void:
	kind = p_kind
	stats = EnemyTypes.stats(kind)
	max_hp = stats.hp * hp_mult
	hp = max_hp
	route = stats.route
	lanes = p_lanes
	fog = p_fog
	rng = p_rng
	tile = spawn
	next_tile = spawn
	gpos = _centre(spawn)
	_place()
	_bob = rng.randf() * TAU
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_anim = rng.randf() * 8.0
	_choose_next()


static func _centre(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


## The tile it is standing in right now (by position, not by path).
func current_tile() -> Vector2i:
	return Vector2i(floor(gpos.x), floor(gpos.y))


## Tiles per second right now, after fog and mud.
func current_speed() -> float:
	var c := current_tile()
	var s: float = stats.speed * (1.0 - EnemyTypes.FOG_SLOW[fog.level(c)])
	if route == LanePaths.Route.WALK and lanes.isle.tile_at(c) == IsleMap.Tile.MUD:
		s *= 1.0 - EnemyTypes.MUD_SLOW
	return s


func advance(delta: float) -> void:
	if done:
		return
	_flash = maxf(_flash - delta, 0.0)
	_bob += delta * 3.0
	_step_time += delta
	var move := current_speed() * delta
	var target := _centre(next_tile)
	var to := target - gpos
	if to.length() > 0.001:
		facing = facing_for(to)
		_anim += delta * WALK_FPS * current_speed() / stats.speed
	if to.length() <= move:
		gpos = target
		_arrive(next_tile)
	else:
		gpos += to.normalized() * move
	_place()
	queue_redraw()


## Put the node where gpos is on screen: swimmers sit down at the water level.
func _place() -> void:
	position = lanes.isle.grid_to_local(gpos)


func _arrive(c: Vector2i) -> void:
	_prev_tile = tile
	tile = c
	var goal_kind := IsleMap.Tile.CABIN if route == LanePaths.Route.WALK else IsleMap.Tile.DOCK
	if lanes.isle.tile_at(c) == goal_kind:
		done = true
		reached_goal.emit(self)
		return
	_choose_next()
	_step_time = 0.0


func _choose_next() -> void:
	var lv := fog.level(tile)
	var lost := false
	if lv == 2:
		lost = rng.randf() < 1.0 - pow(1.0 - EnemyTypes.FOG_WRONG_TURN_PER_S, maxf(_step_time, 0.5))
	elif lv >= 3:
		lost = rng.randf() < EnemyTypes.THICK_WANDER_CHANCE
	if lost:
		var options := lanes.neighbours(route, tile)
		if options.size() > 1:
			options.erase(_prev_tile)
		if not options.is_empty():
			next_tile = options[rng.randi_range(0, options.size() - 1)]
			wrong_turns += 1
			return
	var path := lanes.path_to_goal(route, tile)
	next_tile = path[1] if path.size() > 1 else tile


## Which of the sheet's 4 diagonal facings fits a move along `grid_dir`, as seen on screen.
static func facing_for(grid_dir: Vector2) -> int:
	var s := Iso.to_screen(grid_dir)
	if s.y >= 0.0:
		return Facing.SE if s.x >= 0.0 else Facing.SW
	return Facing.NE if s.x >= 0.0 else Facing.NW


func hit(damage: float) -> void:
	if done:
		return
	hp -= damage
	_flash = 0.12
	queue_redraw()
	if hp <= 0.0:
		done = true
		died.emit(self)


func _draw() -> void:
	var r: float = stats.radius
	var col: Color = stats.color
	if _flash > 0.0:
		col = Color(1, 0.95, 0.8)
	var bob := sin(_bob) * 1.5
	# a flat shadow on the ground at its feet, then the body stands up from it
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r * 0.9, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2(0, -r * 0.9), 0.0, Vector2.ONE)
	match kind:
		EnemyTypes.Kind.BLOATED_SAILOR:
			# the art stands on the shadow by itself, so undo the body lift
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var size := Vector2(FRAME, FRAME) * SAILOR_SCALE
			var dest := Rect2(Vector2(-FRAME / 2.0, -FEET_Y) * SAILOR_SCALE, size)
			var src := Rect2(Vector2(posmod(int(_anim), 8), facing) * FRAME, Vector2(FRAME, FRAME))
			var tint := Color(1.6, 1.5, 1.3) if _flash > 0.0 else IsleMap.NIGHT  # daylight art, dimmed like the isle
			draw_texture_rect_region(SAILOR_SHEET, dest, src, tint)
		EnemyTypes.Kind.BONE_CRAB:
			for i in 3:
				var y := -r * 0.4 + i * r * 0.4
				draw_line(Vector2(-r * 0.6, y), Vector2(-r * 1.5, y + bob), col.darkened(0.3), 2.0)
				draw_line(Vector2(r * 0.6, y), Vector2(r * 1.5, y - bob), col.darkened(0.3), 2.0)
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2(-r * 0.4, -r * 0.5), 1.5, Color("1a1a14"))
			draw_circle(Vector2(r * 0.4, -r * 0.5), 1.5, Color("1a1a14"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if hp < max_hp:
		var w := r * 2.0
		var top := -48.0 if kind == EnemyTypes.Kind.BLOATED_SAILOR else -r * 2.0 - 10
		draw_rect(Rect2(-r, top, w, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-r, top, w * maxf(hp / max_hp, 0.0), 3), Color("c9a24a"))
