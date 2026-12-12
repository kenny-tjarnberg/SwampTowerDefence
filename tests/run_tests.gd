extends SceneTree
## Headless test runner. Run from the project folder:
##   Godot_v4.6.2-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
## Exits with code 0 when everything passes, 1 otherwise.

var _failed := 0
var _passed := 0
var _scene: Node
var _frames := 0


func _initialize() -> void:
	_test_clamp_and_levels()
	_test_spread_keeps_fog_and_evens_out()
	_test_thinning()
	_test_wind_moves_fog()
	_test_still_air_does_not_move_fog()
	_test_wind_blows_fog_off_the_edge()
	_test_diagonal_wind_keeps_fog_inside()
	_test_light_burns_a_hole()
	_test_brush()
	_test_isle_layout()
	_test_lanes_reach_the_cabin()
	_test_paths()
	_test_fog_cost()
	_test_bridges_land()
	_test_tide_loop()
	_test_south_shore()
	_test_water_props()
	_test_enemy_speeds()
	_test_cabin_lives()
	_test_night_plan()
	_test_enemy_reaches_cabin()
	_test_losing()
	_test_night_clears()
	_test_fog_confuses()
	_test_zap()
	_test_towers()
	_test_decor()
	_test_bellows_and_barricade()
	_test_charlie()
	_test_iso()
	# smoke test: the real scene runs for a few frames
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 30:
		return false
	_check(_scene.fog.total() > 0.0, "main scene: demo fog is on the map")
	_check(Enemy.facing_for(Vector2(1, 0)) == Enemy.Facing.SE and Enemy.facing_for(Vector2(0, 1)) == Enemy.Facing.SW
			and Enemy.facing_for(Vector2(-1, 0)) == Enemy.Facing.NW and Enemy.facing_for(Vector2(0, -1)) == Enemy.Facing.NE,
			"sailor: faces the way it walks on screen")
	_check(_scene.overlay.get_child_count() > IsleMap.WIDTH * IsleMap.HEIGHT, "main scene: the fog is made of the main game's fog pieces")
	# zoom keeps the spot under the mouse still, and stays within its limits
	var sp := Vector2(900, 200)
	var before: Vector2 = _scene._screen_to_world(sp)
	var z0: float = _scene.cam.zoom.x
	_scene.zoom_at(2.0, sp)
	_check(is_equal_approx(_scene.cam.zoom.x, z0 * 2.0) and _scene._screen_to_world(sp).distance_to(before) < 0.01,
			"zoom: the spot under the mouse stays put")
	for i in 20:
		_scene.zoom_at(2.0, sp)
	_check(_scene.cam.zoom.x == _scene.ZOOM_MAX, "zoom: stops at the closest zoom")
	_scene.pan_by(Vector2(99999, 99999))
	var b: Rect2 = _scene.isle.bounds_px()
	_check(_scene.cam.position == _scene.MAP_ORIGIN + b.end, "pan: the camera can't leave the isle")
	_check(_scene.hud.get_parent() == _scene.ui, "zoom: the text stays put on its own layer")
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
	return true


func _check(ok: bool, name: String) -> void:
	if ok:
		_passed += 1
		print("PASS  ", name)
	else:
		_failed += 1
		print("FAIL  ", name)


func _still(g: FogGrid) -> FogGrid:
	g.thin_rate = 0.0
	g.wind_strength = 0
	return g


func _centre_x(g: FogGrid) -> float:
	var s := 0.0
	for y in g.height:
		for x in g.width:
			s += g.get_fog(Vector2i(x, y)) * (x + 0.5)
	return s / maxf(g.total(), 0.0001)


func _test_clamp_and_levels() -> void:
	var g := FogGrid.new()
	g.add_fog(Vector2i(2, 2), 10.0)
	_check(is_equal_approx(g.get_fog(Vector2i(2, 2)), 3.0), "fog never goes above 3")
	g.add_fog(Vector2i(2, 2), -10.0)
	_check(g.get_fog(Vector2i(2, 2)) == 0.0, "fog never goes below 0")
	g.set_fog(Vector2i(0, 0), 0.49)
	g.set_fog(Vector2i(1, 0), 0.5)
	g.set_fog(Vector2i(2, 0), 2.49)
	g.set_fog(Vector2i(3, 0), 2.5)
	_check(g.level(Vector2i(0, 0)) == 0 and g.level(Vector2i(1, 0)) == 1
			and g.level(Vector2i(2, 0)) == 2 and g.level(Vector2i(3, 0)) == 3,
			"levels round: 0.49 clear, 0.5 haze, 2.49 fog, 2.5 thick")
	_check(g.get_fog(Vector2i(-1, 5)) == 0.0 and g.level(Vector2i(99, 0)) == 0,
			"outside the map reads as clear")


func _test_spread_keeps_fog_and_evens_out() -> void:
	var g := _still(FogGrid.new())
	g.set_fog(Vector2i(8, 6), 3.0)
	var before := g.total()
	for i in 20:
		g.step(0.1)
	_check(absf(g.total() - before) < 0.001, "spreading neither makes nor loses fog")
	_check(g.get_fog(Vector2i(8, 6)) < 3.0 and g.get_fog(Vector2i(9, 6)) > 0.0,
			"fog spreads from a thick tile to its neighbours")
	_check(is_equal_approx(g.get_fog(Vector2i(7, 6)), g.get_fog(Vector2i(9, 6))),
			"with no wind, fog spreads evenly both ways")


