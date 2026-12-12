extends Node2D
## Prototype test bed: the Dock shore, the fog, and the drowned coming for the cabin.
##
## Controls (also listed on screen):
##   Enter        start the night (at dusk) / try again (after losing)
##   B            build a Lantern Post: left click places it, right click or Esc stops
##   Left click   pick a tower       U / Shift+U   upgrade it (Shift+U: Burner at tier 3)
##   F / X (or the bar)   fog brush: add / clear     Shift+click   debug zap
##   Wheel, + / - zoom in and out    Right or middle drag, arrows   pan    Home   reset view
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
const ZOOM_MIN := 0.45   ## a floor only: min_zoom() stops sooner, once every isle fits
const ZOOM_MAX := 3.0
const ZOOM_STEP := 1.15           # per wheel notch or key press
const PAN_SPEED := 600.0          # screen px per second with the arrow keys
const HUD_W := 330.0              # the text panel on the right
## The range ring art (art/fx/range_ring.png) is a ring RING_PX wide.
const RING_PX := 232.0

var fog := FogGrid.new(IsleMap.WIDTH, IsleMap.HEIGHT)
var isle: IsleMap
var lanes: LanePaths
var cabin: CabinLives
var director: NightDirector
var overlay: FogOverlay
var debug_layer: Node2D
## The camera looks at the isle; text, the resource bar and the lose screen sit on
## `ui`, which the camera does not move or zoom.
var cam: Camera2D
var ui: CanvasLayer
var top_bar: HBoxContainer
var _bar_strip: PanelContainer
var _bar_counts := {}
var _bar_wind: Label
var _home_zoom := 1.0
var _dragging := false
var _drag_moved := 0.0
const DRAG_CLICK_PX := 6.0      # a right press that moves less than this is a click
var hud: Label
var banner: Label
var tide_panel: TidePanel
var title: Label
var lose_screen: RunScreens   ## the dawn, end-of-Tide and Lore screens (name kept: it pauses play)
var lore := Lore.new()
var relics: Array[String] = []   ## picked this Tide
var block: CabinBlock
var stock := Stock.new()
var builder: TowerBuilder
var charlie: Charlie
var supplies: Supplies
var bar: BottomBar
var guide_panel: PanelContainer
var fog_tip: Label
var fog_guide_on := false
var brush_mode := 0   ## the fog brush from the bottom bar: 1 add, -1 clear, 0 off
var show_keys := false   ## F1: the full key list in the side text
var life: SwampLife
## Where Charlie stands at the start: on the cabin isle, by the dock path.
const CHARLIE_START := Vector2(14.5, 12.5)
## Above the fog: the towers' light pulses, the build ghost and the range ring (all art).
var pulse_layer: Node2D
var ghost: Sprite2D
var range_ring: Sprite2D
var building := false
var build_kind := TowerTypes.Kind.LANTERN_POST
var selected: Tower
var notice := ""
var _notice_time := 0.0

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
	charlie = Charlie.new()
	director.add_child(charlie)
	charlie.setup(isle, fog, CHARLIE_START)
	supplies = Supplies.new(isle, director)
	charlie.picked_up.connect(_on_picked_up)
	director.enemy_died.connect(func(kind: int, at: Vector2) -> void:
		supplies.drop_from(kind, at, director.rng))
	director.night_started.connect(_on_night_started)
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
	_build_top_bar()
	_build_bottom_bar()

	title = _make_label(Vector2(24, 52), 22)
	title.text = "What the Bog Takes  ·  towers and light"
	banner = _make_label(Vector2(24, 82), 16)
	banner.add_theme_color_override("font_color", Color("e0c48a"))
	hud = _make_label(Vector2(get_viewport_rect().size.x - HUD_W, 62), 15)
	title.visible = false   # the Tide panel says it all now
	banner.visible = false
	tide_panel = TidePanel.new(Lore.TIDE_NIGHTS)
	tide_panel.position = Vector2(14, BAR_H + 10)
	ui.add_child(tide_panel)
	var panel := StyleBoxFlat.new()  # keeps the text readable when the isle is zoomed under it
	panel.bg_color = Color(0.04, 0.07, 0.07, 0.72)
	panel.set_content_margin_all(10)
	panel.set_corner_radius_all(4)
	hud.add_theme_stylebox_override("normal", panel)
	lose_screen = RunScreens.new(lore)
	add_child(lose_screen)
	lose_screen.relic_chosen.connect(_on_relic)
	lose_screen.new_tide.connect(try_again)
	lore.load_save()
	_start_tide_mods()

	_add_keeper_light()
	reset_demo_fog()
	_read_cmdline()
	_open_big_window()
	get_viewport().size_changed.connect(_layout_ui)
	_layout_ui()


