extends TextureRect
## Пейзаж заставки. Рисуется вдвое мельче экрана, чтобы точки были как в игре.

const SHADER: Shader = preload("res://game/intro/landscape.gdshader")
const SIZE: Vector2i = Vector2i(640, 360)
## Экранных точек в одной точке пейзажа.
const DOT: float = 2.0
const MIDDLE: Vector2 = Vector2(320.0, 180.0)

var _sheet: ShaderMaterial = ShaderMaterial.new()
var _view: SubViewport = SubViewport.new()
var _camera: Vector2 = MIDDLE
var _zoom: float = 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.shader = SHADER
	_view.size = SIZE
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var paper: ColorRect = ColorRect.new()
	paper.size = SIZE
	paper.material = _sheet
	_view.add_child(paper)
	add_child(_view)
	texture = _view.get_texture()


func look(camera: Vector2, zoom: float) -> void:
	_camera = camera
	_zoom = zoom
	_sheet.set_shader_parameter("camera", camera)
	_sheet.set_shader_parameter("zoom", zoom)


## Имена как в шейдере: life, sun_down, drain, frost, snow.
func set_state(title: StringName, value: float) -> void:
	_sheet.set_shader_parameter(title, value)


## place: где огонёк на экране.
func set_lamp(place: Vector2, strength: float) -> void:
	var at: Vector2 = _camera + (place / DOT - MIDDLE) / _zoom
	_sheet.set_shader_parameter("lamp", Vector3(at.x, at.y, strength))


## Где на экране точка пейзажа.
func to_screen(place: Vector2) -> Vector2:
	return ((place - _camera) * _zoom + MIDDLE) * DOT


## Высота берега в точках пейзажа. Та же формула в шейдере.
static func bank(x: float) -> float:
	return 300.0 + 3.0 * sin(x * 0.02) + 2.0 * sin(x * 0.051)