func _test_thinning() -> void:
	var g := FogGrid.new()
	g.wind_strength = 0
	g.fill(1.0)
	for i in 100:
		g.step(0.1)  # 10 seconds
	_check(absf(g.get_fog(Vector2i(5, 5)) - (1.0 - g.thin_rate * 10.0)) < 0.001,
			"fog thins slowly on its own")
	g.fill(0.05)
	for i in 100:
		g.step(0.1)
	_check(g.total() == 0.0, "thin fog thins all the way to clear")


func _test_wind_moves_fog() -> void:
	var g := FogGrid.new()
	g.thin_rate = 0.0
	g.wind_index = 2  # east
	g.wind_strength = 2
	g.set_fog(Vector2i(4, 6), 3.0)
	var x0 := _centre_x(g)
	for i in 50:
		g.step(0.1)
	_check(_centre_x(g) > x0 + 0.3, "an east wind carries fog east")
	var strong := FogGrid.new()
	strong.thin_rate = 0.0
	strong.wind_index = 2
	strong.wind_strength = 3
	strong.set_fog(Vector2i(4, 6), 3.0)
	for i in 50:
		strong.step(0.1)
	_check(_centre_x(strong) > _centre_x(g), "a stronger wind carries fog further")


func _test_still_air_does_not_move_fog() -> void:
	var g := _still(FogGrid.new())
	g.set_fog(Vector2i(8, 6), 3.0)
	var x0 := _centre_x(g)
	for i in 50:
		g.step(0.1)
	_check(absf(_centre_x(g) - x0) < 0.001, "with no wind, fog stays centred where it was")


func _test_wind_blows_fog_off_the_edge() -> void:
	var g := FogGrid.new()
	g.thin_rate = 0.0
	g.wind_index = 2
	g.wind_strength = 3
	g.set_fog(Vector2i(15, 6), 3.0)
	for i in 20:
		g.step(0.1)
	_check(g.total() < 3.0 - 0.1, "wind blows fog off the edge of the map")


func _test_diagonal_wind_keeps_fog_inside() -> void:
	var g := FogGrid.new()
	g.thin_rate = 0.0
	g.wind_index = 3  # south-east
	g.wind_strength = 3
	g.set_fog(Vector2i(4, 3), 3.0)
	var before := g.total()
	for i in 10:
		g.step(0.1)
	_check(absf(g.total() - before) < 0.001, "a diagonal wind moves fog without making more")
	_check(g.get_fog(Vector2i(5, 3)) > 0.0 and g.get_fog(Vector2i(4, 4)) > 0.0,
			"a south-east wind pushes fog both east and south")


func _test_light_burns_a_hole() -> void:
	var g := _still(FogGrid.new())
	g.spread_rate = 0.0
	g.fill(3.0)
	g.add_light(Vector2(8.5, 6.5), 1.0, 1.0)
	for i in 20:
		g.step(0.1)  # 2 seconds
	_check(g.get_fog(Vector2i(8, 6)) < 1.1, "a light burns the fog on its own tile")
	_check(g.get_fog(Vector2i(9, 6)) < 3.0, "a light thins the fog next to it")
	_check(g.get_fog(Vector2i(12, 6)) == 3.0, "a light leaves fog out of its reach alone")


func _test_brush() -> void:
	var g := FogGrid.new()
	g.paint(Vector2(5.5, 5.5), 1.5, 2.0)
	_check(is_equal_approx(g.get_fog(Vector2i(5, 5)), 2.0), "the brush gives the tile under it the full amount")
	_check(g.get_fog(Vector2i(6, 5)) > 0.0 and g.get_fog(Vector2i(6, 5)) < 2.0, "the brush fades towards its edge")
	_check(g.get_fog(Vector2i(10, 5)) == 0.0, "the brush leaves far tiles alone")
	g.paint(Vector2(5.5, 5.5), 0.0, -5.0)
	_check(g.get_fog(Vector2i(5, 5)) == 0.0, "the clear brush removes fog")


func _test_isle_layout() -> void:
	_check(IsleMap.LAYOUT.size() == IsleMap.HEIGHT, "isle has 24 rows")
	var ok := true
	for row in IsleMap.LAYOUT:
		if row.length() != IsleMap.WIDTH:
			ok = false
	_check(ok, "every isle row is 32 tiles wide")
	var isle := IsleMap.new()
	_check(isle.cabin_centre().is_equal_approx(Vector2(16.0, 11.0)), "the cabin stands on the main isle")
	isle.free()


