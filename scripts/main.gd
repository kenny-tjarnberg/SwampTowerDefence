extends Node2D
## What the Bog Takes: the drowned come for the cabin each night; light holds them off.
##
## Owner: "easy and to the point". One currency (Glow Dust: kills and dawn pay it),
## build by clicking a tile, the fog rolls in on its own at night, and every Tide pays
## Keeper's Marks for the Lore tree, so the next Tide starts stronger.
##
## Keys: Enter start / new Tide · Space pause · T speed · 1 2 3 build · U / Shift+U upgrade
##       Esc or right click cancel · H guide · G fog under the mouse · wheel zoom ·
##       right drag or arrows pan · Home reset view · F3 fog numbers · Shift+click debug zap

const TICK := 0.1                 # the fog simulation runs 10 times a second
const MAP_ORIGIN := Vector2(800, 40)   # where grid (0, 0)'s top corner sits in the world
const KEEPER_LIGHT_RADIUS := 1.5
const KEEPER_LIGHT_RATE := 1.2
## Fog levels a second that roll in on each source tile at night, and how much more
## each night brings (picks).
const FOG_FEED := 0.5
const FOG_FEED_PER_NIGHT := 0.1
const ZAP_DAMAGE := 25.0
const ZAP_RADIUS := 0.7           # tiles
const ZOOM_MIN := 0.45   ## a floor only: min_zoom() stops sooner, once every isle fits
const ZOOM_MAX := 3.0
const ZOOM_STEP := 1.15           # per wheel notch or key press
const PAN_SPEED := 600.0          # screen px per second with the arrow keys
const TOP_ROOM := 100.0           # screen px the top panel covers
const BOTTOM_ROOM := 90.0         # and the build bar
## The range ring art (art/fx/range_ring.png) is a ring RING_PX wide.
const RING_PX := 232.0
const DRAG_CLICK_PX := 6.0        # a right press that moves less than this is a click

var fog := FogGrid.new(IsleMap.WIDTH, IsleMap.HEIGHT)
var isle: IsleMap
var lanes: LanePaths
var cabin: CabinLives
var director: NightDirector
var overlay: FogOverlay
var debug_layer: Node2D
var cam: Camera2D
var ui: CanvasLayer
var hud: Hud
var guide_panel: PanelContainer
var fog_tip: Label
var fog_view := false
var lose_screen: RunScreens   ## the dawn, end-of-Tide and Lore screens (name kept: it pauses play)
var lore := Lore.new()
var relics: Array[String] = []   ## picked this Tide
var run_marks := 0               ## Marks the drowned put down this Tide have paid
var block: CabinBlock
var stock := Stock.new()
var builder: TowerBuilder
var life: SwampLife
## Above the fog: the towers' light pulses, the build ghost and the range ring (all art).
var pulse_layer: Node2D
var ghost: Sprite2D
var range_ring: Sprite2D
var building := false
var build_kind := TowerTypes.Kind.LANTERN_POST
var selected: Node2D
var _fog_sources: Array[Vector2i] = []
var _home_zoom := 1.0
var _dragging := false
var _drag_moved := 0.0

