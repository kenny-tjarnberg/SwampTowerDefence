class_name Hud
extends Control
## The whole in-game HUD (owner: "the HUD is not working ... this should be a bit easy
## and to the point", with three layout references):
##   top middle   lights (lives) | pause, speed | progress, START, count | guide, fog | Glow Dust
##   top left     the night track: a pip a night, leading to the Bloated Captain
##   under it     the boss's health, while he is out
##   bottom       a slim build bar: the three towers, their key and cost
##   at a tile    a small menu to build there, or to upgrade the post standing there
## Placeholder boxes until the art thread's pieces land in art/hud/ (docs/hud_art.md).

signal start_pressed
signal pause_toggled(on: bool)
signal speed_toggled(fast: bool)
signal guide_toggled(on: bool)
signal fog_view_toggled(on: bool)
signal build_pressed(kind: int)       ## a build bar slot: build that kind where you click
signal menu_build(cell: Vector2i, kind: int)
signal menu_upgrade(alt: bool)

const TOP_W := 620.0
const TOP_H := 84.0
const SLOT := 56.0
const PIP := 16.0
const BOSS_PIP := 30.0
const WORDS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]

var _top: PanelContainer
var _lights: Digits
var _dust: Digits
var _marks: Label
var _start: Button
var _count: Label
var _night_bar: ProgressBar
var _pause: Button
var _speed: Button
var _guide: Button
var _fog: Button
var _track: PanelContainer
var _track_text: Label
var _pips: HBoxContainer
var _boss: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _build: PanelContainer
var _slots := {}
var _menu: PanelContainer
var _menu_box: VBoxContainer
var _toast: Label
var _toast_time := 0.0
var _nights := 10


func _init(nights: int) -> void:
	_nights = nights
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	_build_top()
	_build_track()
	_build_boss()
	_build_bar()
	_build_menu()
	_toast = UiKit.label("", 16, UiKit.GOLD)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast)


# --- top middle ---

func _build_top() -> void:
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", UiKit.box("top_panel", 16))
	_top.custom_minimum_size = Vector2(TOP_W, TOP_H)
	add_child(_top)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_top.add_child(row)
	_lights = _counter(row, "icon_lights", null, "Windows still lit: your lives")
	_pause = _small(row, "II", "icon_pause", "Pause  [Space]", func(on: bool) -> void: pause_toggled.emit(on))
	_speed = _small(row, "x4", "icon_speed", "Speed x4  [T]", func(on: bool) -> void: speed_toggled.emit(on))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.custom_minimum_size = Vector2(190, 0)
	row.add_child(mid)
	_night_bar = _bar(Vector2(190, 8), Color("e0b35a"))
	mid.add_child(_night_bar)
	_start = UiKit.button("START", 24, "start_button", Vector2(190, 44))
	_start.tooltip_text = "Start the night  [Enter]"
	_start.pressed.connect(func() -> void: start_pressed.emit())
	mid.add_child(_start)
	_count = UiKit.label("", 14, UiKit.DIM)
	UiKit.numbers(_count)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_count)
	_guide = _small(row, "?", "icon_guide", "Guide  [H]", func(on: bool) -> void: guide_toggled.emit(on))
	_fog = _small(row, "Fog", "icon_fog", "Fog under the mouse  [G]", func(on: bool) -> void: fog_view_toggled.emit(on))
	_dust = _counter(row, "icon_dust", preload("res://art/ui/glow_dust.png"), "Glow Dust: builds and upgrades")