func _make_label(pos: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color("c9cdb8"))
	ui.add_child(l)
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
	lanes.update_costs()


func try_again() -> void:
	director.reset_run()
	builder.clear()
	selected = null
	_start_tide_mods()
	fog.lights.clear()
	_add_keeper_light()
	supplies.clear()
	charlie.gpos = CHARLIE_START
	charlie.add_lantern()
	reset_demo_fog()
	lose_screen.visible = false
	isle.queue_redraw()
	block.update_lights()


func _add_keeper_light() -> void:
	_keeper_light_index = fog.add_light(isle.cabin_centre(), KEEPER_LIGHT_RADIUS,
			KEEPER_LIGHT_RATE * Mods.keeper_light if keeper_light_on else 0.0)


func _on_dawn(night: int) -> void:
	if night >= Lore.TIDE_NIGHTS:
		_end_tide(true, night)
		return
	_spare_wick()
	var taken := {}
	for t in builder.towers:
		if is_instance_valid(t):
			taken[t.cell] = true
	for c in IsleDecor.taken_tiles():
		taken[c] = true
	supplies.wash_up(director.rng, taken)
	_say("Dawn %d: wreckage washed up. Go get it!" % (night + 1))
	if night + 1 == IsleMap.SOUTH_WAKES:
		_say("Dawn %d: the south shore stirs. Tonight the drowned come from there too." % (night + 1))
	lose_screen.show_dawn(night, Lore.TIDE_NIGHTS, Relics.offer(director.rng, relics), relics)


func _on_picked_up(p: Pickup) -> void:
	_say("Charlie picked up " + p.label().trim_prefix("+"))
	supplies.take(p, stock)


## WASD walks Charlie as you see the screen; the view follows when he nears its edge.
## E mends the nearest damaged Spike Barricade (1 Scrap for 60 HP).
func _charlie_keys(delta: float) -> void:
	if lose_screen.visible or Input.is_key_pressed(KEY_CTRL):
		charlie.walk(Vector2.ZERO, delta)
		return
	var v := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	charlie.walk(v, delta)
	charlie.gather(supplies.pickups)
	if charlie.walking:
		_keep_in_view(charlie.global_position)


func _mend() -> void:
	var b := charlie.barricade_to_mend(builder.towers)
	if b == null:
		_say("Nothing to mend here: walk Charlie up to a damaged Spike Barricade")
		return
	if not stock.pay(Charlie.MEND_COST):
		_say("Mending takes 1 Scrap")
		return
	b.mend(Charlie.MEND_HP)
	_say("Charlie nails the barricade back together (%d / %d)" % [b.hp, b.max_hp])


## Pans just enough to keep a world point inside the middle of the view.
func _keep_in_view(world: Vector2) -> void:
	var vs := get_viewport_rect().size
	var half := vs / 2.0 / cam.zoom.x
	var inner := half * 0.55
	var d := world - cam.position
	var push := Vector2(
			signf(d.x) * maxf(absf(d.x) - inner.x, 0.0), signf(d.y) * maxf(absf(d.y) - inner.y, 0.0))
	if push != Vector2.ZERO:
		pan_by(push)


func _say(text: String) -> void:
	notice = text
	_notice_time = 4.0


func _mouse_cell() -> Vector2i:
	var t := _mouse_tiles()
	return Vector2i(floor(t.x), floor(t.y))