## Breadth-first walk over tiles that pass `ok`, from the map edge, returns true if
## it reaches a tile next to the cabin.
func _reaches_cabin(isle: IsleMap, ok: Callable) -> bool:
	var seen := {}
	var queue: Array[Vector2i] = []
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if (x == 0 or y == 0 or x == IsleMap.WIDTH - 1 or y == IsleMap.HEIGHT - 1) and ok.call(c):
				queue.append(c)
				seen[c] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if isle.tile_at(n) == IsleMap.Tile.CABIN:
				return true
			if not seen.has(n) and n.x >= 0 and n.y >= 0 and n.x < IsleMap.WIDTH and n.y < IsleMap.HEIGHT and ok.call(n):
				seen[n] = true
				queue.append(n)
	return false


func _test_lanes_reach_the_cabin() -> void:
	var isle := IsleMap.new()
	var channel := func(c: Vector2i) -> bool:
		var t := isle.tile_at(c)
		return t == IsleMap.Tile.CHANNEL or t == IsleMap.Tile.DOCK or t == IsleMap.Tile.DRY
	var beach := func(c: Vector2i) -> bool:
		return isle.tile_at(c) != IsleMap.Tile.DEEP_WATER and isle.tile_at(c) != IsleMap.Tile.CHANNEL
	_check(_reaches_cabin(isle, channel), "the channel runs from the map edge to the dock and the cabin")
	_check(_reaches_cabin(isle, beach), "the beach lane runs from the map edge to the cabin")
	isle.free()


# --- milestone 2: lanes and enemies ---

func _world(seed_value: int = 7) -> Dictionary:
	var isle := IsleMap.new()
	var fog := FogGrid.new(IsleMap.WIDTH, IsleMap.HEIGHT)
	fog.thin_rate = 0.0
	fog.wind_strength = 0
	var lanes := LanePaths.new(isle, fog)
	var cabin := CabinLives.new(isle.cabin_tiles())
	var director := NightDirector.new()
	root.add_child(director)
	director.setup(lanes, fog, cabin, seed_value)
	return {"isle": isle, "fog": fog, "lanes": lanes, "cabin": cabin, "director": director}


func _free_world(w: Dictionary) -> void:
	w.director.free()
	w.isle.free()


## Runs the director for `seconds` in 0.05 s steps; `each` is called every step.
func _run(director: NightDirector, seconds: float, each: Callable = Callable()) -> void:
	var t := 0.0
	while t < seconds:
		director.tick(0.05)
		if each.is_valid():
			each.call()
		t += 0.05


func _test_water_props() -> void:
	# the drowned things stand in open water, clear of every isle (owner: "the house
	# thing is on the isle"); the roof is big, so it needs open water all round it
	var isle := IsleMap.new()
	var wet := ["village_roof", "village_chimney", "village_rowboat", "ferry_post_broken", "dead_snag", "cypress_knees"]
	var bad: Array[String] = []
	var in_water := false  # the list's water part starts at the first cottage roof
	for p in IsleDecor.STANDING:
		in_water = in_water or p[0] == "village_roof"
		if not in_water or not wet.has(p[0]):
			continue
		var reach := 1.6 if p[0] == "village_roof" else 0.0
		var at: Vector2 = p[1]
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var c := Vector2i(floor(at.x) + dx, floor(at.y) + dy)
				if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(at) <= reach + 0.71 and not isle.is_water(c) \
						and isle.tile_at(c) != IsleMap.Tile.BRIDGE and fog_in(c):
					bad.append("%s at %s" % [p[0], at])
	for b in bad:
		print("  on land: ", b)
	_check(bad.is_empty(), "the drowned cottage and the other water props stand clear of the isles")
	isle.free()


func fog_in(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < IsleMap.WIDTH and c.y < IsleMap.HEIGHT


func _test_south_shore() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var lanes: LanePaths = w.lanes
	var south := lanes.spawn_tiles(LanePaths.Route.WALK).filter(func(c: Vector2i) -> bool: return IsleMap.SOUTH_SHORE.has_point(c))
	_check(not south.is_empty(), "the south islet has a beach the drowned can land on")
	_check(lanes.path_to_goal(LanePaths.Route.WALK, south[0]).size() > 1, "and a way from it to the cabin")
	var early := 0
	var late := 0
	for i in 60:
		d.night = 1
		var e := d.spawn(EnemyTypes.Kind.BONE_CRAB)
		early += int(IsleMap.SOUTH_SHORE.has_point(e.tile))
		e.free()
		d.night = IsleMap.SOUTH_WAKES
		var e2 := d.spawn(EnemyTypes.Kind.BONE_CRAB)
		late += int(IsleMap.SOUTH_SHORE.has_point(e2.tile))
		e2.free()
	_check(early == 0 and late > 0, "the south shore sleeps until night %d, then the drowned come from it too" % IsleMap.SOUTH_WAKES)
	_free_world(w)


func _test_tide_loop() -> void:
	# Keeper's Marks: 1 a night survived, +3 for holding the whole Tide
	_check(Lore.pay(3, false).marks == 3 and Lore.pay(10, true).marks == 13, "a Tide pays 1 Mark a night, +3 for holding it")
	var lore := Lore.new()
	lore.marks = 3
	_check(lore.buy("spare_planks") and lore.marks == 1, "learning a Lore step costs its Marks")
	_check(not lore.buy("spare_planks") and not lore.buy("long_post"), "no step twice, none without the Marks")
	Mods.reset()
	lore.apply_bought()
	_check(Mods.start_planks == 4, "a learned step changes the next Tide")
	# relics: three different ones, none already owned, each changing the Tide
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var offer := Relics.offer(rng, ["cracked_lens"])
	_check(offer.size() == 3 and offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2]
			and not offer.has("cracked_lens"), "dawn offers 3 different relics you don't have")
	var w := _world()
	Mods.reset()
	Relics.apply("cracked_lens")
	_check(is_equal_approx(Mods.post_reach, 1.2), "the Cracked Lens adds 20% reach")
	Relics.apply("mud_pump")
	var crab := (w.director as NightDirector).spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(12, 9))
	_check(is_equal_approx(crab.current_speed(), 1.3 * 0.9), "the Mud Pump slows the drowned 10%")
	Mods.reset()
	_free_world(w)


