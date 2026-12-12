class_name CabinBlock
extends Node2D
## The Keeper's cabin on its 2 x 2 tiles: the main game's cabin art (art/props/cabin_1.png,
## Gemini, 2x art shown smaller), its three lit windows and a lantern on its porch
## post are your four lives, and the Keeper's Light burns on the chimney. Snuffed
## lives go dark. It lives among the drowned in the y-sorted layer, so they walk
## behind and in front of it correctly.
## Its position is the middle of its footprint, on screen.

const ART := preload("res://art/props/cabin_1.png")
const POLE := preload("res://art/props/folk_lantern_pole.png")
const POLE_LIT := preload("res://art/props/folk_lantern_pole_lit.png")
const SCALE := 0.3
## The bottom middle of the art sits this far from the footprint's middle.
const FOOT := Vector2(0, 40)
## Window centres and sizes on the art, in its own pixels (594 x 461).
const WINDOWS := [Vector2(105, 223), Vector2(215, 281), Vector2(334, 269)]
const WINDOW_SIZE := Vector2(34, 50)
const CHIMNEY := Vector2(205, 22)
## The porch lantern (the fourth life) stands here, from the footprint's middle.
const LANTERN_AT := Vector2(70, 30)

var cabin: CabinLives
## Which light each window (index into cabin.lit) is: 0-2 the art's windows,
## 3 the porch lantern. Nearest-first matches the windows facing the beach.
var _slots: Array[int] = []


func setup(lives: CabinLives, footprint_centre: Vector2) -> void:
	cabin = lives
	position = Iso.to_screen(footprint_centre)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	modulate = IsleMap.NIGHT
	# each window tile gets the light nearest it on the art: the front corner tile the
	# gable window, the left and right tiles their wall windows, the back tile the lantern
	var front := Vector2i(-99, -99)
	for t in cabin.window_tiles:
		if t.x + t.y > front.x + front.y:
			front = t
	for t in cabin.window_tiles:
		if t == front:
			_slots.append(1)
		elif t.x < front.x and t.y == front.y:
			_slots.append(0)
		elif t.y < front.y and t.x == front.x:
			_slots.append(2)
		else:
			_slots.append(3)
	cabin.window_snuffed.connect(func(_i: int) -> void: queue_redraw())


func _draw() -> void:
	var size := Vector2(ART.get_size()) * SCALE
	var origin := (FOOT - Vector2(size.x / 2.0, size.y)).round()
	# shadow on the ground under the deck
	draw_colored_polygon(Iso.ellipse(Vector2(0.15, 0.15), 1.35, 24), Color(0, 0, 0, 0.3))
	draw_texture_rect(ART, Rect2(origin, size), false)
	var lit_any := false
	for i in _slots.size():
		var lit: bool = cabin.lit[i]
		lit_any = lit_any or lit
		var slot := _slots[i]
		if slot < WINDOWS.size():
			var centre: Vector2 = origin + WINDOWS[slot] * SCALE
			if lit:
				draw_circle(centre, 9.0, Color(1.0, 0.8, 0.4, 0.18))
			else:
				var ws := WINDOW_SIZE * SCALE
				draw_rect(Rect2(centre - ws / 2.0, ws), Color(0.05, 0.04, 0.04, 0.92))
		else:
			var pole: Texture2D = POLE_LIT if lit else POLE
			var ps := Vector2(pole.get_size()) * 0.55
			draw_texture_rect(pole, Rect2((LANTERN_AT - Vector2(ps.x / 2.0, ps.y)).round(), ps), false)
	# the Keeper's Light on the chimney: goes out with the last life
	var lamp := origin + CHIMNEY * SCALE + Vector2(0, -6)
	if lit_any:
		draw_circle(lamp, 24.0, Color(1.0, 0.8, 0.4, 0.10))
		draw_circle(lamp, 11.0, Color(1.0, 0.82, 0.45, 0.25))
		draw_circle(lamp, 4.0, Color(1.0, 0.88, 0.55, 0.95))
