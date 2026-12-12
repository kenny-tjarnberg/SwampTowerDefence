class_name BottomBar
extends PanelContainer
## The clickable bar along the bottom (owner: "we need a nice and more clear bottom bar
## to click on, like a fog button, tower button etc, its abit to complex now").
## Left: the three things you can build, each with its own art and its cost. Middle:
## what to do with the picked Lantern Post (upgrade, the tier-4 fork). Right: the fog
## guide, pause and speed, and the big Start night button. Every button still has its
## key, shown on it. The icons are the towers' own art frames; nothing is drawn.

signal build_pressed(kind: int)
signal upgrade_pressed(alt: bool)
signal start_pressed
signal fog_guide_toggled(on: bool)
signal pause_toggled(on: bool)
signal speed_toggled(fast: bool)
signal guide_toggled(on: bool)
signal brush_pressed(mode: int)

const H := 74.0
const ICON := 40.0

var build_buttons := {}
var upgrade_btn: Button
var fork_btn: Button
var start_btn: Button
var fog_btn: Button
var pause_btn: Button
var speed_btn: Button
var guide_btn: Button
var fog_add_btn: Button
var fog_clear_btn: Button
var picked_label: Label


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.07, 0.88)
	style.border_color = Color(0.32, 0.27, 0.19, 0.9)
	style.border_width_top = 2
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)

	build_buttons[TowerTypes.Kind.LANTERN_POST] = _build_button(row, TowerTypes.Kind.LANTERN_POST,
			_icon(preload("res://art/towers/lantern_post_1.png"), 1, 0), "1")
	build_buttons[TowerTypes.Kind.FOG_BELLOWS] = _build_button(row, TowerTypes.Kind.FOG_BELLOWS,
			_icon(FogBellows.ART, FogBellows.FRAMES, 0), "2")
	build_buttons[TowerTypes.Kind.SPIKE_BARRICADE] = _build_button(row, TowerTypes.Kind.SPIKE_BARRICADE,
			_icon(Barricade.ART, 2, 0), "3")

	row.add_child(_gap())
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(150, 0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(mid)
	picked_label = _label("", 12, Color("a9b09a"))
	mid.add_child(picked_label)
	var ups := HBoxContainer.new()
	ups.add_theme_constant_override("separation", 6)
	mid.add_child(ups)
	upgrade_btn = _button("Upgrade  [U]", 14)
	upgrade_btn.pressed.connect(func() -> void: upgrade_pressed.emit(false))
	ups.add_child(upgrade_btn)
	fork_btn = _button("Burner  [Shift+U]", 14)
	fork_btn.pressed.connect(func() -> void: upgrade_pressed.emit(true))
	ups.add_child(fork_btn)

	row.add_child(_gap())
	fog_add_btn = _fog_button(row, "Add fog\n[F]", 1,
			"Hold the left button to paint fog on the map, to try out how it drifts and\nwhat it does. [ and ] change the brush size.")
	fog_clear_btn = _fog_button(row, "Clear fog\n[X]", -1,
			"Hold the left button to wipe the fog away. [ and ] change the brush size.")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var small := GridContainer.new()  # the four small switches, two by two
	small.columns = 2
	small.add_theme_constant_override("h_separation", 4)
	small.add_theme_constant_override("v_separation", 4)
	row.add_child(small)
	guide_btn = _button("Guide  [H]", 11)
	guide_btn.toggle_mode = true
	guide_btn.tooltip_text = "How the fog, the towers and Charlie work"
	guide_btn.toggled.connect(func(on: bool) -> void: guide_toggled.emit(on))
	small.add_child(guide_btn)
	fog_btn = _button("Fog guide  [G]", 11)
	fog_btn.toggle_mode = true
	fog_btn.tooltip_text = "Shows how thick the fog is under the mouse and what it does"
	fog_btn.toggled.connect(func(on: bool) -> void: fog_guide_toggled.emit(on))
	small.add_child(fog_btn)
	pause_btn = _button("Pause  [Space]", 11)
	pause_btn.toggle_mode = true
	pause_btn.toggled.connect(func(on: bool) -> void: pause_toggled.emit(on))
	small.add_child(pause_btn)
	speed_btn = _button("Speed x4  [T]", 11)
	speed_btn.toggle_mode = true
	speed_btn.toggled.connect(func(on: bool) -> void: speed_toggled.emit(on))
	small.add_child(speed_btn)
	start_btn = _button("Start night\n[Enter]", 15)
	start_btn.custom_minimum_size = Vector2(120, 0)
	start_btn.add_theme_color_override("font_color", Color("f0d49a"))
	start_btn.pressed.connect(func() -> void: start_pressed.emit())
	row.add_child(start_btn)


func _heading(row: HBoxContainer, text: String) -> void:
	var l := _label(text, 12, Color("8f977f"))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)