var paused := false
var speed := 1.0
var show_numbers := false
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
	var flat_decor := Node2D.new()  # lily pads and scum, under everything that stands
	flat_decor.position = MAP_ORIGIN
	add_child(flat_decor)
	move_child(flat_decor, director.get_index())
	IsleDecor.build(isle, director, flat_decor)
	life = SwampLife.new()  # frogs, ripples, fish, drift and fireflies from the main game
	life.position = MAP_ORIGIN
	add_child(life)
	move_child(life, director.get_index())
	block = CabinBlock.new()
	director.add_child(block)
	block.setup(cabin, isle.cabin_centre())

	overlay = FogOverlay.new()
	overlay.position = MAP_ORIGIN
	add_child(overlay)
	overlay.setup(fog, isle.bounds_px(), isle)
	overlay.modulate = Color(1.34, 1.31, 1.24)  # pale night fog: (0.78, 0.84, 0.84) after the night tint

	# night over the whole world, the main game's way: one CanvasModulate, so lanterns can
	# light it back up (the HUD sits on its own layer, untouched)
	var night := CanvasModulate.new()
	night.color = IsleMap.NIGHT
	add_child(night)
	var sky := Node2D.new()  # what flies over the fog (the heron)
	sky.position = MAP_ORIGIN
	add_child(sky)
	life.setup(isle, fog, _walkers, sky)
	pulse_layer = Node2D.new()
	pulse_layer.position = MAP_ORIGIN
	# the light pulses, ghost and range ring keep their full brightness through the night
	pulse_layer.modulate = Color(1.0 / IsleMap.NIGHT.r, 1.0 / IsleMap.NIGHT.g, 1.0 / IsleMap.NIGHT.b)
	add_child(pulse_layer)
	builder = TowerBuilder.new(isle, fog, stock, director, pulse_layer, lanes)
	director.night_cleared.connect(_on_dawn)
	director.night_started.connect(_on_night_started)
	director.enemy_died.connect(_on_kill)
	ghost = Sprite2D.new()
	ghost.centered = false
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ghost.visible = false
	pulse_layer.add_child(ghost)
	_set_build_kind(TowerTypes.Kind.LANTERN_POST)
	range_ring = Sprite2D.new()  # art/fx/range_ring.png
	range_ring.texture = preload("res://art/fx/range_ring.png")
	range_ring.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	range_ring.modulate = Color(1, 1, 1, 0.6)
	range_ring.visible = false
	pulse_layer.add_child(range_ring)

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
	_build_hud()
	lose_screen = RunScreens.new(lore)
	add_child(lose_screen)
	lose_screen.relic_chosen.connect(_on_relic)
	lose_screen.new_tide.connect(try_again)
	lore.load_save()
	_start_tide_mods()

	_find_fog_sources()
	_add_keeper_light()
	fog.wind_index = 2  # blowing east, off the open water onto the isles
	fog.wind_strength = 1
	_clear_fog()
	_read_cmdline()
	_open_big_window()
	if _shot_path == "":
		_offer_boon.call_deferred()


# --- the fog: it rolls in off the water at night, and dawn burns it away ---

## Where the fog comes from: the open water along the west and north edges, upwind.
func _find_fog_sources() -> void:
	_fog_sources.clear()
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if isle.is_water(c) and (x <= 1 or y <= 0):
				_fog_sources.append(c)


func _feed_fog(dt: float) -> void:
	var amount := (FOG_FEED + FOG_FEED_PER_NIGHT * (director.night - 1)) * Mods.fog_feed * dt
	for c in _fog_sources:
		fog.add_fog(c, amount)


## Tonight's first fog: a bank over the western water and the channel.
func _seed_night_fog() -> void:
	for y in IsleMap.HEIGHT:
		for x in IsleMap.WIDTH:
			var c := Vector2i(x, y)
			if x <= 3 and isle.is_water(c):
				fog.set_fog(c, 3.0)
			elif isle.tile_at(c) == IsleMap.Tile.CHANNEL:
				fog.set_fog(c, 2.0)
	overlay.refresh()
	lanes.update_costs()


func _clear_fog() -> void:
	fog.fill(0.0)
	overlay.refresh()
	lanes.update_costs()


func try_again() -> void:
	director.reset_run()
	builder.clear()
	selected = null
	hud.close_menu()
	_start_tide_mods()
	fog.lights.clear()
	_add_keeper_light()
	_clear_fog()
	lose_screen.visible = false
	isle.queue_redraw()
	block.update_lights()
	_offer_boon()


func _add_keeper_light() -> void:
	_keeper_light_index = fog.add_light(isle.cabin_centre(), KEEPER_LIGHT_RADIUS,
			KEEPER_LIGHT_RATE * Mods.keeper_light)


func _on_night_started(_night: int) -> void:
	builder.start_night()
	hud.close_menu()
	building = false
	_seed_night_fog()