## The build ghost under the mouse (dimmed red where it can't go) and the chosen
## tower's reach, both from the art.
func _update_build_view() -> void:
	var cell := _mouse_cell()
	ghost.visible = building and fog.in_bounds(cell)
	if ghost.visible:
		ghost.position = isle.grid_to_local(Vector2(cell) + Vector2(0.5, 0.5))
		ghost.modulate = Color(1, 1, 1, 0.7) if builder.why_not(cell, build_kind) == "" \
				else Color(1, 0.4, 0.35, 0.5)
	var shown: Tower = selected
	var ghost_ring := ghost.visible and build_kind == TowerTypes.Kind.LANTERN_POST
	if building:
		shown = null
	if ghost_ring:
		range_ring.position = ghost.position
		_size_ring(TowerTypes.LANTERN[TowerTypes.Stage.T1].range * TowerTypes.FOG_RANGE[fog.level(cell)])
	range_ring.visible = ghost_ring or (shown != null and is_instance_valid(shown))
	if shown != null and is_instance_valid(shown):
		range_ring.position = shown.position
		_size_ring(shown.reach())


func _size_ring(reach_tiles: float) -> void:
	var s := reach_tiles * sqrt(2.0) * Iso.TILE_W / RING_PX
	range_ring.scale = Vector2(s, s)


func _click(cell: Vector2i) -> void:
	if building:
		var why := builder.why_not(cell, build_kind)
		if why != "":
			_say("Can't build there: " + why)
			return
		var t := builder.build(cell, build_kind)
		selected = t as Tower
		if t is FogBellows:
			t.active = director.state == NightDirector.State.NIGHT and (director.night <= Mods.free_gas_nights or stock.pay({"bog_gas": 1}))
			_say("Fog Bellows built: it burns 1 Bog Gas a night" +
					("" if t.active or director.state != NightDirector.State.NIGHT else " (no Bog Gas: idle tonight)"))
		return
	selected = builder.lantern_at(cell)


## Which tower B / 1 / 2 / 3 builds; the ghost shows its art.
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


func _on_night_started(_night: int) -> void:
	var idle := builder.start_night(director.night)
	if idle > 0:
		_say("%d Fog Bellows idle tonight: no Bog Gas" % idle)


func _upgrade(alt: bool) -> void:
	var t: Tower = selected if selected != null else builder.lantern_at(_mouse_cell())
	if t == null:
		_say("Pick a tower first (left click on it)")
		return
	var why := builder.why_not_upgrade(t, alt)
	if why != "":
		_say("Can't upgrade: " + why)
		return
	builder.upgrade(t, alt)
	_say("Upgraded to " + TowerTypes.STAGE_NAMES[t.stage])


func _on_lost(night: int) -> void:
	_end_tide(false, night)


func _process(delta: float) -> void:
	_handle_brush(delta)
	_pan_keys(delta)
	_charlie_keys(delta)
	_charlie_hits()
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
		builder.tick(delta * speed, director.enemies())
	_notice_time -= delta
	_update_build_view()
	_update_hud()
	debug_layer.queue_redraw()
	_update_top_bar()
	_update_bottom_bar()
	tide_panel.show_state(director.night, director.state, director.wave, NightDirector.WAVES_PER_NIGHT,
			director.remaining(), director.night_total, cabin.lit, get_process_delta_time())
	var boss_text := ""
	var boss_hp := 0.0
	for e in director.enemies():
		if e.kind == EnemyTypes.Kind.BLOATED_CAPTAIN and not e.done:
			boss_text = "THE BLOATED CAPTAIN"
			boss_hp = e.hp / e.max_hp
	if boss_text == "" and director.night == IsleMap.SOUTH_WAKES and director.state == NightDirector.State.DUSK:
		boss_text = "The south shore wakes tonight"
	if boss_text == "" and NightDirector.is_boss_night(director.night) and director.state != NightDirector.State.LOST:
		boss_text = "The Bloated Captain comes at the end of tonight"
	tide_panel.show_boss(boss_text, boss_hp)
	if _shot_path != "":
		_shot_time -= delta
		if _shot_time <= 0.0:
			_save_shot()


func _handle_brush(delta: float) -> void:
	if brush_mode == 0 or lose_screen.visible or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	if get_viewport().gui_get_hovered_control() != null:
		return  # over the bar or a panel, not the map
	var t := _mouse_tiles()
	if t.x < 0 or t.y < 0 or t.x > IsleMap.WIDTH or t.y > IsleMap.HEIGHT:
		return
	fog.paint(t, brush_radius, BRUSH_RATE * delta * brush_mode)
	overlay.refresh()