func _test_bridges_land() -> void:
	# every bridge runs from shore to shore, and every dock touches land (owner: "the
	# dock on the sw side doesnt connect with the main isle")
	var isle := IsleMap.new()
	var solid := func(c: Vector2i) -> bool: return not isle.is_water(c)
	var ok := true
	var docks_ok := true
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if isle.tile_at(c) == IsleMap.Tile.BRIDGE:
				var along_x: bool = solid.call(c + Vector2i(1, 0)) and solid.call(c - Vector2i(1, 0))
				var along_y: bool = solid.call(c + Vector2i(0, 1)) and solid.call(c - Vector2i(0, 1))
				if not (along_x or along_y):
					ok = false
					print("  bridge at ", c, " does not reach land on both ends")
			elif isle.tile_at(c) == IsleMap.Tile.DOCK:
				var touches := false
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if isle.is_dry(c + d) or isle.tile_at(c + d) in [IsleMap.Tile.MUD, IsleMap.Tile.REEDS]:
						touches = true
				docks_ok = docks_ok and touches
	# the deck art hangs a little past its last tile, up the screen (towards -y for a deck
	# along x, -x for one along y): the far shore must be land there too, or the end
	# shows over water (owner: "the nw dock does not connect properly to the isle")
	var ends_ok := true
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if isle.tile_at(c) != IsleMap.Tile.BRIDGE:
				continue
			for step in [Vector2i(1, 0), Vector2i(0, 1)]:
				var far: Vector2i = c + step
				if isle.tile_at(far) == IsleMap.Tile.BRIDGE or isle.is_water(far) or not solid.call(c - step):
					continue
				var side: Vector2i = far + (Vector2i(0, -1) if step.x == 1 else Vector2i(-1, 0))
				if isle.is_water(side):
					ends_ok = false
					print("  bridge end at ", far, " has water at ", side)
	_check(ends_ok, "every bridge's far end lands on enough shore to hold its deck")
	_check(ok, "every bridge reaches land at both ends")
	_check(docks_ok, "every dock touches land")
	isle.free()


func _test_paths() -> void:
	var w := _world()
	var lanes: LanePaths = w.lanes
	var beach := lanes.spawn_tiles(LanePaths.Route.WALK)
	var channel := lanes.spawn_tiles(LanePaths.Route.SWIM)
	_check(beach.size() > 0 and channel.size() > 0, "the beach and the channel both have spawn points")
	var walk := lanes.path_to_goal(LanePaths.Route.WALK, beach[0])
	_check(walk.size() > 1 and w.isle.tile_at(walk[-1]) == IsleMap.Tile.CABIN, "walkers find a path from the beach to the cabin")
	var ok := true
	for c in walk:
		if w.isle.is_water(c):
			ok = false
	_check(ok, "walkers never path through water")
	var swim := lanes.path_to_goal(LanePaths.Route.SWIM, channel[0])
	_check(swim.size() > 1 and w.isle.tile_at(swim[-1]) == IsleMap.Tile.DOCK, "swimmers find a path up the channel to the dock")
	_free_world(w)


func _test_fog_cost() -> void:
	var w := _world()
	var c := Vector2i(12, 9)
	var before: int = w.lanes.path_to_goal(LanePaths.Route.WALK, Vector2i(9, 11)).size()
	w.fog.set_fog(c, 3.0)
	w.lanes.update_costs()
	var g: AStarGrid2D = w.lanes._grids[LanePaths.Route.WALK]
	_check(g.get_point_weight_scale(c) > g.get_point_weight_scale(Vector2i(13, 9)), "fog makes a tile cost more to path through")
	_check(before > 1, "a path exists before and after fogging a tile")
	_free_world(w)


