extends Node2D
## Milestone 1 test bed: the Dock shore, the fog simulation and a debug brush.
##
## Controls (also listed on screen):
##   Left mouse   paint fog          Right mouse   clear fog
##   Wheel / [ ]  brush size         W / Shift+W   turn the wind
##   S            wind strength      L             Keeper's Light on/off
##   Space        pause              N             one step while paused
##   T            speed x1 / x4      R             reset the demo fog
##   C            clear all fog      F             fill the map with thick fog
##   F3 or Tab    fog numbers per tile

const TICK := 0.1                 # the fog simulation runs 10 times a second
const BRUSH_RATE := 4.0           # fog levels per second under the brush
const MAP_ORIGIN := Vector2(24, 72)
const KEEPER_LIGHT_RADIUS := 1.5
const KEEPER_LIGHT_RATE := 1.2

var fog := FogGrid.new(IsleMap.WIDTH, IsleMap.HEIGHT)
var isle: IsleMap
var overlay: FogOverlay
var debug_layer: Node2D
var hud: Label
var title: Label

var paused := false
var speed := 1.0
var brush_radius := 1.5
var show_numbers := false
var keeper_light_on := true
var _accum := 0.0
var _keeper_light_index := -1
var _shot_path := ""
var _shot_time := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("0b1514"))
	isle = IsleMap.new()
	isle.position = MAP_ORIGIN
	add_child(isle)

	overlay = FogOverlay.new()
	overlay.position = MAP_ORIGIN
	add_child(overlay)
	overlay.setup(fog, IsleMap.TILE_PX)

	debug_layer = Node2D.new()
	debug_layer.position = MAP_ORIGIN
	debug_layer.draw.connect(_draw_debug)
	add_child(debug_layer)

	title = _make_label(Vector2(24, 18), 24)
	title.text = "What the Bog Takes  ·  milestone 1: the fog grid"
	hud = _make_label(Vector2(MAP_ORIGIN.x + isle.size_px().x + 28, 72), 15)

	_keeper_light_index = fog.add_light(isle.cabin_centre(), KEEPER_LIGHT_RADIUS, KEEPER_LIGHT_RATE)
	reset_demo_fog()
	_read_cmdline()


func _make_label(pos: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color("c9cdb8"))
	add_child(l)
	return l


## Tonight's starting fog: a thick bank over the western water and the channel,
## haze on the beach, the wind from the west pushing it at the cabin.
func reset_demo_fog() -> void:
	fog.fill(0.0)
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			var t := isle.tile_at(c)
			if x <= 3 and isle.is_water(c):
				fog.set_fog(c, 3.0)
			elif t == IsleMap.Tile.CHANNEL:
				fog.set_fog(c, 2.5)
			elif t == IsleMap.Tile.BEACH:
				fog.set_fog(c, 1.2)
			elif t == IsleMap.Tile.REEDS:
				fog.set_fog(c, 0.8)
	fog.wind_index = 2  # blowing east
	fog.wind_strength = 1
	overlay.refresh()


func _process(delta: float) -> void:
	_handle_brush(delta)
	if not paused:
		_accum += delta * speed
		var steps := 0
		while _accum >= TICK and steps < 8:
			fog.step(TICK)
			_accum -= TICK
			steps += 1
		if steps > 0:
			overlay.refresh()
	_update_hud()
	debug_layer.queue_redraw()
	if _shot_path != "":
		_shot_time -= delta
		if _shot_time <= 0.0:
			_save_shot()


func _handle_brush(delta: float) -> void:
	var paint := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var clear := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not (paint or clear):
		return
	var t := _mouse_tiles()
	if t.x < 0 or t.y < 0 or t.x > IsleMap.WIDTH or t.y > IsleMap.HEIGHT:
		return
	fog.paint(t, brush_radius, BRUSH_RATE * delta * (1.0 if paint else -1.0))
	overlay.refresh()


