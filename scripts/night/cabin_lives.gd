class_name CabinLives
extends RefCounted
## The cabin's lit windows are your lives. A drowned that reaches the cabin snuffs
## the lit window nearest to it; a snuffed window stays dark for the rest of the
## Tide. When the last one goes out, the Keeper's Light dies and the run is lost.

signal window_snuffed(index: int)
signal all_out

## Tile of each window. The prototype cabin is 2 x 2 tiles with one window each.
var window_tiles: Array[Vector2i] = []
var lit: Array[bool] = []


func _init(cabin_tiles: Array[Vector2i] = []) -> void:
	window_tiles = cabin_tiles.duplicate()
	reset()


func reset() -> void:
	lit.clear()
	for i in window_tiles.size():
		lit.append(true)


func lit_count() -> int:
	return lit.count(true)


## Snuff the lit window nearest to `from`. Returns its index, or -1 if none were lit.
func snuff_nearest(from: Vector2i) -> int:
	var best := -1
	var best_d := INF
	for i in window_tiles.size():
		if not lit[i]:
			continue
		var d := Vector2(window_tiles[i] - from).length_squared()
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		lit[best] = false
		window_snuffed.emit(best)
		if lit_count() == 0:
			all_out.emit()
	return best