func _on_kill(kind: int, _at: Vector2) -> void:
	stock.kill(kind, director.rng)
	run_marks += int(Lore.KILL_MARKS.get(kind, 1))


func _on_dawn(night: int) -> void:
	_clear_fog()
	if night >= Lore.TIDE_NIGHTS:
		_end_tide(true, night)
		return
	var got := stock.dawn()
	_spare_wick()
	_say("Dawn %d: the fog burns off. +%d Glow Dust" % [night + 1, got])
	if night + 1 == IsleMap.SOUTH_WAKES:
		_say("Dawn %d: the south shore stirs. Tonight the drowned come from there too." % (night + 1))
	lose_screen.show_dawn(night, Lore.TIDE_NIGHTS, Relics.offer(director.rng, relics), relics)


func _on_lost(night: int) -> void:
	_end_tide(false, night)


func _say(text: String) -> void:
	hud.say(text)


# --- building and picking ---

func _mouse_cell() -> Vector2i:
	var t := _mouse_tiles()
	return Vector2i(floor(t.x), floor(t.y))


func _mouse_tiles() -> Vector2:
	return isle.local_to_tiles(get_global_mouse_position() - MAP_ORIGIN)


## The build ghost under the mouse (dimmed red where it can't go) and the chosen
## tower's reach, both from the art.
func _update_build_view() -> void:
	var cell := _mouse_cell()
	ghost.visible = building and fog.in_bounds(cell)
	if ghost.visible:
		ghost.position = isle.grid_to_local(Vector2(cell) + Vector2(0.5, 0.5))
		ghost.modulate = Color(1, 1, 1, 0.7) if builder.why_not(cell, build_kind) == "" \
				else Color(1, 0.4, 0.35, 0.5)
	var shown: Tower = selected as Tower if selected != null and is_instance_valid(selected) else null
	var ghost_ring := ghost.visible and build_kind == TowerTypes.Kind.LANTERN_POST
	if building:
		shown = null
	if ghost_ring:
		range_ring.position = ghost.position
		_size_ring(TowerTypes.LANTERN[TowerTypes.Stage.T1].range * Mods.post_reach * TowerTypes.FOG_RANGE[fog.level(cell)])
	range_ring.visible = ghost_ring or shown != null
	if shown != null:
		range_ring.position = shown.position
		_size_ring(shown.reach())


func _size_ring(reach_tiles: float) -> void:
	var s := reach_tiles * sqrt(2.0) * Iso.TILE_W / RING_PX
	range_ring.scale = Vector2(s, s)


## A left click on the map: place the tower being built, or open the tile's menu.
func _click(cell: Vector2i) -> void:
	if building:
		_build_at(cell, build_kind)
		return
	var t := builder.tower_at(cell)
	if t != null:
		selected = t
		_open_tower_menu()
		return
	selected = null
	if not fog.in_bounds(cell) or isle.is_water(cell):
		hud.close_menu()
		return
	var whys := {}
	for kind in [TowerTypes.Kind.LANTERN_POST, TowerTypes.Kind.FOG_BELLOWS, TowerTypes.Kind.SPIKE_BARRICADE]:
		whys[kind] = builder.why_not(cell, kind)
	hud.open_build(get_viewport().get_mouse_position(), cell, whys)


func _build_at(cell: Vector2i, kind: int) -> void:
	var why := builder.why_not(cell, kind)
	if why != "":
		_say("Can't build there: " + why)
		return
	var t := builder.build(cell, kind)
	if t is FogBellows:
		t.active = director.state == NightDirector.State.NIGHT
	if t is Tower:
		selected = t


func _open_tower_menu() -> void:
	hud.open_tower(get_viewport().get_mouse_position(), selected,
			builder.why_not_upgrade(selected, false), builder.why_not_upgrade(selected, true))


