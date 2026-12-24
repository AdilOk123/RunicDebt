extends Node2D
## Показывает мир клеток. Цвета, воду, пламя и свет считает видеокарта.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
const LIGHT_SHADER: Shader = preload("res://game/rooms/light.gdshader")
const BACKDROP_SHADER: Shader = preload("res://game/rooms/backdrop.gdshader")
const BACKDROP_SIZE: Vector2i = Vector2i(640, 360)
const MAX_LIGHTS: int = 12
const KINDS: Array[StringName] = [&"stone", &"wood", &"fire", &"water", &"ice", &"steam"]

var _world: CellWorld
var _cells: ImageTexture
var _heat: ImageTexture
var _motion: ImageTexture
var _light_material: ShaderMaterial = ShaderMaterial.new()
var _light_view: SubViewport
var _backdrop_view: SubViewport
var _lights: PackedVector4Array = []
var _light_colors: PackedVector3Array = []


func show_world(world: CellWorld) -> void:
	_world = world
	_cells = ImageTexture.create_from_image(_cells_image())
	_heat = ImageTexture.create_from_image(_numbers_image(world.heat))
	_motion = ImageTexture.create_from_image(_numbers_image(world.motion_store))
	if _light_view == null:
		_light_material.shader = LIGHT_SHADER
		_light_view = _make_view(Vector2i(world.width, world.height), _light_material)
		_light_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var backdrop: ShaderMaterial = ShaderMaterial.new()
		backdrop.shader = BACKDROP_SHADER
		_backdrop_view = _make_view(BACKDROP_SIZE, backdrop)
		_backdrop_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var colors: PackedColorArray = []
	var solid: PackedFloat32Array = []
	for type: MaterialType in world.materials.types:
		colors.append(type.color)
		solid.append(1.0 if type.solid else 0.0)
	colors.resize(16)
	solid.resize(16)
	var shader: ShaderMaterial = material
	for target: ShaderMaterial in [shader, _light_material]:
		target.set_shader_parameter("cell_map", _cells)
		target.set_shader_parameter("heat_map", _heat)
		target.set_shader_parameter("solid", solid)
		target.set_shader_parameter("units_per_degree", float(MaterialSet.DEGREE))
	_light_material.set_shader_parameter("fire_kind", world.materials.index_of(&"fire"))
	shader.set_shader_parameter("motion_map", _motion)
	shader.set_shader_parameter("light_map", _light_view.get_texture())
	shader.set_shader_parameter("backdrop", _backdrop_view.get_texture())
	shader.set_shader_parameter("still_below", float(CellWorld.STILL_BELOW))
	shader.set_shader_parameter("full_motion", float(CellWorld.FULL_MOTION))
	shader.set_shader_parameter("colors", colors)
	for id: StringName in KINDS:
		shader.set_shader_parameter("%s_kind" % id, world.materials.index_of(id))
	queue_redraw()


func refresh() -> void:
	_cells.update(_cells_image())
	_heat.update(_numbers_image(_world.heat))
	_motion.update(_numbers_image(_world.motion_store))


## Огоньки магии и героя. Каждый кадр собираются заново, затем show_lights().
func add_light(place: Vector2, radius: float, color: Color, strength: float) -> void:
	if _lights.size() < MAX_LIGHTS:
		_lights.append(Vector4(place.x, place.y, radius, strength))
		_light_colors.append(Vector3(color.r, color.g, color.b))


func show_lights() -> void:
	var shader: ShaderMaterial = material
	shader.set_shader_parameter("light_count", _lights.size())
	_lights.resize(MAX_LIGHTS)
	_light_colors.resize(MAX_LIGHTS)
	shader.set_shader_parameter("lights", _lights)
	shader.set_shader_parameter("light_colors", _light_colors)
	_lights.clear()
	_light_colors.clear()


func _draw() -> void:
	if _world != null:
		draw_texture_rect(_cells, Rect2(
			Vector2.ZERO, Vector2(_world.width, _world.height) * CellWorld.CELL), false)


## Отдельная маленькая картинка, которую целиком рисует шейдер.
func _make_view(size: Vector2i, shader_material: ShaderMaterial) -> SubViewport:
	var view: SubViewport = SubViewport.new()
	view.size = size
	view.disable_3d = true
	view.transparent_bg = true
	var sheet: ColorRect = ColorRect.new()
	sheet.size = size
	sheet.material = shader_material
	view.add_child(sheet)
	add_child(view)
	return view


func _cells_image() -> Image:
	return Image.create_from_data(
		_world.width, _world.height, false, Image.FORMAT_R8, _world.material)


## Целые числа клеток как картинка: по байту числа в каждом канале.
func _numbers_image(numbers: PackedInt32Array) -> Image:
	return Image.create_from_data(
		_world.width, _world.height, false, Image.FORMAT_RGBA8, numbers.to_byte_array())