func _mouse_tiles() -> Vector2:
	return isle.local_to_tiles(get_global_mouse_position() - MAP_ORIGIN)


func _unhandled_input(event: InputEvent) -> void:
	# hold the right (or middle) button and drag to pan; a right click that barely moves
	# cancels building / the pick instead.
	if event is InputEventMouseButton and (event.button_index == MOUSE_BUTTON_MIDDLE
			or event.button_index == MOUSE_BUTTON_RIGHT):
		if event.pressed:
			_dragging = true
			_drag_moved = 0.0
		else:
			_dragging = false
			if event.button_index == MOUSE_BUTTON_RIGHT and _drag_moved < DRAG_CLICK_PX:
				building = false
				_brush_off()
				selected = null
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
		elif event.button_index == MOUSE_BUTTON_LEFT and brush_mode == 0:
			_click(_mouse_cell())
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			_start_or_retry()
		KEY_G:
			fog_guide_on = not fog_guide_on
			bar.fog_btn.set_pressed_no_signal(fog_guide_on)
		KEY_H:
			_show_guide(not guide_panel.visible)
		KEY_F1:
			show_keys = not show_keys
		KEY_B, KEY_1, KEY_2, KEY_3:
			var kind := TowerTypes.Kind.LANTERN_POST
			if event.keycode == KEY_2:
				kind = TowerTypes.Kind.FOG_BELLOWS
			elif event.keycode == KEY_3:
				kind = TowerTypes.Kind.SPIKE_BARRICADE
			building = not (building and kind == build_kind) if event.keycode != KEY_B else not building
			_brush_off()
			_set_build_kind(kind)
			if building:
				selected = null
		KEY_ESCAPE:
			building = false
			_brush_off()
			selected = null
		KEY_U:
			_upgrade(event.shift_pressed)
		KEY_BRACKETRIGHT:
			brush_radius = minf(brush_radius + 0.5, 4.0)
		KEY_BRACKETLEFT:
			brush_radius = maxf(brush_radius - 0.5, 0.0)
		KEY_E:
			_mend()
		KEY_F6:
			fog.wind_index = posmod(fog.wind_index + (-1 if event.shift_pressed else 1), 8)
		KEY_F7:
			fog.wind_strength = (fog.wind_strength + 1) % 4
		KEY_F8:
			keeper_light_on = not keeper_light_on
			fog.lights[_keeper_light_index]["rate"] = KEEPER_LIGHT_RATE * Mods.keeper_light if keeper_light_on else 0.0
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
			_set_brush(1)
		KEY_X:
			_set_brush(-1)
		KEY_F3, KEY_TAB:
			show_numbers = not show_numbers
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			zoom_at(ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_at(1.0 / ZOOM_STEP, get_viewport_rect().size / 2.0)
		KEY_HOME, KEY_0:
			reset_view()


## How much closer than "whole map" the game starts (owner: "its to far out now").
const START_CLOSER := 1.7

## The starting view: zoomed in on the cabin's isle, left of the HUD (Home comes back here).
## Wheel out to see the whole map.
func reset_view() -> void:
	var vs := get_viewport_rect().size
	var b := isle.bounds_px()
	var room := Vector2(vs.x - HUD_W - 20, vs.y - 90 - BottomBar.H)
	_home_zoom = minf(room.x / b.size.x, room.y / b.size.y) * START_CLOSER
	cam.zoom = Vector2(_home_zoom, _home_zoom)
	var spot := Vector2(10 + room.x / 2.0, 80 + room.y / 2.0)  # where the cabin shows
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
	if (brush_mode != 0 or Input.is_key_pressed(KEY_SHIFT)) and mt.x >= -1 and mt.y >= -1 and mt.x <= IsleMap.WIDTH + 1 and mt.y <= IsleMap.HEIGHT + 1:
		var col := Color(0.9, 0.9, 0.8, 0.5)
		if Input.is_key_pressed(KEY_SHIFT):
			debug_layer.draw_polyline(Iso.ellipse(mt, ZAP_RADIUS), Color(1.0, 0.8, 0.4, 0.8), 2.0)
		else:
			debug_layer.draw_polyline(Iso.ellipse(mt, brush_radius + 0.5, 48), col, 1.5)
		debug_layer.draw_circle(Iso.to_screen(mt), 2.0, col)


func _update_hud() -> void:
	match director.state:
		NightDirector.State.DUSK:
			banner.text = "Night %d of %d  ·  dusk  ·  build, gather, then Start night" % [director.night, Lore.TIDE_NIGHTS]
		NightDirector.State.NIGHT:
			banner.text = "Night %d of %d  ·  wave %d of %d  ·  %d drowned on the isle" % [
					director.night, Lore.TIDE_NIGHTS, director.wave, NightDirector.WAVES_PER_NIGHT, director.enemies().size()]
		NightDirector.State.LOST:
			banner.text = "Night %d  ·  the Tide is over" % director.night
	var counts := fog.level_counts()
	var mt := _mouse_tiles()
	var under := ""
	var mc := Vector2i(floor(mt.x), floor(mt.y))
	if fog.in_bounds(mc):
		var lv := fog.level(mc)
		under = "Under mouse: %.2f  (%s)" % [fog.get_fog(mc), FogGrid.LEVEL_NAMES[lv]]
	var mode := ("BUILD: %s (%s)" % [TowerTypes.KIND_NAMES[build_kind], TowerTypes.COST_TEXT[build_kind]]) if building else ""
	var lines: Array[String] = [
		"Drowned put down  %d   reached the cabin  %d" % [director.kills, director.escaped],
	]
	if not relics.is_empty():
		lines.append("Relics: " + ", ".join(relics.map(func(id: String) -> String: return Relics.LIST[id].name)))
	lines.append("Keeper's Marks  %d" % lore.marks)
	if show_numbers:  # the testing numbers (F3)
		lines.append("WIND  %s  strength %d     Sim %s x%d" % [FogGrid.WIND_NAMES[fog.wind_index], fog.wind_strength,
				"PAUSED" if paused else "running", int(speed)])
		lines.append("Thick %d   Fog %d   Haze %d   Clear %d" % [counts[3], counts[2], counts[1], counts[0]])
		lines.append(under)
	lines.append(mode)
	lines.append(notice if _notice_time > 0.0 else "")
	if not show_keys:
		lines.append("F1  all keys")
		hud.text = "\n".join(lines)
		hud.reset_size()
		return
	hud.text = "\n".join(lines + [
		"Enter       start night / try again",
		"W A S D     walk Charlie (picks things up)",
		"E           mend a barricade (1 Scrap)",
		"B or 1      build a Lantern Post",
		"2  3        build Fog Bellows / Barricade",
		"Click / U   pick a tower / upgrade it",
		"Right click, Esc  stop building",
		"Wheel, + -  zoom    Home  reset view",
		"Right drag, arrows   pan",
		"F  X        fog brush: add / clear    [ ]  size",
		"Shift+click debug zap",
		"F6 F7 F8    wind / strength / light",
		"Space N T   pause / step / speed",
		"R  C        reset / clear all fog",
		"F3, Tab     fog numbers and lanes",
		"G  H  F1    fog guide / guide / keys",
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
		elif a.begins_with("--look="):  # centre the camera on a grid point, e.g. --look=13,17
			var p := a.trim_prefix("--look=").split(",")
			cam.position = MAP_ORIGIN + isle.grid_to_local(Vector2(float(p[0]), float(p[1])))
		elif a == "--washup":  # dawn wreckage on the shores, for previews
			_on_dawn(0)
		elif a == "--boss":  # a preview with the Captain on the isle
			(func() -> void:
				director.night = 5
				director.state = NightDirector.State.NIGHT
				var cap := director.spawn(EnemyTypes.Kind.BLOATED_CAPTAIN, Vector2i(26, 10))
				cap.hp *= 0.7).call_deferred()
		elif a == "--dawn":  # previews of the run screens (nothing is saved)
			(func() -> void: lose_screen.show_dawn(2, Lore.TIDE_NIGHTS, Relics.offer(director.rng, []), ["cracked_lens"])).call_deferred()
		elif a == "--tide-end":
			(func() -> void: lose_screen.show_end(false, 4, 31, Lore.pay(3, false))).call_deferred()
		elif a == "--lore":
			lose_screen.show_lore.call_deferred()
		elif a == "--guide":
			_show_guide.call_deferred(true)
		elif a == "--pick":  # pick the first tower, for previews
			(func() -> void: selected = builder.towers[0] as Tower).call_deferred()
		elif a == "--rich":
			stock.have.planks = 40
			stock.have.glow_dust = 10
			stock.have.bog_gas = 6
		elif a == "--towers":  # a Lantern Post by each bridge, for previews
			for c in [Vector2i(19, 12), Vector2i(13, 15), Vector2i(28, 9), Vector2i(3, 20)]:
				builder.build(c)
		elif a == "--defences":  # a Spike Barricade on the south bridge, Fog Bellows by the east lane
			builder.build(Vector2i(13, 17), TowerTypes.Kind.SPIKE_BARRICADE)
			builder.build(Vector2i(27, 11), TowerTypes.Kind.FOG_BELLOWS)
		elif a.begins_with("--scrap="):
			stock.have.scrap = int(a.trim_prefix("--scrap="))
		elif a == "--upgrade":  # the first tower up to the Burner
			for i in 3:
				builder.upgrade(builder.towers[0], true)
			selected = builder.towers[0]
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


## The resource bar across the top: each thing in the Stock with its icon (SwampGame's
## pack art; Bog Gas is its wisp jar), plus the wind in words.
const BAR_H := 44.0
const BAR_ICONS := {
	"planks": ["Planks", preload("res://art/ui/planks.png")],
	"glow_dust": ["Glow Dust", preload("res://art/ui/glow_dust.png")],
	"bog_gas": ["Bog Gas", preload("res://art/ui/bog_gas.png")],
	"scrap": ["Scrap", preload("res://art/ui/scrap.png")],
}


func _build_top_bar() -> void:
	var strip := PanelContainer.new()
	_bar_strip = strip
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.07, 0.82)
	style.border_color = Color(0.32, 0.27, 0.19, 0.9)
	style.border_width_bottom = 2
	style.set_content_margin_all(4)
	strip.add_theme_stylebox_override("panel", style)
	strip.position = Vector2.ZERO
	strip.size = Vector2(get_viewport_rect().size.x, BAR_H)
	ui.add_child(strip)
	top_bar = HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 26)
	strip.add_child(top_bar)
	for key in BAR_ICONS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 6)
		item.tooltip_text = BAR_ICONS[key][0]
		var icon := TextureRect.new()
		icon.texture = BAR_ICONS[key][1]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(32, 32)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		item.add_child(icon)
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 18)
		l.add_theme_color_override("font_color", Color("e0c48a"))
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.add_child(l)
		var name_l := Label.new()
		name_l.text = BAR_ICONS[key][0]
		name_l.add_theme_font_size_override("font_size", 13)
		name_l.add_theme_color_override("font_color", Color("8f977f"))
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.add_child(name_l)
		top_bar.add_child(item)
		_bar_counts[key] = l
	_bar_wind = Label.new()
	_bar_wind.add_theme_font_size_override("font_size", 14)
	_bar_wind.add_theme_color_override("font_color", Color("a9b09a"))
	_bar_wind.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(_bar_wind)


