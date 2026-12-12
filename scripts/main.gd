extends Node2D
## Prototype test bed: the Dock shore, the fog, and the drowned coming for the cabin.
##
## Controls (also listed on screen):
##   Enter        start the night (at dusk) / try again (after losing)
##   Left mouse   paint fog          Right mouse   clear fog
##   Shift+click  debug zap: hurt the drowned under the mouse (until towers exist)
##   Wheel, + / - zoom in and out    Middle drag or arrows   pan    Home   reset view
##   [ ]          brush size         W / Shift+W   turn the wind
##   S            wind strength      L             Keeper's Light on/off
##   Space        pause              N             one fog step while paused
##   T            speed x1 / x4      R             reset the fog
##   C            clear all fog      F             fill the map with thick fog
##   F3 or Tab    fog numbers and the lanes

const TICK := 0.1                 # the fog simulation runs 10 times a second
const BRUSH_RATE := 4.0           # fog levels per second under the brush
const MAP_ORIGIN := Vector2(800, 40)   # where grid (0, 0)'s top corner sits in the world
const KEEPER_LIGHT_RADIUS := 1.5
const KEEPER_LIGHT_RATE := 1.2
const ZAP_DAMAGE := 25.0
const ZAP_RADIUS := 0.7           # tiles
const ZOOM_MIN := 0.45
const ZOOM_MAX := 3.0
const ZOOM_STEP := 1.15           # per wheel notch or key press
const PAN_SPEED := 600.0          # screen px per second with the arrow keys
const HUD_W := 330.0              # the text panel on the right

var fog := FogGrid.new(IsleMap.WIDTH, IsleMap.HEIGHT)
var isle: IsleMap
var lanes: LanePaths
var cabin: CabinLives
var director: NightDirector
var overlay: FogOverlay
var debug_layer: Node2D
## The camera looks at the isle; text, the wind vane and the lose screen sit on
## `ui`, which the camera does not move or zoom.
var cam: Camera2D
var ui: CanvasLayer
var vane_layer: Node2D
var _home_zoom := 1.0
var _dragging := false
var hud: Label
var banner: Label
var title: Label
var lose_screen: CanvasLayer
var lose_text: Label
var block: CabinBlock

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

	cabin = CabinLives.new(isle.cabin_tiles())
	lanes = LanePaths.new(isle, fog)

	# the drowned are drawn under the fog: it is their cover
	director = NightDirector.new()
	director.position = MAP_ORIGIN
	add_child(director)
	director.setup(lanes, fog, cabin)
	director.lost.connect(_on_lost)
	block = CabinBlock.new()
	director.add_child(block)
	block.setup(cabin, isle.cabin_centre())

	overlay = FogOverlay.new()
	overlay.position = MAP_ORIGIN
	add_child(overlay)
	overlay.setup(fog, isle.bounds_px())
	overlay.modulate = Color(0.78, 0.84, 0.84)  # night fog, not daylight white

	debug_layer = Node2D.new()
	debug_layer.position = MAP_ORIGIN
	debug_layer.draw.connect(_draw_debug)
	add_child(debug_layer)

	cam = Camera2D.new()
	add_child(cam)
	cam.make_current()
	reset_view()
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	vane_layer = Node2D.new()
	vane_layer.position = get_viewport_rect().size - Vector2(HUD_W - 110, 76)
	vane_layer.draw.connect(_draw_vane)
	ui.add_child(vane_layer)

	title =_make_label(Vector2(24, 14), 24)
	title.text = "What the Bog Takes  ·  lanes and enemies"
	banner = _make_label(Vector2(24, 46), 16)
	banner.add_theme_color_override("font_color", Color("e0c48a"))
	hud = _make_label(Vector2(get_viewport_rect().size.x - HUD_W, 62), 15)
	var panel := StyleBoxFlat.new()  # keeps the text readable when the isle is zoomed under it
	panel.bg_color = Color(0.04, 0.07, 0.07, 0.72)
	panel.set_content_margin_all(10)
	panel.set_corner_radius_all(4)
	hud.add_theme_stylebox_override("normal", panel)
	_build_lose_screen()

	_keeper_light_index = fog.add_light(isle.cabin_centre(), KEEPER_LIGHT_RADIUS, KEEPER_LIGHT_RATE)
	reset_demo_fog()
	_read_cmdline()


func _make_label(pos: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color("c9cdb8"))
	ui.add_child(l)
	return l


func _build_lose_screen() -> void:
	lose_screen = CanvasLayer.new()
	lose_screen.layer = 10
	lose_screen.visible = false
	add_child(lose_screen)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.04, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	lose_screen.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	lose_screen.add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 18)
	centre.add_child(box)
	var head := Label.new()
	head.text = "The bog takes the isle"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 40)
	head.add_theme_color_override("font_color", Color("d9c7a0"))
	box.add_child(head)
	lose_text = Label.new()
	lose_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lose_text.add_theme_font_size_override("font_size", 18)
	lose_text.add_theme_color_override("font_color", Color("a9b09a"))
	box.add_child(lose_text)
	var again := Button.new()
	again.text = "Try again  (Enter)"
	again.add_theme_font_size_override("font_size", 20)
	again.custom_minimum_size = Vector2(240, 48)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(try_again)
	box.add_child(again)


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
	lanes.update_costs()


