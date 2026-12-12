class_name NightDirector
extends Node2D
## Runs the nights: dusk (waiting for you to start), then 3 waves of the drowned,
## then dusk again with the next night. The enemies are this node's children, so
## they are drawn under the fog. Sits at the isle map's origin and sorts its
## children by depth (y), so the cabin block placed in it hides the drowned behind it.
##
## Doc: night n has 3 waves, 6 + 3n enemies in total, enemy HP x (1 + 0.12n).

signal night_started(night: int)
signal night_cleared(night: int)
signal lost(night: int)
## A drowned was put down (for its drop): its kind and where it fell, in tiles.
signal enemy_died(kind: int, at: Vector2)

enum State { DUSK, NIGHT, LOST }

const WAVES_PER_NIGHT := 3
## Share of each night's drowned in waves 1, 2 and 3 (prototype pick: waves grow).
const WAVE_SHARES: Array[float] = [0.25, 0.35, 0.40]
const SPAWN_GAP := 0.7      # seconds between drowned in a wave (prototype pick)
const WAVE_GAP := 5.0       # seconds from a wave's last spawn to the next wave (prototype pick)

var lanes: LanePaths
var fog: FogGrid
var cabin: CabinLives
var rng := RandomNumberGenerator.new()

var state := State.DUSK
var night := 1
var wave := 0               # 1..3 while a night runs
var kills := 0
var escaped := 0            # reached the cabin
var _queue: Array = []      # [{ "kind": int, "wave": int }] still to spawn tonight
var night_total := 0         # drowned planned for tonight
var shutters := 0           # drowned the cabin turns away tonight (Lore: Thick Shutters)
var _spawn_timer := 0.0


func setup(p_lanes: LanePaths, p_fog: FogGrid, p_cabin: CabinLives, seed_value: int = -1) -> void:
	lanes = p_lanes
	fog = p_fog
	cabin = p_cabin
	y_sort_enabled = true
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	cabin.all_out.connect(_on_all_out)


func reset_run() -> void:
	for e in enemies():
		e.queue_free()
	state = State.DUSK
	night = 1
	wave = 0
	kills = 0
	escaped = 0
	_queue.clear()
	cabin.reset()


func enemies() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for c in get_children():
		if c is Enemy and not c.done:
			out.append(c)
	return out


static func enemies_in_night(n: int) -> int:
	return 6 + 6 * n   # doc: 6 + 3n; raised twice (owner: "there is no danger at all", then "you get charged")


static func hp_multiplier(n: int) -> float:
	return 1.0 + 0.3 * n + 0.12 * n * n   # doc: 0.12 a night; steeper, so a Tide is only held with the Lore behind it


## Share of Bone Crabs among a night's drowned (prototype pick: more crabs later).
static func crab_share(n: int) -> float:
	return minf(0.2 + 0.05 * n, 0.5)


## Tonight's drowned, wave by wave: [{ "kind", "wave" }], in spawn order.
func plan_night(n: int) -> Array:
	var total := enemies_in_night(n)
	var plan: Array = []
	var left := total
	for w in WAVES_PER_NIGHT:
		var size := left if w == WAVES_PER_NIGHT - 1 else int(round(total * WAVE_SHARES[w]))
		left -= size
		var crabs := int(round(size * crab_share(n)))
		var kinds: Array = []
		for i in size:
			kinds.append(EnemyTypes.Kind.BONE_CRAB if i < crabs else EnemyTypes.Kind.BLOATED_SAILOR)
		_shuffle(kinds)
		for k in kinds:
			plan.append({"kind": k, "wave": w + 1})
		if w == WAVES_PER_NIGHT - 1 and is_boss_night(n):
			plan.append({"kind": EnemyTypes.Kind.BLOATED_CAPTAIN, "wave": w + 1})
	return plan


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func start_night() -> void:
	if state != State.DUSK:
		return
	_queue = plan_night(night)
	night_total = _queue.size()
	shutters = Mods.shutters
	wave = 1
	_spawn_timer = 0.0
	state = State.NIGHT
	night_started.emit(night)


## Moves the night on by delta seconds (already scaled by game speed).
func tick(delta: float) -> void:
	if state != State.NIGHT:
		return
	_spawn_timer -= delta
	if not _queue.is_empty() and _spawn_timer <= 0.0:
		var next: Dictionary = _queue.pop_front()
		wave = next.wave
		spawn(next.kind)
		if not _queue.is_empty():
			_spawn_timer = WAVE_GAP if _queue[0].wave != next.wave else SPAWN_GAP
	for e in enemies():
		e.advance(delta)
	if state == State.NIGHT and _queue.is_empty() and enemies().is_empty():
		state = State.DUSK
		night_cleared.emit(night)
		night += 1
		wave = 0


func spawn(kind: int, at: Vector2i = Vector2i(-1, -1)) -> Enemy:
	var route: int = EnemyTypes.stats(kind).route
	if at.x < 0:
		var tiles := lanes.spawn_tiles(route)
		if night < IsleMap.SOUTH_WAKES:  # the south shore still sleeps
			var awake: Array[Vector2i] = []
			for c in tiles:
				if not IsleMap.SOUTH_SHORE.has_point(c):
					awake.append(c)
			tiles = awake
		at = tiles[rng.randi_range(0, tiles.size() - 1)]
	var e := Enemy.new()
	add_child(e)
	var boss_extra := 1.5 if kind == EnemyTypes.Kind.BLOATED_CAPTAIN and night >= 10 else 1.0
	e.setup(kind, at, lanes, fog, hp_multiplier(night) * boss_extra, rng)
	e.reached_goal.connect(_on_reached_goal)
	e.died.connect(_on_died)
	return e


## Debug zap until towers arrive: hurts the drowned within `radius` tiles of `at`.
func zap(at_tiles: Vector2, radius: float, damage: float) -> int:
	var n := 0
	for e in enemies():
		if e.gpos.distance_to(at_tiles) <= radius:
			e.hit(damage)
			n += 1
	return n


func _on_reached_goal(e: Enemy) -> void:
	escaped += 1
	if shutters > 0 and e.kind != EnemyTypes.Kind.BLOATED_CAPTAIN:
		shutters -= 1   # the shutters hold: no window lost
		e.queue_free()
		return
	cabin.snuff_nearest(e.tile)
	if e.kind == EnemyTypes.Kind.BLOATED_CAPTAIN:
		cabin.snuff_nearest(e.tile)  # the Captain puts out two windows
	e.queue_free()


func _on_died(e: Enemy) -> void:
	kills += 1
	enemy_died.emit(e.kind, e.gpos)
	e.queue_free()


func _on_all_out() -> void:
	if state == State.LOST:
		return
	state = State.LOST
	lost.emit(night)


## Tonight's drowned still to come or still on the isle.
func remaining() -> int:
	return _queue.size() + enemies().size()


## Nights 5 and 10 end with the Bloated Captain (doc: a mini-boss on night 5, the
## boss on night 10). On night 10 it comes with half as much HP again.
const BOSS_NIGHTS := [5, 10]

static func is_boss_night(n: int) -> bool:
	return n in BOSS_NIGHTS