func _update_top_bar() -> void:
	for key in _bar_counts:
		_bar_counts[key].text = str(stock.have[key])
	if fog.wind_strength == 0:
		_bar_wind.text = "Wind: still"
	else:
		var d := Iso.to_screen(Vector2(fog.wind_vector()))
		var arrow: String = ["→", "↘", "↓", "↙", "←", "↖", "↑", "↗"][posmod(roundi(d.angle() / (PI / 4.0)), 8)]
		_bar_wind.text = "Wind %s  blows the fog that way  (strength %d)" % [arrow, fog.wind_strength]


## Owner: "make the game bigger as default". The window opens maximized; the 1280 x 720
## view is stretched to fill it (canvas_items), so everything grows. Screenshots keep
## the plain size so they stay comparable.
func _open_big_window() -> void:
	# a wider or taller window shows more of the bog instead of grey bars at the sides
	get_tree().root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if DisplayServer.get_name() == "headless" or _shot_path != "":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


## Keeps the side text and the resource bar at the screen's edges when the window's
## shape changes (the view widens instead of showing bars).
func _layout_ui() -> void:
	var vs := get_viewport_rect().size
	hud.position.x = vs.x - HUD_W
	_bar_strip.size = Vector2(vs.x, BAR_H)
	if bar:
		var bh := maxf(BottomBar.H, bar.get_combined_minimum_size().y)
		bar.size = Vector2(vs.x, bh)
		bar.position = Vector2(0, vs.y - bh)
		guide_panel.size = Vector2(minf(760.0, vs.x - 80.0), minf(560.0, vs.y - 160.0))
		guide_panel.position = (vs - guide_panel.size) / 2.0 - Vector2(0, 20)