## Which tower 1 / 2 / 3 and the build bar build; the ghost shows its art.
func _set_build_kind(kind: int) -> void:
	build_kind = kind as TowerTypes.Kind
	ghost.hframes = 1
	ghost.frame = 0
	match kind:
		TowerTypes.Kind.LANTERN_POST:
			ghost.texture = preload("res://art/towers/lantern_post_1.png")
			ghost.scale = Vector2.ONE * TowerTypes.LANTERN[TowerTypes.Stage.T1].height / 100.0  # art is 100 px tall
			ghost.offset = Vector2(-ghost.texture.get_width() / 2.0, -ghost.texture.get_height() + Tower.FOOT_TO_CENTRE)
		TowerTypes.Kind.FOG_BELLOWS:
			ghost.texture = FogBellows.ART
			ghost.hframes = FogBellows.FRAMES
			ghost.scale = Vector2.ONE * FogBellows.SCALE
			ghost.offset = Vector2(-FogBellows.FRAME.x / 2.0, -FogBellows.FOOT_ROW)
		TowerTypes.Kind.SPIKE_BARRICADE:
			ghost.texture = Barricade.ART
			ghost.hframes = 2
			ghost.scale = Vector2.ONE * Barricade.SCALE
			ghost.offset = Vector2(-Barricade.FRAME.x / 2.0, -Barricade.FOOT_ROW)


func _toggle_build(kind: int) -> void:
	building = not (building and kind == build_kind)
	_set_build_kind(kind)
	hud.close_menu()
	if building:
		selected = null


func _upgrade(alt: bool) -> void:
	var t: Node2D = selected if selected != null and is_instance_valid(selected) else builder.tower_at(_mouse_cell())
	if t == null:
		_say("Click a Lantern Post first")
		return
	var why := builder.why_not_upgrade(t, alt)
	if why != "":
		_say("Can't upgrade: " + why)
		return
	builder.upgrade(t, alt)
	selected = t
	_say("Upgraded to " + TowerTypes.STAGE_NAMES[t.stage])


func _cancel() -> void:
	building = false
	selected = null
	hud.close_menu()


# --- the frame ---

func _process(delta: float) -> void:
	_pan_keys(delta)
	var running := not paused and director.state != NightDirector.State.LOST and not lose_screen.visible
	if running:
		_accum += delta * speed
		var steps := 0
		while _accum >= TICK and steps < 8:
			if director.state == NightDirector.State.NIGHT:
				_feed_fog(TICK)
			fog.step(TICK)
			_accum -= TICK
			steps += 1
		if steps > 0:
			overlay.refresh()
			lanes.update_costs()
		director.tick(delta * speed)
		builder.tick(delta * speed, director.enemies())
	_update_build_view()
	debug_layer.queue_redraw()
	_update_hud()
	if _shot_path != "":
		_shot_time -= delta
		if _shot_time <= 0.0:
			_save_shot()


func _update_hud() -> void:
	var done := director.night_total - director.remaining() if director.state == NightDirector.State.NIGHT else 0
	hud.show_top(cabin.lit_count(), stock.dust, run_marks, director.state, director.night, done,
			director.night_total, paused, speed > 1.0)
	hud.show_track(director.night, director.state)
	hud.show_building(building, build_kind, stock.dust)
	var boss_hp := -1.0
	for e in director.enemies():
		if e.kind == EnemyTypes.Kind.BLOATED_CAPTAIN and not e.done:
			boss_hp = e.hp / e.max_hp
	hud.show_boss(boss_hp >= 0.0, boss_hp)
	# the fog readout under the mouse (G)
	var mc := _mouse_cell()
	fog_tip.visible = fog_view and fog.in_bounds(mc) and not guide_panel.visible
	if fog_tip.visible:
		fog_tip.text = Guide.fog_line(fog.level(mc))
		fog_tip.position = get_viewport().get_mouse_position() + Vector2(18, 14)
		fog_tip.size = Vector2(300, 0)