func _test_enemy_speeds() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var sailor := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(12, 8))
	_check(is_equal_approx(sailor.current_speed(), 0.85), "a Bloated Sailor walks 0.85 tiles/s on clear dry ground")
	w.fog.set_fog(Vector2i(12, 8), 3.0)
	_check(is_equal_approx(sailor.current_speed(), 0.85 * 0.6), "Thick fog slows the drowned by 40%")
	w.fog.set_fog(Vector2i(12, 8), 2.0)
	_check(is_equal_approx(sailor.current_speed(), 0.85 * 0.75), "Fog slows the drowned by 25%")
	w.fog.set_fog(Vector2i(12, 8), 1.0)
	_check(is_equal_approx(sailor.current_speed(), 0.85 * 0.9), "Haze slows the drowned by 10%")
	var crab := d.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(10, 8))
	_check(is_equal_approx(crab.current_speed(), 1.3 * 0.75), "mud slows a Bone Crab by 25%")
	_check(is_equal_approx(sailor.max_hp, 60.0 * 1.15) and is_equal_approx(crab.max_hp, 25.0 * 1.15),
			"night 1 drowned have 15% more HP")
	_free_world(w)


func _test_cabin_lives() -> void:
	var cabin := CabinLives.new([Vector2i(7, 4), Vector2i(8, 4), Vector2i(7, 5), Vector2i(8, 5)])
	_check(cabin.lit_count() == 4, "the cabin starts with 4 lit windows")
	_check(cabin.snuff_nearest(Vector2i(9, 7)) == 3, "a drowned snuffs the window nearest to it")
	_check(cabin.snuff_nearest(Vector2i(9, 7)) != 3 and cabin.lit_count() == 2, "a snuffed window stays dark")


func _test_night_plan() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var plan := d.plan_night(1)
	_check(plan.size() == 12, "night 1 brings 8 + 4 = 12 drowned")
	_check(d.plan_night(4).size() == 24, "night 4 brings 8 + 16 = 24 drowned")
	var caps := func(p: Array) -> int: return p.filter(func(x: Dictionary) -> bool: return x.kind == EnemyTypes.Kind.BLOATED_CAPTAIN).size()
	_check(caps.call(d.plan_night(5)) == 1 and caps.call(d.plan_night(10)) == 1 and caps.call(d.plan_night(4)) == 0,
			"the Bloated Captain ends nights 5 and 10, and only those")
	_check(d.plan_night(5).back().kind == EnemyTypes.Kind.BLOATED_CAPTAIN, "the Captain comes last")
	var waves := {}
	var crabs := 0
	for p in plan:
		waves[p.wave] = waves.get(p.wave, 0) + 1
		if p.kind == EnemyTypes.Kind.BONE_CRAB:
			crabs += 1
	_check(waves.size() == 3 and waves[1] <= waves[2] and waves[2] <= waves[3], "a night has 3 waves, growing")
	_check(crabs > 0 and crabs < 9, "night 1 mixes Bone Crabs and Bloated Sailors")
	_free_world(w)


func _test_enemy_reaches_cabin() -> void:
	var w := _world()
	var d: NightDirector = w.director
	d.state = NightDirector.State.NIGHT
	d.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(9, 11))
	_run(d, 30.0)
	_check(d.escaped == 1 and w.cabin.lit_count() == 3, "a Bone Crab walks from the beach to the cabin and snuffs a window")
	_free_world(w)


func _test_losing() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var lost_night := [0]
	d.lost.connect(func(n: int) -> void: lost_night[0] = n)
	d.state = NightDirector.State.NIGHT
	for i in 4:
		d.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(9, 11))
	_run(d, 30.0)
	_check(w.cabin.lit_count() == 0 and d.state == NightDirector.State.LOST and lost_night[0] == 1,
			"when the last window goes dark the run is lost")
	d.reset_run()
	_check(w.cabin.lit_count() == 4 and d.state == NightDirector.State.DUSK and d.night == 1,
			"trying again relights the windows and starts over at night 1")
	_free_world(w)


func _test_night_clears() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var cleared := [0]
	d.night_cleared.connect(func(n: int) -> void: cleared[0] = n)
	d.start_night()
	_run(d, 120.0, func() -> void:
		for e in d.enemies():
			e.hit(1000.0))
	_check(cleared[0] == 1 and d.night == 2 and d.state == NightDirector.State.DUSK and d.kills == 12,
			"put down all 12 drowned and night 1 ends; dusk of night 2 begins")
	_free_world(w)


func _test_fog_confuses() -> void:
	var w := _world(3)
	var d: NightDirector = w.director
	d.state = NightDirector.State.NIGHT
	var clear_one := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(9, 11))
	_run(d, 8.0)
	_check(clear_one.wrong_turns == 0, "in clear air the drowned never take a wrong turn")
	clear_one.hit(1000.0)
	w.fog.fill(3.0)
	var lost_one := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(9, 11))
	d.state = NightDirector.State.NIGHT  # putting the first one down ended the night
	_run(d, 12.0)
	_check(lost_one.wrong_turns > 0, "in Thick fog the drowned wander off their path")
	_free_world(w)


func _test_zap() -> void:
	var w := _world()
	var d: NightDirector = w.director
	var e := d.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(9, 7))
	d.zap(Vector2(9.5, 7.5), 0.7, 10.0)
	_check(is_equal_approx(e.hp, 25.0 * 1.15 - 10.0), "the debug zap hurts the drowned under it")
	d.zap(Vector2(9.5, 7.5), 0.7, 100.0)
	_check(d.kills == 1, "the drowned die when their HP runs out")
	_free_world(w)


# --- the 2.5D isometric view ---