## Where Charlie and the drowned are, in tiles (frogs dive in when they come close).
func _walkers() -> Array:
	var out: Array = [charlie.gpos] if charlie else []
	for e in director.enemies():
		out.append(e.gpos)
	return out


func _start_or_retry() -> void:
	if lose_screen.showing_dawn():
		return  # pick a relic first
	if director.state == NightDirector.State.LOST:
		try_again()
	elif director.state == NightDirector.State.DUSK:
		director.start_night()


## The clickable bar along the bottom, the Guide panel it opens, and the fog readout
## that follows the mouse while the Fog guide is on.
func _build_bottom_bar() -> void:
	bar = BottomBar.new()
	ui.add_child(bar)
	bar.build_pressed.connect(func(kind: int) -> void:
		_brush_off()
		building = not (building and kind == build_kind)
		_set_build_kind(kind)
		if building:
			selected = null)
	bar.upgrade_pressed.connect(_upgrade)
	bar.start_pressed.connect(_start_or_retry)
	bar.fog_guide_toggled.connect(func(on: bool) -> void: fog_guide_on = on)
	bar.pause_toggled.connect(func(on: bool) -> void: paused = on)
	bar.speed_toggled.connect(func(fast: bool) -> void: speed = 4.0 if fast else 1.0)
	bar.guide_toggled.connect(_show_guide)
	bar.brush_pressed.connect(_set_brush)
	guide_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.07, 0.95)
	style.border_color = Color(0.42, 0.36, 0.24)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	guide_panel.add_theme_stylebox_override("panel", style)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.text = Guide.panel_text() + "\n\n[i]H or the Guide button closes this.[/i]"
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_font_size_override("bold_font_size", 16)
	text.add_theme_color_override("default_color", Color("d8d2b8"))
	guide_panel.add_child(text)
	guide_panel.visible = false
	ui.add_child(guide_panel)
	fog_tip = Label.new()
	fog_tip.add_theme_font_size_override("font_size", 14)
	fog_tip.add_theme_color_override("font_color", Color("e8e0c0"))
	var tip_style := StyleBoxFlat.new()
	tip_style.bg_color = Color(0.03, 0.05, 0.05, 0.85)
	tip_style.set_content_margin_all(6)
	tip_style.set_corner_radius_all(4)
	fog_tip.add_theme_stylebox_override("normal", tip_style)
	fog_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fog_tip.custom_minimum_size = Vector2(300, 0)
	fog_tip.visible = false
	fog_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fog_tip)


