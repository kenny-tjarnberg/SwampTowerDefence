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
	# smoke test: the real scene runs for a few frames
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 30:
		return false
	_check(_scene.fog.total() > 0.0, "main scene: demo fog is on the map")
	_check(_scene.overlay.material != null, "main scene: fog overlay has its shader")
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
	_check(IsleMap.LAYOUT.size() == IsleMap.HEIGHT, "isle has 12 rows")
	var ok := true
	for row in IsleMap.LAYOUT:
		if row.length() != IsleMap.WIDTH:
			ok = false
	_check(ok, "every isle row is 16 tiles wide")
	var isle := IsleMap.new()
	_check(isle.cabin_centre().is_equal_approx(Vector2(8.0, 5.0)), "the cabin is in the middle of the isle")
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
