extends SceneTree
## Plays Tides by itself, headless, to check the pacing (owner: get rushed, kill a few,
## lose, grow stronger). A simple player: at each dusk it spends all its Glow Dust on
## towers (Crow Roosts, a Harpoon Stump for the Captain, Cauldrons) nearest the cabin, then upgrades them. Prints the night each Tide was
## lost on, the game time it took and the Marks it paid.
##   godot --headless --path . --script res://tests/balance_sim.gd -- [--lore=a,b] [--verbose]
## One Tide a run is the honest one: the towers of a Tide before are only freed at the
## end of a frame, which this loop never reaches.

const STEP := 0.1

var _scene: Node2D
var _spots: Array[Vector2i] = []


func _initialize() -> void:
	var tides := 1
	var bought: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tides="):
			tides = int(a.trim_prefix("--tides="))
		elif a.begins_with("--lore="):
			bought = Array(a.trim_prefix("--lore=").split(","))
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	_tides = tides
	_bought = bought


var _tides := 3
var _bought: Array = []
var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_scene._shot_path = "sim"   # never save
	_scene._shot_time = 1e9
	var tides := _tides
	var bought := _bought
	_scene.lore.bought = bought
	_scene.lore.marks = 0
	var isle: IsleMap = _scene.isle
	var c := isle.cabin_centre()
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var cell := Vector2i(x, y)
			if isle.tile_at(cell) == IsleMap.Tile.DRY:
				_spots.append(cell)
	_spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return Vector2(a).distance_to(c) < Vector2(b).distance_to(c))
	for t in tides:
		_scene.try_again()
		_scene.lose_screen.visible = false
		_play_tide(t)
	quit()
	return true


func _play_tide(n: int) -> void:
	var d: NightDirector = _scene.director
	var time := 0.0
	while true:
		_spend()
		if OS.get_cmdline_user_args().has("--verbose"):
			print("  night %d: %d towers, %d Glow Dust left, %d lit, hp x%.2f" % [d.night, _scene.builder.towers.size(), _scene.stock.dust, _scene.cabin.lit_count(), NightDirector.hp_multiplier(d.night)])
		d.start_night()
		while d.state == NightDirector.State.NIGHT:
			_tick()
			time += STEP
			if time > 3600.0:
				return
		if d.state == NightDirector.State.LOST or _scene.lose_screen._end.visible or d.night > Lore.TIDE_NIGHTS:
			break
		# dawn: take the first relic
		_scene.lose_screen.visible = false
		_scene._on_relic(Relics.offer(d.rng, _scene.relics)[0])
	print("Tide %d: lost on night %d after %.0f s of night, %d put down, Marks paid %d" % [
			n + 1, d.night, time, d.kills, _scene.lore.marks])


func _tick() -> void:
	_scene.fog.step(STEP)
	if _scene.director.state == NightDirector.State.NIGHT:
		_scene._feed_fog(STEP)
	_scene.lanes.update_costs()
	_scene.director.tick(STEP)
	_scene.builder.tick(STEP, _scene.director.enemies())


func _spend() -> void:
	var b: TowerBuilder = _scene.builder
	# a mix, in this order round the cabin: crows, sludge, crows, a harpoon
	var mix := [TowerTypes.Kind.CROW_ROOST, TowerTypes.Kind.WITCH_CAULDRON, TowerTypes.Kind.CROW_ROOST,
			TowerTypes.Kind.HARPOON_STUMP]
	for cell in _spots:
		var k: int = mix[b.towers.size() % mix.size()]
		if b.why_not(cell, k) == "":
			b.build(cell, k)
	for t in b.towers:
		if t is Tower and b.why_not_upgrade(t) == "":
			b.upgrade(t)