## An icon with a number under it, at an end of the top panel.
func _counter(row: HBoxContainer, art: String, fallback: Texture2D, tip: String) -> Digits:
	var box := HBoxContainer.new()   # icon and number side by side, like the frames' plaques
	box.custom_minimum_size = Vector2(78, 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.tooltip_text = tip
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(box)
	var t := UiKit.tex(art, fallback)
	if t:
		var icon := TextureRect.new()
		icon.texture = t
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(34, 40)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST   # pixel art, kept crisp
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
	else:
		var word := UiKit.label("LIGHTS", 11, UiKit.DIM)
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(word)
	var n := Digits.new(1.5)   # the art thread's bone digits
	n.custom_minimum_size = Vector2(34, 0)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n.text = "0"
	box.add_child(n)
	return n


func _small(row: HBoxContainer, text: String, art: String, tip: String, cb: Callable) -> Button:
	var b := UiKit.button(text, 15, "small_button", Vector2(40, 40))
	var glyph := UiKit.tex(art)
	if glyph:   # the art thread's glyph replaces the placeholder text
		b.text = ""
		b.icon = glyph
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.toggle_mode = true
	b.tooltip_text = tip
	b.toggled.connect(cb)
	row.add_child(b)
	return b


func _bar(size: Vector2, fill: Color) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = size
	p.show_percentage = false
	p.max_value = 1.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.05, 0.05, 0.9)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	p.add_theme_stylebox_override("background", UiKit.box("bar_back", 4, Color(), Color(), 0, 0.0) if UiKit.tex("bar_back") else bg)
	p.add_theme_stylebox_override("fill", UiKit.box("bar_fill", 4, Color(), Color(), 0, 0.0) if UiKit.tex("bar_fill") else fg)
	return p


## Everything the top panel shows. `state` is NightDirector.State.
func show_top(lit: int, dust: int, marks: int, state: int, night: int, done: int, total: int,
		paused: bool, fast: bool) -> void:
	_lights.text = str(lit)
	_dust.text = str(dust)
	_pause.set_pressed_no_signal(paused)
	_speed.set_pressed_no_signal(fast)
	match state:
		NightDirector.State.DUSK:
			_start.text = "START"
			_start.disabled = false
			_night_bar.value = 0.0
			_count.text = "Night %d of %d  ·  Marks %d" % [night, _nights, marks]
		NightDirector.State.NIGHT:
			_start.text = "NIGHT %d" % night
			_start.disabled = true
			_night_bar.value = float(done) / maxf(1.0, total)
			_count.text = "%d / %d drowned  ·  Marks %d" % [done, total, marks]
		_:
			_start.text = "NEW TIDE"
			_start.disabled = false
			_count.text = "Marks %d" % marks


func set_guide(on: bool) -> void:
	_guide.set_pressed_no_signal(on)


func set_fog_view(on: bool) -> void:
	_fog.set_pressed_no_signal(on)


# --- top left: the night track ---

func _build_track() -> void:
	_track = PanelContainer.new()
	_track.add_theme_stylebox_override("panel", UiKit.box("track_panel", 14, UiKit.BG, UiKit.EDGE, 6, 15.0))
	add_child(_track)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_track.add_child(box)
	_track_text = UiKit.label("", 15, UiKit.INK)
	box.add_child(_track_text)
	_pips = HBoxContainer.new()
	_pips.alignment = BoxContainer.ALIGNMENT_BEGIN
	_pips.add_theme_constant_override("separation", 6)
	box.add_child(_pips)
	var boss_icon := UiKit.tex("icon_boss", UiKit.icon(load("res://art/enemies/bloated_sailor.png"), 8, 0, BOSS_PIP - 4, 4))
	for n in range(1, _nights + 1):
		var boss := NightDirector.is_boss_night(n)
		var pip := PanelContainer.new()
		pip.custom_minimum_size = Vector2.ONE * (BOSS_PIP if boss else PIP)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.tooltip_text = "Night %d%s" % [n, ": the Bloated Captain" if boss else ""]
		if boss:
			var t := TextureRect.new()
			t.texture = boss_icon
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip.add_child(t)
		_pips.add_child(pip)


