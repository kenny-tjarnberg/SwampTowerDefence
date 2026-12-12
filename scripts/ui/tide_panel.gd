class_name TidePanel
extends PanelContainer
## Where the run stands, at a glance (owner: "a clearer and more crisp progress bar or
## something, not just plain text placed in nowhere"). Top left, framed like the bars:
##   NIGHT 3 OF 10       a pip per night of the Tide: held, tonight, still to come
##   Wave 2 of 3         what is happening now
##   [=======-----]      tonight's drowned put down (or past) out of all of tonight's
##   WINDOWS  ● ● ● ○    the cabin's windows: lit or dark
## Plain UI shapes and text only; nothing of the world is drawn here.

const GOLD := Color("e9c77f")
const INK := Color("d8d2b8")
const DIM := Color("8f977f")
const DONE := Color(0.80, 0.62, 0.30)
const AHEAD := Color(0.16, 0.19, 0.17)
const DARK := Color(0.10, 0.10, 0.10)

var _night: Label
var _pips: Array[Panel] = []
var _status: Label
var _bar: ProgressBar
var _bar_text: Label
var _windows: HBoxContainer
var _boss: Label
var _boss_bar: ProgressBar
var _t := 0.0


func _init(tide_nights: int) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.07, 0.86)
	style.border_color = Color(0.42, 0.36, 0.24, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(12)
	add_theme_stylebox_override("panel", style)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	add_child(box)
	_night = _label(box, "", 20, GOLD)
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	box.add_child(pips)
	for i in tide_nights:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(20, 9)
		p.tooltip_text = "Night %d" % (i + 1)
		pips.add_child(p)
		_pips.append(p)
	_status = _label(box, "", 15, INK)
	var bar_row := VBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 2)
	box.add_child(bar_row)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(236, 10)
	_bar.add_theme_stylebox_override("background", _flat(AHEAD, 3))
	_bar.add_theme_stylebox_override("fill", _flat(Color(0.62, 0.78, 0.70), 3))
	bar_row.add_child(_bar)
	_bar_text = _label(bar_row, "", 12, DIM)
	_boss = _label(box, "", 14, Color("e28a6a"))
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(236, 8)
	_boss_bar.add_theme_stylebox_override("background", _flat(AHEAD, 3))
	_boss_bar.add_theme_stylebox_override("fill", _flat(Color(0.80, 0.38, 0.28), 3))
	box.add_child(_boss_bar)
	show_boss("", 0.0)
	var wrow := HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 6)
	box.add_child(wrow)
	var wl := _label(wrow, "WINDOWS", 12, DIM)
	wl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_windows = HBoxContainer.new()
	_windows.add_theme_constant_override("separation", 5)
	wrow.add_child(_windows)


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _flat(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	return s


## state: NightDirector.State. lit: an Array[bool] of the cabin's windows.
func show_state(night: int, state: int, wave: int, waves: int, left: int, total: int,
		lit: Array, delta: float) -> void:
	_t += delta
	var over := state == NightDirector.State.LOST
	_night.text = "NIGHT %d  OF  %d" % [mini(night, _pips.size()), _pips.size()]
	var glow := 0.75 + 0.25 * sin(_t * 4.0)
	for i in _pips.size():
		var n := i + 1
		var col := DONE if n < night else AHEAD
		var border := Color.TRANSPARENT
		if n == night and not over:
			col = Color(0.95, 0.80, 0.45, glow) if state == NightDirector.State.NIGHT else Color(0.5, 0.42, 0.25)
			border = GOLD
		_pips[i].add_theme_stylebox_override("panel", _flat(col, 2, border))
	match state:
		NightDirector.State.DUSK:
			_status.text = "Dusk: build, gather, then Start night"
			_bar.value = 0.0
			_bar_text.text = "%d drowned are coming tonight" % NightDirector.enemies_in_night(night)
		NightDirector.State.NIGHT:
			_status.text = "Wave %d of %d" % [wave, waves]
			_bar.max_value = maxi(total, 1)
			_bar.value = total - left
			_bar_text.text = "%d of %d drowned put down or past" % [total - left, total]
		_:
			_status.text = "The Tide is over"
			_bar_text.text = ""
	# window pips, rebuilt only when the count changes
	if _windows.get_child_count() != lit.size():
		for c in _windows.get_children():
			c.queue_free()
		for i in lit.size():
			var p := Panel.new()
			p.custom_minimum_size = Vector2(14, 14)
			_windows.add_child(p)
	for i in mini(lit.size(), _windows.get_child_count()):
		var p: Panel = _windows.get_child(i)
		p.add_theme_stylebox_override("panel", _flat(Color(1.0, 0.78, 0.42) if lit[i] else DARK, 7,
				Color(0.55, 0.46, 0.28)))


## The boss's own bar while it is on the isle ("" hides it); a warning at dusk before.
func show_boss(text: String, hp_frac: float) -> void:
	_boss.visible = text != ""
	_boss.text = text
	_boss_bar.visible = hp_frac > 0.0
	_boss_bar.value = hp_frac * 100.0
