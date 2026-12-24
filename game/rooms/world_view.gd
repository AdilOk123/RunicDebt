extends Node2D
## Показывает мир клеток. Все цвета и свечение считает видеокарта.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")

var _world: CellWorld
var _cells: ImageTexture
var _heat: ImageTexture
var _motion: ImageTexture


func show_world(world: CellWorld) -> void:
	_world = world
	_cells = ImageTexture.create_from_image(_cells_image())
	_heat = ImageTexture.create_from_image(_numbers_image(world.heat))
	_motion = ImageTexture.create_from_image(_numbers_image(world.motion_store))
	var colors: PackedColorArray = []
	var solid: PackedFloat32Array = []
	for type: MaterialType in world.materials.types:
		colors.append(type.color)
		solid.append(1.0 if type.solid else 0.0)
	colors.resize(16)
	solid.resize(16)
	var shader: ShaderMaterial = material
	shader.set_shader_parameter("heat_map", _heat)
	shader.set_shader_parameter("motion_map", _motion)
	shader.set_shader_parameter("still_below", float(CellWorld.STILL_BELOW))
	shader.set_shader_parameter("full_motion", float(CellWorld.FULL_MOTION))
	shader.set_shader_parameter("colors", colors)
	shader.set_shader_parameter("solid", solid)
	shader.set_shader_parameter("units_per_degree", float(MaterialSet.DEGREE))
	shader.set_shader_parameter("fire_kind", world.materials.index_of(&"fire"))
	shader.set_shader_parameter("water_kind", world.materials.index_of(&"water"))
	queue_redraw()


func refresh() -> void:
	_cells.update(_cells_image())
	_heat.update(_numbers_image(_world.heat))
	_motion.update(_numbers_image(_world.motion_store))


func _draw() -> void:
	if _world != null:
		draw_texture_rect(_cells, Rect2(
			Vector2.ZERO, Vector2(_world.width, _world.height) * CellWorld.CELL), false)


func _cells_image() -> Image:
	return Image.create_from_data(
		_world.width, _world.height, false, Image.FORMAT_R8, _world.material)


## Целые числа клеток как картинка: по байту числа в каждом канале.
func _numbers_image(numbers: PackedInt32Array) -> Image:
	return Image.create_from_data(
		_world.width, _world.height, false, Image.FORMAT_RGBA8, numbers.to_byte_array())