func _test_iso() -> void:
	var g := Vector2(3.25, 7.5)
	_check(Iso.to_grid(Iso.to_screen(g)).is_equal_approx(g), "isometric: grid -> screen -> grid comes back the same")
	_check(Iso.to_screen(Vector2(1, 0)) == Vector2(32, 16) and Iso.to_screen(Vector2(0, 1)) == Vector2(-32, 16),
			"isometric: 64x32 diamonds, grid x runs down-right and grid y down-left")
	var w := _world()
	var isle: IsleMap = w.isle
	var land := isle.grid_to_local(Vector2(12.5, 8.5))
	var water := isle.grid_to_local(Vector2(0.5, 0.5))
	_check(land == Iso.to_screen(Vector2(12.5, 8.5)) and water == Iso.to_screen(Vector2(0.5, 0.5)) + Vector2(0, Iso.WATER_DROP),
			"water is drawn 16 px below the land")
	var crab: Enemy = w.director.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(9, 11))
	_check(crab.position == isle.grid_to_local(crab.gpos), "the drowned are drawn where they stand on the grid")
	w.director.state = NightDirector.State.NIGHT
	_run(w.director, 1.0)
	_check(crab.position == isle.grid_to_local(crab.gpos) and crab.gpos != Vector2(9.5, 11.5),
			"a walking drowned's drawing follows it")
	_check(w.director.y_sort_enabled, "the drowned and the cabin sort by depth")
	var b := isle.bounds_px()
	_check(b.size == Vector2(1792, 912), "the map is 1792 x 912 px on screen")
	_free_world(w)


# --- milestone 3: towers and light ---

func _test_towers() -> void:
	var w := _world()
	var fog: FogGrid = w.fog
	var d: NightDirector = w.director
	var stock := Stock.new()
	var pulses := Node2D.new()
	root.add_child(pulses)
	var b := TowerBuilder.new(w.isle, fog, stock, d, pulses)
	var spot := Vector2i(19, 12)
	_check(b.why_not(Vector2i(0, 0)) != "", "no building on water")
	_check(b.why_not(Vector2i(10, 8)) != "", "no building on mud")
	fog.set_fog(spot, 1.0)
	_check(b.why_not(spot).begins_with("too foggy"), "no building in fog: only on lit ground")
	fog.set_fog(spot, 0.0)
	var t := b.build(spot)
	_check(t != null and stock.have.planks == 9 and stock.have.glow_dust == 3,
			"a Lantern Post costs 3 Planks and 1 Glow Dust")
	_check(b.why_not(spot) == "already taken", "one tower per tile")
	_check(t.get_parent() == d and d.y_sort_enabled, "towers sort by depth with the drowned")
	# the pulse hurts every drowned in reach at once, and nothing outside it
	var near := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(17, 12))
	var near2 := d.spawn(EnemyTypes.Kind.BONE_CRAB, Vector2i(19, 10))
	var far := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(12, 9))
	var all: Array[Enemy] = [near, near2, far]
	t.tick(0.01, all)
	_check(near.hp < near.max_hp and near2.hp < near2.max_hp and far.hp == far.max_hp,
			"a light pulse hits every drowned in reach, none beyond")
	_check(pulses.get_child_count() == 1 and pulses.get_child(0) is Sprite2D,
			"the pulse shows as the pulse art")
	var hp := near.hp
	t.tick(1.0, all)
	_check(near.hp == hp, "the lantern waits between pulses")
	t.tick(0.6, all)
	_check(near.hp < hp, "and pulses again after 1.5 s")
	# fog: shorter reach, and nothing hidden in Thick fog
	_check(is_equal_approx(t.reach(), 3.0), "Lantern Post reaches 3 tiles in clear air")
	fog.set_fog(spot, 1.0)
	_check(is_equal_approx(t.reach(), 2.4), "Haze cuts its reach by 20%")
	fog.set_fog(spot, 2.0)
	_check(is_equal_approx(t.reach(), 1.5), "Fog cuts its reach by half")
	fog.set_fog(spot, 0.0)
	fog.set_fog(Vector2i(17, 12), 3.0)
	_check(not t.can_hit(near), "its light can't reach into Thick fog")
	# its light burns the fog back around it
	fog.set_fog(spot, 2.0)
	var before := fog.get_fog(spot)
	fog.step(1.0)
	_check(fog.get_fog(spot) < before, "a Lantern Post burns back the fog on its tile")
	# upgrades cost Scrap and follow the tiers, forking at tier 3
	_check(b.why_not_upgrade(t) == "needs 2 Scrap", "upgrades need Scrap")
	stock.have.scrap = 12
	_check(b.upgrade(t) and t.stage == TowerTypes.Stage.T2 and stock.have.scrap == 10, "tier 2 costs 2 Scrap")
	_check(t.stats.damage > TowerTypes.LANTERN[TowerTypes.Stage.T1].damage, "tier 2 hits harder")
	_check(b.upgrade(t) and t.stage == TowerTypes.Stage.T3 and t.stats.range > 3.0, "tier 3 reaches further")
	_check(b.upgrade(t, true) and t.stage == TowerTypes.Stage.BURNER and stock.have.scrap == 0,
			"tier 3 forks: Shift+U makes a Burner Lantern for 6 Scrap")
	_check(fog.lights[-1].radius == 2.0, "the Burner burns the fog back further")
	_check(b.why_not_upgrade(t) == "fully upgraded", "nothing past tier 4")
	# dawn pays out
	var rng := RandomNumberGenerator.new()
	var scrap := stock.dawn(rng)
	_check(stock.have.planks == 15 and scrap >= 1 and scrap <= 4, "dawn pays 6 Planks and 1-4 Scrap")
	b.clear()
	pulses.free()
	_free_world(w)