func _show_guide(on: bool) -> void:
	guide_panel.visible = on
	guide_panel.move_to_front()
	bar.guide_btn.set_pressed_no_signal(on)


func _update_bottom_bar() -> void:
	var picked: Tower = selected if selected != null and is_instance_valid(selected) else null
	var why_up := builder.why_not_upgrade(picked, false) if picked else ""
	var why_fork := builder.why_not_upgrade(picked, true) if picked else ""
	bar.show_state(building, build_kind, picked, why_up, why_fork,
			director.state == NightDirector.State.NIGHT, director.state == NightDirector.State.LOST,
			paused, speed > 1.0)
	# the fog readout under the mouse
	var mc := _mouse_cell()
	fog_tip.visible = fog_guide_on and fog.in_bounds(mc) and not guide_panel.visible
	if fog_tip.visible:
		var lv := fog.level(mc)
		var what := Guide.fog_line(lv)
		var hidden := 0
		for e in director.enemies():
			if fog.level(e.current_tile()) >= 3:
				hidden += 1
		if hidden > 0:
			what += "\n%d drowned hidden in Thick fog right now." % hidden
		fog_tip.text = what
		var mp := get_viewport().get_mouse_position()
		fog_tip.position = mp + Vector2(18, 14)
		fog_tip.size = Vector2(300, 0)


