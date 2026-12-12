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
var slow := 0.0             ## tower slows (Raven crows, Cauldron sludge)
var slow_time := 0.0
var pin_time := 0.0         ## held in place (Chain harpoon)
var poison_dps := 0.0       ## Hex Brew sludge
var poison_time := 0.0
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
## Walk sheets (art/CREDITS.md): 8 frames x 4 facings, square frames of `frame` px,
## feet on `feet_y`, body centred. `scale` sets the size in game, `bar` the HP bar height.
const SHEETS := {
	EnemyTypes.Kind.BLOATED_SAILOR: {
		"tex": preload("res://art/enemies/bloated_sailor.png"),
		"frame": 224.0, "feet_y": 216.0, "scale": 0.212, "fps": 8.0, "bar": -48.0},  # 42 px tall
	EnemyTypes.Kind.BONE_CRAB: {
		"tex": preload("res://art/enemies/bone_crab.png"),
		"frame": 128.0, "feet_y": 120.0, "scale": 0.268, "fps": 10.0, "bar": -30.0},  # 30 px wide
	EnemyTypes.Kind.BLOATED_CAPTAIN: {
		"tex": preload("res://art/enemies/bloated_sailor.png"),
		"frame": 224.0, "feet_y": 216.0, "scale": 0.55, "fps": 6.0, "bar": -118.0},  # the sailor, 2.6 times as big
}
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
	var s: float = stats.speed * Mods.drowned_slow * (1.0 - EnemyTypes.FOG_SLOW[fog.level(c)])
	if route == LanePaths.Route.WALK and lanes.isle.tile_at(c) == IsleMap.Tile.MUD:
		s *= 1.0 - EnemyTypes.MUD_SLOW
	if slow_time > 0.0:
		s *= 1.0 - slow
	if pin_time > 0.0:
		s = 0.0
	return s


## Tower effects: slowed by `amount` (0-1) for `seconds`; the strongest one holds.
func slow_for(amount: float, seconds: float) -> void:
	if amount >= slow or slow_time <= 0.0:
		slow = amount
	slow_time = maxf(slow_time, seconds)


func pin_for(seconds: float) -> void:
	pin_time = maxf(pin_time, seconds)


## Poison: `dps` damage a second for `seconds` (a new dose replaces a weaker one).
func poison_for(dps: float, seconds: float) -> void:
	poison_dps = maxf(poison_dps, dps)
	poison_time = maxf(poison_time, seconds)


func advance(delta: float) -> void:
	if done:
		return
	slow_time -= delta
	pin_time -= delta
	if poison_time > 0.0:
		poison_time -= delta
		hit(poison_dps * delta, false)
		if done:
			return
	else:
		poison_dps = 0.0
	_flash = maxf(_flash - delta, 0.0)
	_bob += delta * 3.0
	_step_time += delta
	var move := current_speed() * delta
	var target := _centre(next_tile)
	var to := target - gpos
	if to.length() > 0.001:
		facing = facing_for(to) as Facing
		_anim += delta * SHEETS[kind].fps * current_speed() / stats.speed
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


func hit(damage: float, flash := true) -> void:
	if done:
		return
	hp -= damage
	if flash:
		_flash = 0.12
	queue_redraw()
	if hp <= 0.0:
		done = true
		died.emit(self)


func _draw() -> void:
	var r: float = stats.radius
	# a flat shadow on the ground at its feet; the art stands on it
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, r * 0.9, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sheet: Dictionary = SHEETS[kind]
	var f: float = sheet.frame
	var sc: float = sheet.scale
	var dest := Rect2(Vector2(-f / 2.0, -sheet.feet_y) * sc, Vector2(f, f) * sc)
	var src := Rect2(Vector2(posmod(int(_anim), 8), facing) * f, Vector2(f, f))
	var tint := Color(1.6, 1.5, 1.3) if _flash > 0.0 else Color.WHITE  # night comes from the CanvasModulate
	draw_texture_rect_region(sheet.tex, dest, src, tint)
	if hp < max_hp:
		var w := r * 2.0
		var top: float = sheet.bar
		draw_rect(Rect2(-r, top, w, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-r, top, w * maxf(hp / max_hp, 0.0), 3), Color("c9a24a"))