func _test_decor() -> void:
	var w := _world()
	var isle: IsleMap = w.isle
	var lanes: LanePaths = w.lanes
	var on_lane := {}
	for route in [LanePaths.Route.WALK, LanePaths.Route.SWIM]:
		for s in lanes.spawn_tiles(route):
			for c in lanes.path_to_goal(route, s):
				on_lane[c] = true
	var ok := true
	var buildable := false
	for c in IsleDecor.taken_tiles():
		if on_lane.has(c):
			ok = false
		var t := isle.tile_at(c)
		if t == IsleMap.Tile.DRY or t == IsleMap.Tile.DOCK or t == IsleMap.Tile.BRIDGE \
				or t == IsleMap.Tile.CHANNEL or t == IsleMap.Tile.BEACH or t == IsleMap.Tile.CABIN:
			buildable = true
	_check(ok, "rotten trees and flooded things stay off the lanes")
	_check(not buildable, "and off the ground you build on, the beaches and the channel")
	_free_world(w)


func _test_bellows_and_barricade() -> void:
	var w := _world()
	var fog: FogGrid = w.fog
	var d: NightDirector = w.director
	var lanes: LanePaths = w.lanes
	var stock := Stock.new()
	stock.have.planks = 40
	var fx := Node2D.new()
	root.add_child(fx)
	var b := TowerBuilder.new(w.isle, fog, stock, d, fx, lanes)
	# Fog Bellows: beside a lane, 4 Planks, 1 Bog Gas a night, +2 fog on 6 lane tiles
	_check(b.why_not(Vector2i(4, 3), TowerTypes.Kind.FOG_BELLOWS) != "", "Fog Bellows must stand beside a lane")
	var bell_cell := Vector2i(27, 11)
	_check(b.why_not(bell_cell, TowerTypes.Kind.FOG_BELLOWS) == "", "Fog Bellows can stand beside the east lane")
	var bell: FogBellows = b.build(bell_cell, TowerTypes.Kind.FOG_BELLOWS)
	_check(stock.have.planks == 36 and bell.lane_tiles.size() == 6, "Fog Bellows costs 4 Planks and covers 6 lane tiles")
	_check(b.start_night() == 0 and bell.active and stock.have.bog_gas == 2, "each night it burns 1 Bog Gas")
	var before := 0.0
	for c in bell.lane_tiles:
		before += fog.get_fog(c)
	bell.puff()
	var after := 0.0
	for c in bell.lane_tiles:
		after += fog.get_fog(c)
	_check(is_equal_approx(after - before, 12.0), "a squeeze adds 2 fog levels on each of its 6 lane tiles")
	stock.have.bog_gas = 0
	_check(b.start_night() == 1 and not bell.active, "with no Bog Gas it sits idle that night")
	fog.fill(0.0)
	# Spike Barricade: on the lane, 200 HP, walkers stop and bash it
	_check(b.why_not(Vector2i(0, 0), TowerTypes.Kind.SPIKE_BARRICADE) != "", "no barricade on water")
	var bridge := Vector2i(13, 17)
	var bar: Barricade = b.build(bridge, TowerTypes.Kind.SPIKE_BARRICADE)
	_check(bar != null and lanes.blockers.has(bridge) and stock.have.planks == 32, "a barricade on the south bridge costs 4 Planks")
	d.state = NightDirector.State.NIGHT
	var s := d.spawn(EnemyTypes.Kind.BLOATED_SAILOR, Vector2i(13, 19))
	_run(d, 12.0)
	_check(s.current_tile() == Vector2i(13, 18) and s.bashing and bar.hp < 200.0,
			"a walker stops at the barricade and bashes it")
	_run(d, 20.0)
	_check(not lanes.blockers.has(bridge) and not is_instance_valid(bar) or bar.done,
			"the barricade breaks after enough bashing")
	_run(d, 3.0)
	_check(s.current_tile().y < 18, "then the walker goes on over the bridge")
	b.clear()
	fx.free()
	_free_world(w)


