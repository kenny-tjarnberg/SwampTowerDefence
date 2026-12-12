class_name RunScreens
extends CanvasLayer
## The roguelite screens over the game (owner: "im still not feeling that rougelike"):
##   dawn   pick 1 of 3 relics after every night held, with the Tide's progress
##   end    the Tide is over (held or lost): the Keeper's Marks it paid, line by line
##   lore   spend Marks on the Keeper's Lore, then start a new, stronger Tide
## Plain UI panels; no art is drawn here.

signal relic_chosen(id: String)
signal new_tide

const INK := Color("d8d2b8")
const DIM := Color("a9b09a")
const GOLD := Color("f0d49a")

var lore: Lore
var _dawn: Control
var _end: Control
var _lore: Control
var _dawn_title: Label
var _dawn_sub: Label
var _cards: HBoxContainer
var _owned: Label
var _end_title: Label
var _end_lines: Label
var _lore_marks: Label
var _steps: VBoxContainer


func _init(p_lore: Lore) -> void:
	lore = p_lore
	layer = 10
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.04, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_dawn = _panel()
	_dawn_title = _label(_dawn, "", 34, GOLD)
	_dawn_sub = _label(_dawn, "", 17, DIM)
	_label(_dawn, "Something was dug out of the wreckage. Take one; it lasts this Tide.", 16, INK)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 14)
	_dawn.get_child(0).add_child(_cards)
	_owned = _label(_dawn, "", 14, DIM)
	_end = _panel()
	_end_title = _label(_end, "", 38, GOLD)
	_end_lines = _label(_end, "", 18, INK)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_end.get_child(0).add_child(row)
	row.add_child(_button("Keeper's Lore", 20, show_lore))
	row.add_child(_button("New Tide  (Enter)", 20, func() -> void: new_tide.emit()))
	_lore = _panel()
	_label(_lore, "The Keeper's Lore", 34, GOLD)
	_label(_lore, "Every Tide teaches the Keeper something. Marks spent here stay for good.", 16, DIM)
	_lore_marks = _label(_lore, "", 22, GOLD)
	_steps = VBoxContainer.new()
	_steps.add_theme_constant_override("separation", 8)
	_lore.get_child(0).add_child(_steps)
	var go := _button("Start the new Tide  (Enter)", 20, func() -> void: new_tide.emit())
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_lore.get_child(0).add_child(go)


func _panel() -> Control:
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.visible = false
	add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(640, 0)
	box.add_theme_constant_override("separation", 14)
	centre.add_child(box)
	return centre


func _label(panel: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	panel.get_child(0).add_child(l)
	return l


func _button(text: String, size: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", INK)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.10, 0.13, 0.11), "hover": Color(0.20, 0.22, 0.15),
				"pressed": Color(0.30, 0.25, 0.14), "disabled": Color(0.07, 0.08, 0.08)}[state]
		s.border_color = Color(0.55, 0.46, 0.28) if state != "disabled" else Color(0.2, 0.2, 0.18)
		s.set_border_width_all(1)
		s.set_corner_radius_all(5)
		s.set_content_margin_all(12)
		b.add_theme_stylebox_override(state, s)
	b.pressed.connect(cb)
	return b


func _only(panel: Control) -> void:
	visible = true
	for p in [_dawn, _end, _lore]:
		p.visible = p == panel


func hide_all() -> void:
	visible = false


## Dawn after night `night` was held: three relic cards.
func show_dawn(night: int, tide_nights: int, choices: Array, owned: Array) -> void:
	_dawn_title.text = "Dawn %d  ·  the night is held" % night
	_dawn_sub.text = "Night %d of %d done%s" % [night, tide_nights,
			"  ·  only the last night left" if night == tide_nights - 1 else ""]
	for c in _cards.get_children():
		c.queue_free()
	for id in choices:
		var r: Dictionary = Relics.LIST[id]
		var b := _button("%s\n\n%s" % [r.name, r.text], 16, func() -> void:
			hide_all()
			relic_chosen.emit(id))
		b.custom_minimum_size = Vector2(200, 150)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cards.add_child(b)
	var names: Array[String] = []
	for id in owned:
		names.append(Relics.LIST[id].name)
	_owned.text = ("Relics this Tide: " + ", ".join(names)) if names else ""
	_only(_dawn)


## The Tide is over. `pay` is Lore.pay()'s result, already added to the Marks.
func show_end(won: bool, night: int, kills: int, pay: Dictionary) -> void:
	_end_title.text = "The Tide is held!" if won else "The bog takes the isle"
	var lines: Array[String] = []
	lines.append(("All %d nights held." % night) if won else ("The last window went dark on night %d." % night))
	lines.append("Drowned put down: %d" % kills)
	lines.append("")
	lines.append("Keeper's Marks earned")
	lines.append_array(pay.lines)
	lines.append("Total  +%d   ·   you now have %d" % [pay.marks, lore.marks])
	lines.append("")
	lines.append("Best night so far: %d   ·   Tides played: %d" % [lore.best_night, lore.tides])
	_end_lines.text = "\n".join(lines)
	_only(_end)


func show_lore() -> void:
	_lore_marks.text = "Keeper's Marks: %d" % lore.marks
	for c in _steps.get_children():
		c.queue_free()
	for s in Lore.STEPS:
		var id: String = s.id
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := Label.new()
		l.text = "%s\n%s" % [s.name, s.text]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", INK if not lore.bought.has(id) else DIM)
		row.add_child(l)
		var b: Button
		if lore.bought.has(id):
			b = _button("Learned", 15, func() -> void: pass)
			b.disabled = true
		else:
			b = _button("Learn  (%d Marks)" % s.cost, 15, func() -> void:
				if lore.buy(id):
					lore.save()
					show_lore())
			b.disabled = not lore.can_buy(id)
		b.custom_minimum_size = Vector2(170, 0)
		row.add_child(b)
		_steps.add_child(row)
	_only(_lore)


func showing_dawn() -> bool:
	return visible and _dawn.visible