## Picks the fog brush from the bar (or F / X); the same one again puts it away.
func _set_brush(mode: int) -> void:
	brush_mode = 0 if brush_mode == mode else mode
	if brush_mode != 0:
		building = false
		selected = null
	bar.show_brush(brush_mode)


func _brush_off() -> void:
	brush_mode = 0
	bar.show_brush(0)


var _land_px := Rect2()

## The furthest zoom-out: just enough to see every isle between the top and bottom
## bars (owner: "we dont need the maxed zoomed out level, just enough to see all the isles").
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
	var room := Vector2(vs.x, vs.y - BAR_H - BottomBar.H)
	return maxf(ZOOM_MIN, minf(room.x / _land_px.size.x, room.y / _land_px.size.y))


## A drowned that walks into Charlie shoves him back; what he spills lands where he
## stood, for him to come back for (owner: knockback, not health or game over).
const SPILL := 2   ## supplies he drops on a shove, at most

func _charlie_hits() -> void:
	if charlie == null or director.state != NightDirector.State.NIGHT:
		return
	for e in director.enemies():
		if e.done or e.gpos.distance_to(charlie.gpos) > Charlie.HIT_REACH:
			continue
		var at: Vector2 = charlie.gpos
		if not charlie.knock(e.gpos):
			return
		var spilled: Array[String] = []
		for i in SPILL:
			var kinds: Array = stock.have.keys().filter(func(k: String) -> bool: return stock.have[k] > 0)
			if kinds.is_empty():
				break
			var k: String = kinds[director.rng.randi() % kinds.size()]
			stock.have[k] -= 1
			supplies.add(k, 1, supplies.nearest_land(at + Vector2(director.rng.randf_range(-0.3, 0.3), director.rng.randf_range(-0.3, 0.3))))
			spilled.append(k.replace("_", " "))
		_say("A drowned shoved Charlie!" + ("  He dropped %s." % ", ".join(spilled) if spilled else "")
				+ "  His lantern gutters.")
		return


# --- the Tide: 10 nights, relics at dawn, Keeper's Marks and the Lore at the end ---

## A fresh Tide's modifiers: the Lore steps learned so far, no relics yet.
func _start_tide_mods() -> void:
	Mods.reset()
	lore.apply_bought()
	relics.clear()
	stock.reset()
	stock.have.planks += Mods.start_planks


func _on_relic(id: String) -> void:
	relics.append(id)
	Relics.apply(id, director.night)
	# what changes at once: Charlie's lantern and the cabin's light
	if charlie and charlie.light_index >= 0:
		fog.lights[charlie.light_index]["radius"] = Charlie.LANTERN_RADIUS * Mods.charlie_lantern
	if keeper_light_on:
		fog.lights[_keeper_light_index]["rate"] = KEEPER_LIGHT_RATE * Mods.keeper_light
	_say("%s: %s" % [Relics.LIST[id].name, Relics.LIST[id].text])


## Spare Wicks (Lore): each dawn, relight one dark window for 2 Glow Dust.
func _spare_wick() -> void:
	if not Mods.spare_wicks or cabin.lit_count() == cabin.lit.size():
		return
	if not stock.pay({"glow_dust": 2}):
		return
	cabin.lit[cabin.lit.find(false)] = true
	block.update_lights()


func _end_tide(won: bool, night: int) -> void:
	var survived := night if won else night - 1
	var pay := Lore.pay(survived, won)
	lore.marks += pay.marks
	lore.tides += 1
	lore.best_night = maxi(lore.best_night, night)
	if _shot_path == "":  # preview screenshots never touch the real save
		lore.save()
	lose_screen.show_end(won, night, director.kills, pay)
	if won:
		director.state = NightDirector.State.LOST  # the Tide is over either way: Enter starts a new one