func _test_charlie() -> void:
	var w := _world()
	var isle: IsleMap = w.isle
	var fog: FogGrid = w.fog
	var layer := Node2D.new()
	root.add_child(layer)
	var ch := Charlie.new()
	layer.add_child(ch)
	ch.setup(isle, fog, Vector2(14.5, 12.5))
	_check(ch.light_index >= 0 and fog.lights[ch.light_index].pos == ch.gpos, "Charlie carries a lantern light")
	# walking: screen right is grid (+x, -y); he stays on land
	var start := ch.gpos
	for i in 10:
		ch.walk(Vector2.RIGHT, 0.05)
	var moved := ch.gpos - start
	_check(moved.x > 0.4 and moved.y < -0.4 and fog.lights[ch.light_index].pos == ch.gpos,
			"D walks Charlie right on screen, and his light goes with him")
	# the same speed on screen whichever way he walks (owner: up/down was faster)
	var px := {}
	for d in [Vector2.RIGHT, Vector2.UP]:
		ch.gpos = Vector2(14.5, 12.5)
		var a := Iso.to_screen(ch.gpos)
		ch.walk(d, 0.1)
		px[d] = Iso.to_screen(ch.gpos).distance_to(a)
	_check(absf(px[Vector2.RIGHT] - px[Vector2.UP]) < 0.5, "Charlie walks as fast up and down as left and right")
	ch.gpos = Vector2(14.5, 12.5)
	for i in 400:
		ch.walk(Vector2.UP, 0.05)
	_check(ch.can_stand(ch.gpos), "Charlie never walks into the water")
	# his lantern clears fog where he stands
	ch.gpos = Vector2(14.5, 12.5)
	ch.walk(Vector2.ZERO, 0.01)
	fog.fill(3.0)
	for i in 40:
		fog.step(0.1)
	_check(fog.get_fog(Vector2i(14, 12)) < 1.0, "his lantern burns the fog off around him")
	fog.fill(0.0)
	# a shove: thrown back away from the drowned, his lantern gutters, then comes back
	ch.gpos = Vector2(14.5, 12.5)
	ch.walk(Vector2.ZERO, 0.01)
	_check(ch.knock(Vector2(14.0, 12.5)), "a drowned can shove Charlie")
	_check(not ch.knock(Vector2(14.0, 12.5)), "but not twice in a row")
	for i in 10:
		ch.walk(Vector2.ZERO, 0.05)
	_check(ch.gpos.x > 15.0, "the shove throws him away from the drowned")
	_check(fog.lights[ch.light_index].rate < Charlie.LANTERN_RATE * 0.5, "his lantern gutters after a shove")
	for i in 100:
		ch.walk(Vector2.ZERO, 0.05)
	_check(is_equal_approx(fog.lights[ch.light_index].rate, Charlie.LANTERN_RATE), "and burns bright again a few seconds later")
	# supplies: wreckage washes up on shore tiles, he picks it up by walking over it
	var stock := Stock.new()
	var sup := Supplies.new(isle, layer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var made := sup.wash_up(rng)
	var totals := {"planks": 0, "glow_dust": 0, "bog_gas": 0, "scrap": 0}
	var on_shore := true
	for p in made:
		totals[p.kind] += p.amount
		var c := Vector2i(floor(p.gpos.x), floor(p.gpos.y))
		on_shore = on_shore and isle.shore_mask(c) != 0 and ch.can_stand(p.gpos)
	_check(totals.planks == 6 and totals.glow_dust == 2 and totals.bog_gas == 2 and totals.scrap >= 2,
			"dawn washes up 6 Planks, 2 Glow Dust, 2 Bog Gas and some Scrap")
	_check(on_shore, "wreckage lies on shore tiles Charlie can reach")
	_check(stock.have.planks == Stock.START.planks, "nothing lands in the stock by itself")
	var p0: Pickup = made[0]
	ch.picked_up.connect(func(p: Pickup) -> void: sup.take(p, stock))
	ch.gpos = p0.gpos + Vector2(2, 0)
	_check(ch.gather(sup.pickups) == 0, "too far away: nothing picked up")
	ch.gpos = p0.gpos + Vector2(0.3, 0)
	_check(ch.gather(sup.pickups) >= 1 and stock.have.planks == Stock.START.planks + 2,
			"walking over a pile of planks puts them in the stock")
	# drops from the drowned, moved onto land when they fall in the water
	var drops := 0
	for i in 200:
		if sup.drop_from(EnemyTypes.Kind.BLOATED_SAILOR, Vector2(15.5, 13.5), rng) != null:
			drops += 1
	_check(drops > 40 and drops < 120, "a put-down sailor drops Scrap now and then (%d of 200)" % drops)
	var wet := sup.nearest_land(Vector2(8.5, 12.5))
	_check(wet.x >= 0.0 and ch.can_stand(wet), "a drop in the water lands on the nearest shore")
	# mending a barricade
	var lanes: LanePaths = w.lanes
	stock.have.scrap = 1
	var b := TowerBuilder.new(isle, fog, stock, w.director, layer, lanes)
	var bar: Barricade = b.build(Vector2i(13, 17), TowerTypes.Kind.SPIKE_BARRICADE)
	bar.hit(150.0)
	ch.gpos = Vector2(13.5, 16.2)
	_check(ch.barricade_to_mend(b.towers) == bar, "Charlie can reach a damaged barricade next to him")
	bar.mend(Charlie.MEND_HP)
	_check(is_equal_approx(bar.hp, 110.0), "mending puts back 60 HP")
	b.clear()
	sup.clear()
	layer.free()
	_free_world(w)
