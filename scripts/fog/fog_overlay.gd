class_name FogOverlay
extends ColorRect
## Shows a FogGrid on screen through shaders/fog_overlay.gdshader. The grid is copied
## into a tiny texture (one pixel per tile) after each simulation step; the shader
## does the rest. Cheap: 192 pixels a step, no per-tile nodes.

const SHADER := preload("res://shaders/fog_overlay.gdshader")

var grid: FogGrid
var tile_px := 48
var _image: Image
var _texture: ImageTexture
var _noise_offset := Vector2.ZERO


func setup(fog: FogGrid, tile_size: int) -> void:
	grid = fog
	tile_px = tile_size
	size = Vector2(fog.width, fog.height) * tile_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image = Image.create(fog.width, fog.height, false, Image.FORMAT_RGBA8)
	_texture = ImageTexture.create_from_image(_image)
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("fog_tex", _texture)
	mat.set_shader_parameter("grid_size", Vector2(fog.width, fog.height))
	mat.set_shader_parameter("tile_px", float(tile_size))
	material = mat
	refresh()


## Copy the grid into the texture. Call after every simulation step.
func refresh() -> void:
	for y in grid.height:
		for x in grid.width:
			var v := grid.get_fog(Vector2i(x, y)) / FogGrid.MAX_FOG
			_image.set_pixel(x, y, Color(v, 0.0, 0.0, 1.0))
	_texture.update(_image)


func _process(delta: float) -> void:
	if grid == null:
		return
	# the wisps drift with the wind, a bit faster than the fog values themselves
	_noise_offset += Vector2(grid.wind_vector()).normalized() * grid.wind_strength * 0.25 * delta
	(material as ShaderMaterial).set_shader_parameter("noise_offset", _noise_offset)
