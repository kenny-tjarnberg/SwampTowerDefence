class_name UiKit
## Shared bits for the HUD: plain placeholder panels that turn into the art thread's
## pieces as soon as their files land in art/hud/ (same name, see docs/hud_art.md).
## Code only lays out, scales and cuts art; the plain panels are UI boxes, not drawings.

const INK := Color("f1e4c2")    ## parchment, like the art's labels
const DIM := Color("bfae8c")    ## faded parchment
const GOLD := Color("f6cf73")   ## lantern gold
const OUTLINE := Color("1c120a") ## the wood's darkest brown
const FONT := preload("res://art/ui/fonts/im_fell_english.ttf")


## IM Fell's figures are old-style (a 1 reads like an I, a 0 like an o), so the HUD's
## counts use the engine's plain font, which has lining figures.
static func number_font() -> Font:
	return ThemeDB.get_default_theme().default_font if ThemeDB.get_default_theme().default_font else ThemeDB.fallback_font


static func numbers(l: Control) -> void:
	l.add_theme_font_override("font", number_font())
const BG := Color(0.05, 0.08, 0.08, 0.9)
const EDGE := Color(0.36, 0.31, 0.21)
const HUD_DIR := "res://art/hud/"


## The art piece `name` as a 9-slice box (corners of `margin` px keep their size), or a
## plain dark box until that art exists.
static func box(name: String, margin := 12, bg := BG, edge := EDGE, radius := 6, pad := 8.0) -> StyleBox:
	var path := HUD_DIR + name + ".png"
	if ResourceLoader.exists(path):
		var s := StyleBoxTexture.new()
		s.texture = load(path)
		s.set_texture_margin_all(margin)
		s.set_content_margin_all(pad)
		return s
	var f := StyleBoxFlat.new()
	f.bg_color = bg
	f.border_color = edge
	f.set_border_width_all(2)
	f.set_corner_radius_all(radius)
	f.set_content_margin_all(pad)
	return f


## The art piece `name` if it exists, else `fallback` (may be null).
static func tex(name: String, fallback: Texture2D = null) -> Texture2D:
	var path := HUD_DIR + name + ".png"
	return load(path) if ResourceLoader.exists(path) else fallback


static func label(text: String, size: int, color := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A button skinned from art/hud/<skin>_normal/_hover/_pressed/_disabled.png, or plain
## boxes until those exist.
static func button(text: String, size: int, skin: String, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.5))
	var looks := {
		"normal": [Color(0.13, 0.15, 0.12), EDGE],
		"hover": [Color(0.19, 0.21, 0.15), Color(0.62, 0.52, 0.3)],
		"pressed": [Color(0.26, 0.22, 0.12), GOLD],
		"disabled": [Color(0.08, 0.09, 0.08), Color(0.22, 0.22, 0.2)],
	}
	for state in looks:
		var s := box("%s_%s" % [skin, state], 10, looks[state][0], looks[state][1], 5, 4.0)
		if skin == "menu_row":
			s.content_margin_left = 16   # clear of the row's iron bracket
		b.add_theme_stylebox_override(state, s)
	b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))
	return b


## One frame of a sheet, shrunk to `tall` px, as an icon (the art itself, only cut and
## scaled).
static func icon(sheet: Texture2D, hframes: int, frame: int, tall: float, vframes := 1) -> Texture2D:
	var img := sheet.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width() / hframes
	var h := img.get_height() / vframes
	var cut := img.get_region(Rect2i(w * frame, 0, w, h))
	var used := cut.get_used_rect()  # trim the empty margin round the figure
	if used.size.x > 0:
		cut = cut.get_region(used)
	var k := tall / cut.get_height()
	cut.resize(maxi(1, int(cut.get_width() * k)), int(tall), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(cut)


static func tower_icon(_kind: int, tall: float) -> Texture2D:
	return icon(load("res://art/hud/icon_tower_%s.png" % String(TowerTypes.KIND_NAMES[_kind]).to_snake_case()), 1, 0, tall)


## The game's text look (owner: "the text and stuff doesnt really fit into the new HUD
## assets"): IM Fell English, the serif SwampGame uses, in parchment with a dark wood
## outline. Set on the root window, so every panel, button and tooltip takes it.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 4)
	t.set_color("default_color", "RichTextLabel", INK)
	t.set_color("font_outline_color", "RichTextLabel", OUTLINE)
	t.set_constant("outline_size", "RichTextLabel", 3)
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.11, 0.07, 0.04, 0.95)
	tip.border_color = Color(0.45, 0.33, 0.18)
	tip.set_border_width_all(2)
	tip.set_corner_radius_all(3)
	tip.set_content_margin_all(8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


## A big plain panel in the art's colours: dark wood and a brass edge (the 9-slice
## frames are drawn for small panels and smear when stretched this far).
static func big_panel(pad := 24.0) -> StyleBox:
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.13, 0.08, 0.05, 0.96)
	fs.border_color = Color(0.52, 0.38, 0.2)
	fs.set_border_width_all(3)
	fs.set_corner_radius_all(4)
	fs.set_content_margin_all(pad)
	return fs