## The pips: nights done, tonight, nights to come; the Captain's nights are big.
func show_track(night: int, state: int) -> void:
	var next_boss := 0
	for n in range(night, _nights + 1):
		if NightDirector.is_boss_night(n):
			next_boss = n
			break
	# in words: the serif's old-style figures read badly at this size
	var head := "Night %s of %s" % [WORDS[mini(night, 10)], WORDS[_nights]]
	if next_boss == night:
		_track_text.text = head + "  ·  the Captain tonight"
	elif next_boss > 0:
		var d := next_boss - night
		_track_text.text = head + "  ·  Captain in %s" % WORDS[d]
	else:
		_track_text.text = head
	for i in _pips.get_child_count():
		var n := i + 1
		var look := "pip_done" if n < night or (n == night and state == NightDirector.State.LOST) \
				else ("pip_now" if n == night else "pip_next")
		var col: Color = {"pip_done": Color("e0b35a"), "pip_now": Color("f6e7b0"), "pip_next": Color(0.2, 0.22, 0.2)}[look]
		var edge: Color = {"pip_done": Color("8a6a2a"), "pip_now": Color("e0b35a"), "pip_next": Color(0.36, 0.34, 0.28)}[look]
		var boss := NightDirector.is_boss_night(n)
		var pip := _pips.get_child(i) as PanelContainer
		pip.add_theme_stylebox_override("panel", UiKit.box(look + ("_boss" if boss else ""), 6,
				col.darkened(0.55) if boss else col, edge, int(pip.custom_minimum_size.x / 2.0), 2.0))


# --- the boss's health ---

func _build_boss() -> void:
	_boss = VBoxContainer.new()
	_boss.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss.add_theme_constant_override("separation", 2)
	_boss.visible = false
	_boss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss)
	_boss_name = UiKit.label("THE BLOATED CAPTAIN", 15, Color("e8a090"))
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_name)
	_boss_bar = _bar(Vector2(320, 12), Color("b04a3a"))
	_boss.add_child(_boss_bar)


func show_boss(on: bool, hp_frac: float) -> void:
	_boss.visible = on
	_boss_bar.value = hp_frac


# --- bottom: the build bar ---

func _build_bar() -> void:
	_build = PanelContainer.new()
	_build.add_theme_stylebox_override("panel", UiKit.box("build_bar", 14, UiKit.BG, UiKit.EDGE, 6, 14.0))
	(_build.get_theme_stylebox("panel") as StyleBox).content_margin_bottom = 19
	add_child(_build)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_build.add_child(row)
	for kind in TowerTypes.Kind.values():
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		row.add_child(col)
		var b := UiKit.button("", 12, "slot", Vector2(SLOT, SLOT))
		b.icon = UiKit.tex("icon_tower_" + TowerTypes.KIND_NAMES[kind].to_snake_case(), UiKit.tower_icon(kind, 40))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.expand_icon = false
		b.toggle_mode = true
		b.tooltip_text = "%s  (%d Glow Dust)\n%s" % [TowerTypes.KIND_NAMES[kind], TowerTypes.cost(kind), Guide.TOWERS[kind]]
		b.pressed.connect(func() -> void: build_pressed.emit(kind))
		col.add_child(b)
		var key := UiKit.label("%d  ·  %d" % [kind + 1, TowerTypes.cost(kind)], 12, UiKit.DIM)
		UiKit.numbers(key)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(key)
		_slots[kind] = [b, key]


func show_building(building: bool, kind: int, dust: int) -> void:
	for k in _slots:
		_slots[k][0].set_pressed_no_signal(building and k == kind)
		_slots[k][1].text = "%d  ·  %d" % [k + 1, TowerTypes.cost(k)]
		_slots[k][1].add_theme_color_override("font_color", UiKit.DIM if dust >= TowerTypes.cost(k) else Color("c06a5a"))


# --- the tile menu ---

func _build_menu() -> void:
	_menu = PanelContainer.new()
	_menu.add_theme_stylebox_override("panel", UiKit.box("menu_panel", 12, UiKit.BG, UiKit.EDGE, 6, 15.0))
	_menu.visible = false
	add_child(_menu)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 4)
	_menu.add_child(_menu_box)


func _menu_clear(title: String) -> void:
	for c in _menu_box.get_children():
		_menu_box.remove_child(c)
		c.queue_free()
	_menu_box.add_child(UiKit.label(title, 15, UiKit.GOLD))


