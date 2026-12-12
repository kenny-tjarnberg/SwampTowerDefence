class_name Digits
extends HBoxContainer
## A count drawn with the art thread's bone digits (art/hud/digits_bone.png: 0 to 9, each
## 14 x 20), so the HUD's numbers match its frames. Code only cuts the sheet into digits.

const SHEET := preload("res://art/hud/digits_bone.png")
const W := 14
const H := 20

var scale_k := 1.5
var text := "":
	set(v):
		if v == text:
			return
		text = v
		_build()


func _init(k := 1.5) -> void:
	scale_k = k
	add_theme_constant_override("separation", 1)
	alignment = BoxContainer.ALIGNMENT_BEGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _build() -> void:
	for c in get_children():
		c.queue_free()
	for ch in text:
		if not ch.is_valid_int():
			continue
		var a := AtlasTexture.new()
		a.atlas = SHEET
		a.region = Rect2(int(ch) * W, 0, W, H)
		var r := TextureRect.new()
		r.texture = a
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.custom_minimum_size = Vector2(W, H) * scale_k
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