func _gap() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(12, 0)
	return c


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("d8d2b8"))
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.10, 0.13, 0.11), "hover": Color(0.16, 0.20, 0.15),
				"pressed": Color(0.30, 0.25, 0.14), "hover_pressed": Color(0.34, 0.28, 0.16),
				"disabled": Color(0.07, 0.08, 0.08)}[state]
		s.border_color = Color(0.42, 0.36, 0.24) if state != "disabled" else Color(0.2, 0.2, 0.18)
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.set_content_margin_all(6 if size > 11 else 3)
		b.add_theme_stylebox_override(state, s)
	return b


## One frame of a tower's art, shrunk to ICON px tall, as a button icon (the art itself,
## only cut and scaled).
func _icon(tex: Texture2D, frames: int, frame: int, tall := ICON) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width() / frames
	var cut := img.get_region(Rect2i(w * frame, 0, w, img.get_height()))
	var k := tall / cut.get_height()
	cut.resize(maxi(1, int(cut.get_width() * k)), int(tall), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(cut)


func _build_button(row: HBoxContainer, kind: int, icon: Texture2D, key: String) -> Button:
	var b := _button("%s  [%s]\n%s" % [TowerTypes.KIND_NAMES[kind], key, TowerTypes.COST_TEXT[kind].replace(", then", "\n+")], 12)
	b.icon = icon
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, H - 14)
	b.tooltip_text = Guide.TOWERS[kind]
	b.pressed.connect(func() -> void: build_pressed.emit(kind))
	row.add_child(b)
	return b


## Lights up the button of what is being built, and the picked post's upgrade buttons.
func show_state(building: bool, kind: int, picked: Tower, why_up: String, why_fork: String,
		running_night: bool, lost: bool, paused: bool, fast: bool) -> void:
	for k in build_buttons:
		build_buttons[k].set_pressed_no_signal(building and k == kind)
	if picked == null:
		picked_label.text = "Click a Lantern Post\nto see it and upgrade it"
		upgrade_btn.visible = false
		fork_btn.visible = false
	else:
		var nxt := TowerTypes.next_stage(picked.stage)
		picked_label.text = "%s\nreach %.1f tiles, %d damage every %.1f s" % [
				TowerTypes.STAGE_NAMES[picked.stage], picked.reach(), int(picked.stats.damage), picked.stats.every]
		upgrade_btn.visible = nxt >= 0
		if nxt >= 0:
			upgrade_btn.text = "%s  (%d Scrap)  [U]" % [TowerTypes.STAGE_NAMES[nxt], TowerTypes.UPGRADE_SCRAP[nxt]]
			upgrade_btn.disabled = why_up != ""
			upgrade_btn.tooltip_text = why_up
		var fork := TowerTypes.next_stage(picked.stage, true)
		fork_btn.visible = fork >= 0 and fork != nxt
		if fork_btn.visible:
			fork_btn.text = "%s  (%d Scrap)  [Shift+U]" % [TowerTypes.STAGE_NAMES[fork], TowerTypes.UPGRADE_SCRAP[fork]]
			fork_btn.disabled = why_fork != ""
			fork_btn.tooltip_text = why_fork
	start_btn.disabled = running_night
	start_btn.text = "Try again\n[Enter]" if lost else ("Night running" if running_night else "Start night\n[Enter]")
	pause_btn.set_pressed_no_signal(paused)
	speed_btn.set_pressed_no_signal(fast)


## A fog brush button, with a puff of the fog's own art as its icon.
func _fog_button(row: HBoxContainer, text: String, mode: int, tip: String) -> Button:
	var b := _button(text, 13)
	b.icon = _icon(preload("res://art/fog/fog_puff_2.png"), 1, 0, 24.0)
	b.toggle_mode = true
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0, H - 14)
	if mode < 0:
		b.modulate = Color(0.75, 0.8, 0.85)
	b.pressed.connect(func() -> void: brush_pressed.emit(mode))
	row.add_child(b)
	return b


func show_brush(mode: int) -> void:
	fog_add_btn.set_pressed_no_signal(mode > 0)
	fog_clear_btn.set_pressed_no_signal(mode < 0)