func _menu_show(at: Vector2) -> void:
	_menu.visible = true
	_menu.reset_size()
	var vs := get_viewport_rect().size
	var s := _menu.get_combined_minimum_size()
	_menu.position = Vector2(clampf(at.x + 14, 4, vs.x - s.x - 4), clampf(at.y - s.y / 2.0, 4, vs.y - s.y - 4))


## What can be built on `cell`: one row per kind, greyed with the reason where it can't.
func open_build(at: Vector2, cell: Vector2i, whys: Dictionary) -> void:
	_menu_clear("Build here")
	for kind in whys:
		var why: String = whys[kind]
		var b := UiKit.button("  %s   %d" % [TowerTypes.KIND_NAMES[kind], TowerTypes.cost(kind)], 15, "menu_row", Vector2(230, 40))
		b.icon = UiKit.tower_icon(kind, 30)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = why != ""
		b.tooltip_text = why if why != "" else Guide.TOWERS[kind]
		b.pressed.connect(func() -> void:
			close_menu()
			menu_build.emit(cell, kind))
		_menu_box.add_child(b)
		if why != "":
			var l := UiKit.label("    " + why, 12, Color("c0a090"))
			_menu_box.add_child(l)
	_menu_show(at)


## A post's name and what its upgrades cost; `why_up` / `why_fork` are "" when possible.
func open_tower(at: Vector2, t: Node2D, why_up: String, why_fork: String) -> void:
	if not t is Tower:
		return
	var post := t as Tower
	_menu_clear(TowerTypes.stage_name(post.kind, post.stage))
	_menu_box.add_child(UiKit.label("Reach %.1f   ·   hits %d   ·   every %.1f s" % [post.reach(), int(post.stats.damage * Mods.post_damage), post.stats.every / Mods.post_speed], 13, UiKit.DIM))
	if why_up == "fully upgraded":
		_menu_box.add_child(UiKit.label("Fully upgraded", 13, UiKit.DIM))
	else:
		var forks: Array = [false, true] if post.stage == TowerTypes.Stage.T3 else [false]
		for alt in forks:
			var next := TowerTypes.next_stage(post.stage, alt)
			var why: String = why_fork if alt else why_up
			var b := UiKit.button("  %s   %d" % [TowerTypes.stage_name(post.kind, next), TowerTypes.upgrade_cost(next)], 15,
					"menu_row", Vector2(230, 40))
			b.icon = UiKit.icon(TowerTypes.art(post.kind, next), TowerTypes.SHEET[post.kind].x, 0, 30, TowerTypes.SHEET[post.kind].y)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.disabled = why != ""
			b.tooltip_text = why if why != "" else "Upgrade  [%s]" % ("Shift+U" if alt else "U")
			b.pressed.connect(func() -> void:
				close_menu()
				menu_upgrade.emit(alt))
			_menu_box.add_child(b)
	_menu_show(at)


func close_menu() -> void:
	_menu.visible = false


func menu_open() -> bool:
	return _menu.visible


# --- a line of news over the build bar ---

func say(text: String) -> void:
	_toast.text = text
	_toast_time = 3.5


func _process(delta: float) -> void:
	_toast_time -= delta
	_toast.modulate.a = clampf(_toast_time, 0.0, 1.0)
	_layout()


func _layout() -> void:
	var vs := get_viewport_rect().size
	_top.reset_size()
	_top.position = Vector2((vs.x - _top.size.x) / 2.0, 6)
	_track.reset_size()
	_track.position = Vector2(12, 8)
	_boss.reset_size()
	_boss.position = Vector2((vs.x - _boss.size.x) / 2.0, _top.position.y + _top.size.y + 6)
	_build.reset_size()
	_build.position = Vector2((vs.x - _build.size.x) / 2.0, vs.y - _build.size.y - 6)
	_toast.reset_size()
	_toast.size.x = vs.x
	_toast.position = Vector2(0, _build.position.y - 30)


## The screen-space rect of everything that takes clicks (the map ignores clicks there).
func over_ui(p: Vector2) -> bool:
	for c in [_top, _track, _build, _menu]:
		if c.visible and c.get_global_rect().has_point(p):
			return true
	return false