func _mouse_tiles() -> Vector2:
	return isle.local_to_tiles(get_global_mouse_position() - MAP_ORIGIN)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			brush_radius = minf(brush_radius + 0.5, 4.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			brush_radius = maxf(brush_radius - 0.5, 0.0)
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_BRACKETRIGHT:
			brush_radius = minf(brush_radius + 0.5, 4.0)
		KEY_BRACKETLEFT:
			brush_radius = maxf(brush_radius - 0.5, 0.0)
		KEY_W:
			fog.wind_index = posmod(fog.wind_index + (-1 if event.shift_pressed else 1), 8)
		KEY_S:
			fog.wind_strength = (fog.wind_strength + 1) % 4
		KEY_L:
			keeper_light_on = not keeper_light_on
			fog.lights[_keeper_light_index]["rate"] = KEEPER_LIGHT_RATE if keeper_light_on else 0.0
		KEY_SPACE:
			paused = not paused
		KEY_N:
			if paused:
				fog.step(TICK)
				overlay.refresh()
		KEY_T:
			speed = 4.0 if speed == 1.0 else 1.0
		KEY_R:
			reset_demo_fog()
		KEY_C:
			fog.fill(0.0)
			overlay.refresh()
		KEY_F:
			fog.fill(3.0)
			overlay.refresh()
		KEY_F3, KEY_TAB:
			show_numbers = not show_numbers


func _draw_debug() -> void:
	var font := ThemeDB.fallback_font
	var tp := IsleMap.TILE_PX
	if show_numbers:
		var level_colors := [Color(1, 1, 1, 0.0), Color("9fb7a0"), Color("d8d27a"), Color("e8836a")]
		for y in IsleMap.HEIGHT:
			for x in IsleMap.WIDTH:
				var c := Vector2i(x, y)
				var lv := fog.level(c)
				var r := Rect2(x * tp, y * tp, tp, tp)
				if lv > 0:
					debug_layer.draw_rect(r.grow(-1), level_colors[lv], false, 1.0)
				debug_layer.draw_string(font, r.position + Vector2(4, 28), "%.1f" % fog.get_fog(c),
						HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85))
	# brush outline under the mouse
	var mt := _mouse_tiles()
	if mt.x >= 0 and mt.y >= 0 and mt.x <= IsleMap.WIDTH and mt.y <= IsleMap.HEIGHT:
		var col := Color(0.9, 0.9, 0.8, 0.5)
		debug_layer.draw_arc(mt * tp, (brush_radius + 0.5) * tp, 0.0, TAU, 48, col, 1.5)
		debug_layer.draw_circle(mt * tp, 2.0, col)
	# wind vane beside the map
	var vane := Vector2(isle.size_px().x + 28 + 60, isle.size_px().y - 70)
	debug_layer.draw_arc(vane, 44.0, 0.0, TAU, 32, Color("3d4a40"), 2.0)
	for i in 8:
		var d := Vector2(FogGrid.WIND_DIRS[i]).normalized()
		debug_layer.draw_string(font, vane + d * 58.0 + Vector2(-8, 5), FogGrid.WIND_NAMES[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("6f7b6c"))
	if fog.wind_strength > 0:
		var wd := Vector2(fog.wind_vector()).normalized()
		var tip := vane + wd * (14.0 + 10.0 * fog.wind_strength)
		debug_layer.draw_line(vane - wd * 20.0, tip, Color("d8d2a8"), 3.0)
		debug_layer.draw_line(tip, tip - wd.rotated(0.5) * 10.0, Color("d8d2a8"), 3.0)
		debug_layer.draw_line(tip, tip - wd.rotated(-0.5) * 10.0, Color("d8d2a8"), 3.0)
	else:
		debug_layer.draw_circle(vane, 4.0, Color("d8d2a8"))


func _update_hud() -> void:
	var counts := fog.level_counts()
	var mt := _mouse_tiles()
	var under := ""
	var mc := Vector2i(floor(mt.x), floor(mt.y))
	if fog.in_bounds(mc):
		var lv := fog.level(mc)
		under = "Under mouse: %.2f  (%s)" % [fog.get_fog(mc), FogGrid.LEVEL_NAMES[lv]]
	hud.text = "\n".join([
		"WIND  %s  strength %d" % [FogGrid.WIND_NAMES[fog.wind_index], fog.wind_strength],
		"Keeper's Light  %s" % ("on" if keeper_light_on else "off"),
		"Sim  %s  x%d" % ["PAUSED" if paused else "running", int(speed)],
		"",
		"Thick %d   Fog %d   Haze %d   Clear %d" % [counts[3], counts[2], counts[1], counts[0]],
		under,
		"",
		"Left mouse   paint fog",
		"Right mouse  clear fog",
		"Wheel  [ ]   brush size (%.1f)" % brush_radius,
		"W / Shift+W  turn wind",
		"S            wind strength",
		"L            Keeper's Light",
		"Space / N    pause / step",
		"T            speed x1 / x4",
		"R  C  F      reset / clear / fill",
		"F3 or Tab    fog numbers",
	])


# --- screenshots for previews: godot --path . -- --shot=res://preview/x.png --shot-wait=3 [--numbers]
func _read_cmdline() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.trim_prefix("--shot=")
			if _shot_time <= 0.0:
				_shot_time = 3.0
		elif a.begins_with("--shot-wait="):
			_shot_time = float(a.trim_prefix("--shot-wait="))
		elif a == "--numbers":
			show_numbers = true
		elif a.begins_with("--wind="):
			fog.wind_strength = int(a.trim_prefix("--wind="))


func _save_shot() -> void:
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(_shot_path) if _shot_path.begins_with("res://") else _shot_path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("saved screenshot ", path)
	get_tree().quit()
