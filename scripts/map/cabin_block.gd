class_name CabinBlock
extends Node2D
## The Keeper's cabin as a 2.5D block on its 2 x 2 tiles: two visible walls with
## the four windows (your lives), a pitched roof and the Keeper's Light on top.
## Placeholder shapes until the Gemini art. It lives among the drowned in the
## y-sorted layer, so they walk behind and in front of it correctly.
## Its position is the middle of its footprint, on screen.

const WALL_H := 40.0
const ROOF_H := 30.0

var cabin: CabinLives
## Which wall slot each window (index into cabin.lit) is drawn in: [face, along].
## face 0 = lower-left wall, 1 = lower-right wall; along 0..1 across that wall.
var _slots: Array = []


func setup(lives: CabinLives, footprint_centre: Vector2) -> void:
	cabin = lives
	position = Iso.to_screen(footprint_centre)
	# windows on the lower-left wall for the front row of tiles, the rest on the
	# lower-right wall (the cabin's back walls are out of sight)
	var front_y := -1
	for t in cabin.window_tiles:
		front_y = maxi(front_y, t.y)
	var left_n := 0
	var right_n := 0
	for t in cabin.window_tiles:
		if t.y == front_y and left_n < 2:
			_slots.append([0, 0.28 + 0.44 * left_n])
			left_n += 1
		else:
			_slots.append([1, 0.28 + 0.44 * right_n])
			right_n += 1
	cabin.window_snuffed.connect(func(_i: int) -> void: queue_redraw())


func _draw() -> void:
	var top := Iso.to_screen(Vector2(-1, -1))
	var right := Iso.to_screen(Vector2(1, -1))
	var bottom := Iso.to_screen(Vector2(1, 1))
	var left := Iso.to_screen(Vector2(-1, 1))
	var up := Vector2(0, -WALL_H)
	# shadow on the ground
	draw_colored_polygon(PackedVector2Array([top + Vector2(6, 3), right + Vector2(10, 5),
			bottom + Vector2(10, 5), left + Vector2(6, 3)]), Color(0, 0, 0, 0.35))
	# walls
	var wall_l := Color("3b2a1d")
	var wall_r := Color("2c1f15")
	draw_colored_polygon(PackedVector2Array([left, bottom, bottom + up, left + up]), wall_l)
	draw_colored_polygon(PackedVector2Array([bottom, right, right + up, bottom + up]), wall_r)
	for i in 4:  # plank lines
		var h := Vector2(0, -WALL_H * (i + 1) / 5.0)
		draw_line(left + h, bottom + h, wall_l.darkened(0.3), 1.0)
		draw_line(bottom + h, right + h, wall_r.darkened(0.3), 1.0)
	# windows
	var lit_any := false
	for i in _slots.size():
		var lit: bool = cabin.lit[i]
		lit_any = lit_any or lit
		var face: int = _slots[i][0]
		var along: float = _slots[i][1]
		var a := left if face == 0 else bottom
		var b := bottom if face == 0 else right
		var p := a.lerp(b, along) + Vector2(0, -WALL_H * 0.42)
		var dir := (b - a).normalized() * 7.0
		var quad := PackedVector2Array([p - dir + Vector2(0, -8), p + dir + Vector2(0, -8),
				p + dir + Vector2(0, 8), p - dir + Vector2(0, 8)])
		draw_colored_polygon(quad, Color("e0b060") if lit else Color("141110"))
		if lit:
			draw_circle(p, 13.0, Color(1.0, 0.8, 0.4, 0.12))
		draw_polyline(quad + PackedVector2Array([quad[0]]), Color("1e150e"), 1.5)
	# pitched roof: ridge running from upper-left to lower-right
	var ridge_a := Iso.to_screen(Vector2(-1, 0)) + up + Vector2(0, -ROOF_H)
	var ridge_b := Iso.to_screen(Vector2(1, 0)) + up + Vector2(0, -ROOF_H)
	var roof_l := Color("4a3424")
	var roof_r := Color("37271b")
	draw_colored_polygon(PackedVector2Array([left + up, bottom + up, ridge_b, ridge_a]), roof_l)
	draw_colored_polygon(PackedVector2Array([bottom + up, right + up, ridge_b]), roof_r)
	draw_colored_polygon(PackedVector2Array([top + up, right + up, ridge_b, ridge_a]), roof_r.darkened(0.15))
	draw_line(ridge_a, ridge_b, Color("5c4330"), 2.0)
	# the Keeper's Light on the roof: goes out with the last window
	var lamp := ridge_a.lerp(ridge_b, 0.5) + Vector2(0, -8)
	draw_line(lamp + Vector2(0, 8), lamp, Color("1e150e"), 2.0)
	if lit_any:
		draw_circle(lamp, 26.0, Color(1.0, 0.8, 0.4, 0.10))
		draw_circle(lamp, 13.0, Color(1.0, 0.82, 0.45, 0.25))
		draw_circle(lamp, 5.0, Color(1.0, 0.88, 0.55, 0.95))
	else:
		draw_circle(lamp, 4.0, Color("2a2420"))
