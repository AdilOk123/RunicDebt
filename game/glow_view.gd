extends Node2D
## Мягкое свечение поверх мира. Складывается с цветом под ним, поэтому похоже на свет.
## Кто хочет светиться, каждый кадр вызывает add(), а перед этим один раз start_frame().

const SIZE: int = 64

var _texture: GradientTexture2D = GradientTexture2D.new()
var _places: PackedVector2Array = []
var _radii: PackedFloat32Array = []
var _colors: PackedColorArray = []


func _ready() -> void:
	var gradient: Gradient = Gradient.new()
	gradient.offsets = [0.0, 0.25, 0.6, 1.0]
	gradient.colors = [Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)]
	_texture.gradient = gradient
	_texture.width = SIZE
	_texture.height = SIZE
	_texture.fill = GradientTexture2D.FILL_RADIAL
	_texture.fill_from = Vector2(0.5, 0.5)
	_texture.fill_to = Vector2(1.0, 0.5)
	var blending: CanvasItemMaterial = CanvasItemMaterial.new()
	blending.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = blending


func start_frame() -> void:
	_places.clear()
	_radii.clear()
	_colors.clear()
	queue_redraw()


func add(place: Vector2, radius: float, color: Color) -> void:
	_places.append(place)
	_radii.append(radius)
	_colors.append(color)


func _draw() -> void:
	for n: int in _places.size():
		draw_texture_rect(_texture, Rect2(
			_places[n] - Vector2.ONE * _radii[n], Vector2.ONE * _radii[n] * 2.0), false, _colors[n])