func _unhandled_input(event: InputEvent) -> void:
	# hold the right (or middle) button and drag to pan; a right click that barely moves
	# cancels building / the menu instead.
	if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_MIDDLE
			or event.button_index == MOUSE_BUTTON_RIGHT):
		if event.pressed:
			_dragging = true
			_drag_moved = 0.0
		else:
			_dragging = false
			if event.button_index == MOUSE_BUTTON_RIGHT and _drag_moved < DRAG_CLICK_PX:
				_cancel()
		return
	if event is InputEventMouseMotion and _dragging:
		_drag_moved += event.relative.length()
		pan_by(-event.relative / cam.zoom.x)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_at(ZOOM_STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_at(1.0 / ZOOM_STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
			director.zap(_mouse_tiles(), ZAP_RADIUS, ZAP_DAMAGE)
		elif event.button_index == MOUSE_BUTTON_LEFT and not lose_screen.visible:
			_click(_mouse_cell())
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_start_or_retry()
		KEY_G:
			fog_view = not fog_view
			hud.set_fog_view(fog_view)
		KEY_H:
			_show_guide(not guide_panel.visible)
		KEY_1:
			_toggle_build(TowerTypes.Kind.LANTERN_POST)
		KEY_2:
			_toggle_build(TowerTypes.Kind.FOG_BELLOWS)
		KEY_3:
			_toggle_build(TowerTypes.Kind.SPIKE_BARRICADE)
		KEY_ESCAPE:
			_cancel()
		KEY_U:
			_upgrade(event.shift_pressed)
		KEY_SPACE:
			paused = not paused
		KEY_T:
			speed = 4.0 if speed == 1.0 else 1.0
		KEY_F3, KEY_TAB:
			show_numbers = not show_numbers
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			zoom_at(ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_at(1.0 / ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_HOME, KEY_0:
			reset_view()


func _start_or_retry() -> void:
	if lose_screen.showing_dawn():
		return  # pick a relic first
	if director.state == NightDirector.State.LOST:
		try_again()
	elif director.state == NightDirector.State.DUSK:
		director.start_night()


# --- the camera ---

## How much closer than "whole map" the game starts (owner: "its to far out now").
const START_CLOSER := 1.7

## The starting view: zoomed in on the cabin's isle (Home comes back here).
func reset_view() -> void:
	var vs := get_viewport_rect().size
	var b := isle.bounds_px()
	var room := Vector2(vs.x - 20, vs.y - TOP_ROOM - BOTTOM_ROOM)
	_home_zoom = minf(room.x / b.size.x, room.y / b.size.y) * START_CLOSER
	cam.zoom = Vector2(_home_zoom, _home_zoom)
	var spot := Vector2(vs.x / 2.0, TOP_ROOM + room.y / 2.0)  # where the cabin shows
	var cabin_px := isle.grid_to_local(isle.cabin_centre())
	cam.position = MAP_ORIGIN + cabin_px - (spot - vs / 2.0) / _home_zoom


## Zooms by `factor`, keeping the spot under `screen_pos` (viewport pixels) still.
func zoom_at(factor: float, screen_pos: Vector2) -> void:
	var before := _screen_to_world(screen_pos)
	var z := clampf(cam.zoom.x * factor, min_zoom(), ZOOM_MAX)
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


var _land_px := Rect2()

## The furthest zoom-out: just enough to see every isle between the HUD's top and
## bottom (owner: "we dont need the maxed zoomed out level, just enough to see all the isles").
func min_zoom() -> float:
	if _land_px.size == Vector2.ZERO:
		for y in IsleMap.HEIGHT:
			for x in IsleMap.WIDTH:
				var c := Vector2i(x, y)
				if isle.is_water(c):
					continue
				for p in Iso.diamond(c, 0.0):
					var r := Rect2(p, Vector2.ZERO)
					_land_px = r if _land_px.size == Vector2.ZERO and _land_px.position == Vector2.ZERO else _land_px.merge(r)
		_land_px = _land_px.grow(40.0)  # the banks under the shore, and a little water
	var vs := get_viewport_rect().size
	var room := Vector2(vs.x, vs.y - TOP_ROOM - BOTTOM_ROOM)
	return maxf(ZOOM_MIN, minf(room.x / _land_px.size.x, room.y / _land_px.size.y))


func _draw_debug() -> void:
	if not show_numbers:
		return
	var font := ThemeDB.fallback_font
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


# --- the HUD ---

func _build_hud() -> void:
	hud = Hud.new(Lore.TIDE_NIGHTS)
	ui.add_child(hud)
	hud.start_pressed.connect(_start_or_retry)
	hud.pause_toggled.connect(func(on: bool) -> void: paused = on)
	hud.speed_toggled.connect(func(fast: bool) -> void: speed = 4.0 if fast else 1.0)
	hud.guide_toggled.connect(_show_guide)
	hud.fog_view_toggled.connect(func(on: bool) -> void: fog_view = on)
	hud.build_pressed.connect(_toggle_build)
	hud.menu_build.connect(_build_at)
	hud.menu_upgrade.connect(_upgrade)
	guide_panel = PanelContainer.new()
	guide_panel.add_theme_stylebox_override("panel", UiKit.box("menu_panel", 12, Color(0.04, 0.07, 0.07, 0.95), UiKit.EDGE, 6, 18.0))
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.text = Guide.panel_text() + "\n\n[i]H or the ? button closes this.[/i]"
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_font_size_override("bold_font_size", 16)
	text.add_theme_color_override("default_color", Color("d8d2b8"))
	guide_panel.add_child(text)
	guide_panel.visible = false
	ui.add_child(guide_panel)
	fog_tip = Label.new()
	fog_tip.add_theme_font_size_override("font_size", 14)
	fog_tip.add_theme_color_override("font_color", Color("e8e0c0"))
	fog_tip.add_theme_stylebox_override("normal", UiKit.box("tip_panel", 8, Color(0.03, 0.05, 0.05, 0.85), Color(0, 0, 0, 0), 4, 6.0))
	fog_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fog_tip.custom_minimum_size = Vector2(300, 0)
	fog_tip.visible = false
	fog_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fog_tip)
	get_viewport().size_changed.connect(_layout_guide)
	_layout_guide()


func _show_guide(on: bool) -> void:
	guide_panel.visible = on
	guide_panel.move_to_front()
	hud.set_guide(on)


func _layout_guide() -> void:
	var vs := get_viewport_rect().size
	guide_panel.size = Vector2(minf(760.0, vs.x - 80.0), minf(540.0, vs.y - 200.0))
	guide_panel.position = (vs - guide_panel.size) / 2.0 + Vector2(0, 10)


## Who walks the isles (frogs dive in when they come close).
func _walkers() -> Array:
	var out: Array = []
	for e in director.enemies():
		out.append(e.gpos)
	return out


## Owner: "make the game bigger as default". The window opens maximized; the 1280 x 720
## view is stretched to fill it (canvas_items), so everything grows. Screenshots keep
## the plain size so they stay comparable.
func _open_big_window() -> void:
	# a wider or taller window shows more of the bog instead of grey bars at the sides
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if DisplayServer.get_name() == "headless" or _shot_path != "":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


# --- the Tide: 10 nights, a boon to start, relics at dawn, Marks and the Lore at the end ---

## A fresh Tide's modifiers: the Lore steps learned so far, no relics yet.
func _start_tide_mods() -> void:
	Mods.reset()
	lore.apply_bought()
	relics.clear()
	run_marks = 0
	stock.reset()


## Every Tide starts with a pick of 1 of 3, so no two Tides play the same.
func _offer_boon() -> void:
	lose_screen.show_dawn(0, Lore.TIDE_NIGHTS, Relics.offer(director.rng, relics), relics)


func _on_relic(id: String) -> void:
	relics.append(id)
	Relics.apply(id)
	if id == "spare_pane" and cabin.lit_count() < cabin.lit.size():
		cabin.lit[cabin.lit.find(false)] = true
		block.update_lights()
	fog.lights[_keeper_light_index]["rate"] = KEEPER_LIGHT_RATE * Mods.keeper_light
	for t in builder.towers:  # the posts' fog-burning reach (Wide Wick)
		if t is Tower:
			t.set_stage(t.stage)
	_say("%s: %s" % [Relics.LIST[id].name, Relics.LIST[id].text])


## Spare Wicks (Lore): each dawn, relight one dark window for 2 Glow Dust.
func _spare_wick() -> void:
	if not Mods.spare_wicks or cabin.lit_count() == cabin.lit.size():
		return
	if not stock.pay(2):
		return
	cabin.lit[cabin.lit.find(false)] = true
	block.update_lights()


func _end_tide(won: bool, night: int) -> void:
	var survived := night if won else night - 1
	var pay := Lore.pay(survived, won, run_marks)
	lore.marks += pay.marks
	lore.tides += 1
	lore.best_night = maxi(lore.best_night, night)
	if _shot_path == "":  # preview screenshots never touch the real save
		lore.save()
	lose_screen.show_end(won, night, director.kills, pay)
	if won:
		director.state = NightDirector.State.LOST  # the Tide is over either way: Enter starts a new one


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
		elif a.begins_with("--seed="):
			director.rng.seed = int(a.trim_prefix("--seed="))
		elif a.begins_with("--speed="):
			speed = float(a.trim_prefix("--speed="))
		elif a.begins_with("--zoom="):
			zoom_at(float(a.trim_prefix("--zoom=")), get_viewport_rect().size / 2.0)
		elif a.begins_with("--look="):  # centre the camera on a grid point, e.g. --look=13,17
			var p := a.trim_prefix("--look=").split(",")
			cam.position = MAP_ORIGIN + isle.grid_to_local(Vector2(float(p[0]), float(p[1])))
		elif a.begins_with("--dust="):
			stock.dust = int(a.trim_prefix("--dust="))
		elif a == "--boss":  # a preview with the Captain on the isle
			(func() -> void:
				director.night = 5
				director.state = NightDirector.State.NIGHT
				var cap := director.spawn(EnemyTypes.Kind.BLOATED_CAPTAIN, Vector2i(26, 10))
				cap.hp *= 0.7).call_deferred()
		elif a == "--boon":
			_offer_boon.call_deferred()
		elif a == "--dawn":  # previews of the run screens (nothing is saved)
			(func() -> void: lose_screen.show_dawn(2, Lore.TIDE_NIGHTS, Relics.offer(director.rng, []), ["cracked_lens"])).call_deferred()
		elif a == "--tide-end":
			(func() -> void: lose_screen.show_end(false, 2, 14, Lore.pay(1, false, 14))).call_deferred()
		elif a == "--lore":
			(func() -> void:
				lore.marks = 30
				lore.bought = ["long_post", "spare_planks"]
				lose_screen.show_lore()).call_deferred()
		elif a == "--guide":
			_show_guide.call_deferred(true)
		elif a == "--towers":  # a Lantern Post by each bridge, for previews
			stock.dust = 99
			for c in [Vector2i(19, 12), Vector2i(13, 15), Vector2i(28, 9), Vector2i(3, 20)]:
				builder.build(c)
			stock.dust = Stock.START
		elif a.begins_with("--menu="):  # the tile menu at a grid cell, for previews
			var p := a.trim_prefix("--menu=").split(",")
			var cell := Vector2i(int(p[0]), int(p[1]))
			(func() -> void:
				var t := builder.tower_at(cell)
				if t:
					selected = t
					hud.open_tower(Vector2(700, 380), t, builder.why_not_upgrade(t), builder.why_not_upgrade(t, true))
				else:
					var whys := {}
					for kind in [TowerTypes.Kind.LANTERN_POST, TowerTypes.Kind.FOG_BELLOWS, TowerTypes.Kind.SPIKE_BARRICADE]:
						whys[kind] = builder.why_not(cell, kind)
					hud.open_build(Vector2(700, 380), cell, whys)).call_deferred()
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