func try_again() -> void:
	director.reset_run()
	reset_demo_fog()
	lose_screen.visible = false
	isle.queue_redraw()
	block.queue_redraw()


func _on_lost(night: int) -> void:
	lose_text.text = "The last window went dark on night %d.\nDrowned put down: %d." % [night, director.kills]
	lose_screen.visible = true


func _process(delta: float) -> void:
	_handle_brush(delta)
	_pan_keys(delta)
	var running := not paused and director.state != NightDirector.State.LOST
	if running:
		_accum += delta * speed
		var steps := 0
		while _accum >= TICK and steps < 8:
			fog.step(TICK)
			_accum -= TICK
			steps += 1
		if steps > 0:
			overlay.refresh()
			lanes.update_costs()
		director.tick(delta * speed)
	_update_hud()
	debug_layer.queue_redraw()
	vane_layer.queue_redraw()
	if _shot_path != "":
		_shot_time -= delta
		if _shot_time <= 0.0:
			_save_shot()


func _handle_brush(delta: float) -> void:
	if Input.is_key_pressed(KEY_SHIFT) or lose_screen.visible:
		return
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
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_dragging = event.pressed
	if event is InputEventMouseMotion and _dragging:
		pan_by(-event.relative / cam.zoom.x)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(ZOOM_STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(1.0 / ZOOM_STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
			director.zap(_mouse_tiles(), ZAP_RADIUS, ZAP_DAMAGE)
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if director.state == NightDirector.State.LOST:
				try_again()
			else:
				director.start_night()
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
				lanes.update_costs()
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
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			zoom_at(ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_at(1.0 / ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_HOME, KEY_0:
			reset_view()


## The whole map in view, left of the text panel.
func reset_view() -> void:
	var vs := get_viewport_rect().size
	var b := isle.bounds_px()
	var room := Vector2(vs.x - HUD_W - 20, vs.y - 90)
	_home_zoom = minf(room.x / b.size.x, room.y / b.size.y)
	cam.zoom = Vector2(_home_zoom, _home_zoom)
	var spot := Vector2(10 + room.x / 2.0, 80 + room.y / 2.0)  # where the map's middle shows
	cam.position = MAP_ORIGIN + b.get_center() - (spot - vs / 2.0) / _home_zoom

## Zooms by `factor`, keeping the spot under `screen_pos` (viewport pixels) still.
func zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := _screen_to_world(screen_pos)
	var z := clampf(cam.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	cam.zoom = Vector2(z, z)
	pan_by(before - _screen_to_world(screen_pos))


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return cam.position + (screen_pos - get_viewport_rect().size / 2.0) / cam.zoom.x


## Moves the camera, keeping the isle's middle on screen.
func pan_by(world_delta: Vector2) -> void:
	var b := isle.bounds_px()
	var area := Rect2(MAP_ORIGIN + b.position, b.size)
	cam.position = (cam.position + world_delta).clamp(area.position, area.end)


func _pan_keys(delta: float) -> void:
	var v := Vector2(
			Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if v != Vector2.ZERO:
		pan_by(v * PAN_SPEED * delta / cam.zoom.x)


func _draw_debug() -> void:
	var font := ThemeDB.fallback_font
	if show_numbers:
		var level_colors := [Color(1, 1, 1, 0.0), Color("9fb7a0"), Color("d8d27a"), Color("e8836a")]
		for y in IsleMap.HEIGHT:
			for x in IsleMap.WIDTH:
				var c := Vector2i(x, y)
				var lv := fog.level(c)
				if lv > 0:
					var d := Iso.diamond(c)
					debug_layer.draw_polyline(d + PackedVector2Array([d[0]]), level_colors[lv], 1.0)
				var mid := Iso.to_screen(Vector2(c) + Vector2(0.5, 0.5))
				debug_layer.draw_string(font, mid + Vector2(-11, 5), "%.1f" % fog.get_fog(c),
						HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
		# the lanes: where walkers and swimmers would go from their spawn points right now
		for route in [LanePaths.Route.WALK, LanePaths.Route.SWIM]:
			var col := Color("e0c48a") if route == LanePaths.Route.WALK else Color("7fb8c4")
			for s in lanes.spawn_tiles(route):
				var path := lanes.path_to_goal(route, s)
				for i in range(1, path.size()):
					debug_layer.draw_line(isle.grid_to_local(Vector2(path[i - 1]) + Vector2(0.5, 0.5)),
							isle.grid_to_local(Vector2(path[i]) + Vector2(0.5, 0.5)), col, 2.0)
	# brush outline under the mouse, as a circle lying on the ground
	var mt := _mouse_tiles()
	if mt.x >= -1 and mt.y >= -1 and mt.x <= IsleMap.WIDTH + 1 and mt.y <= IsleMap.HEIGHT + 1:
		var col := Color(0.9, 0.9, 0.8, 0.5)
		if Input.is_key_pressed(KEY_SHIFT):
			debug_layer.draw_polyline(Iso.ellipse(mt, ZAP_RADIUS), Color(1.0, 0.8, 0.4, 0.8), 2.0)
		else:
			debug_layer.draw_polyline(Iso.ellipse(mt, brush_radius + 0.5, 48), col, 1.5)
		debug_layer.draw_circle(Iso.to_screen(mt), 2.0, col)


func _draw_vane() -> void:
	var font := ThemeDB.fallback_font
	# wind vane beside the map, drawn lying flat like the map so N/E match the isle
	var vane := Vector2.ZERO
	vane_layer.draw_polyline(_vane_points(vane, 1.6), Color("3d4a40"), 2.0)
	for i in 8:
		var d := Iso.to_screen(Vector2(FogGrid.WIND_DIRS[i]).normalized() * 2.15)
		vane_layer.draw_string(font, vane + d + Vector2(-8, 5), FogGrid.WIND_NAMES[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("6f7b6c"))
	if fog.wind_strength > 0:
		var wd := Iso.to_screen(Vector2(fog.wind_vector()).normalized())
		var n := wd.normalized()
		var tip := vane + wd * (0.5 + 0.3 * fog.wind_strength)
		vane_layer.draw_line(vane - wd * 0.6, tip, Color("d8d2a8"), 3.0)
		vane_layer.draw_line(tip, tip - n.rotated(0.5) * 10.0, Color("d8d2a8"), 3.0)
		vane_layer.draw_line(tip, tip - n.rotated(-0.5) * 10.0, Color("d8d2a8"), 3.0)
	else:
		vane_layer.draw_circle(vane, 4.0, Color("d8d2a8"))


func _vane_points(centre: Vector2, radius: float) -> PackedVector2Array:
	var pts := Iso.ellipse(Vector2.ZERO, radius, 40)
	for i in pts.size():
		pts[i] += centre
	return pts


func _update_hud() -> void:
	match director.state:
		NightDirector.State.DUSK:
			banner.text = "Night %d  ·  dusk  ·  press Enter to start the night" % director.night
		NightDirector.State.NIGHT:
			banner.text = "Night %d  ·  wave %d of %d  ·  %d drowned on the isle" % [
					director.night, director.wave, NightDirector.WAVES_PER_NIGHT, director.enemies().size()]
		NightDirector.State.LOST:
			banner.text = "Night %d  ·  the Keeper's Light is out" % director.night
	var counts := fog.level_counts()
	var mt := _mouse_tiles()
	var under := ""
	var mc := Vector2i(floor(mt.x), floor(mt.y))
	if fog.in_bounds(mc):
		var lv := fog.level(mc)
		under = "Under mouse: %.2f  (%s)" % [fog.get_fog(mc), FogGrid.LEVEL_NAMES[lv]]
	hud.text = "\n".join([
		"Windows lit  %d / %d" % [cabin.lit_count(), cabin.window_tiles.size()],
		"Drowned put down  %d   reached the cabin  %d" % [director.kills, director.escaped],
		"WIND  %s  strength %d" % [FogGrid.WIND_NAMES[fog.wind_index], fog.wind_strength],
		"Keeper's Light  %s     Sim %s x%d" % ["on" if keeper_light_on else "off",
				"PAUSED" if paused else "running", int(speed)],
		"Thick %d   Fog %d   Haze %d   Clear %d" % [counts[3], counts[2], counts[1], counts[0]],
		under,
		"",
		"Enter        start night / try again",
		"Left / Right mouse   paint / clear fog",
		"Shift+click  debug zap the drowned",
		"[ ]          brush size (%.1f)" % brush_radius,
		"Wheel  + -   zoom",
		"Middle drag or arrows   pan",
		"Home         reset the view",
		"W / Shift+W  turn wind    S  strength",
		"L            Keeper's Light",
		"Space / N    pause / step",
		"T            speed x1 / x4",
		"R  C  F      reset / clear / fill fog",
		"F3 or Tab    fog numbers and lanes",
	])


# --- screenshots for previews:
# godot --path . -- --shot=res://preview/x.png --shot-wait=3 [--numbers] [--night] [--speed=4] [--seed=1]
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
		elif a.begins_with("--seed="):
			director.rng.seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--speed="):
			speed = float(a.trim_prefix("--speed="))
		elif a.begins_with("--zoom="):
			zoom_at(float(a.trim_prefix("--zoom=")), get_viewport_rect().size / 2.0)
		elif a == "--night":
			director.start_night()


func _save_shot() -> void:
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path(_shot_path) if _shot_path.begins_with("res://") else _shot_path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("saved screenshot ", path)
	_shot_path = ""
	get_tree().quit()
