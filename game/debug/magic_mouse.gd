extends Node2D
## Инструмент разработчика для проверки мира. В сборку для игроков не попадает.
## Включается и выключается клавишей F1.
## Левая кнопка греет, правая морозит, 8 льёт воду, 9 ставит дерево.
## Закон долга не соблюдает: берёт тепло и вещество из ниоткуда.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const RADIUS_CELLS: int = 3
const DEGREES_PER_SECOND: float = 200.0
const COLDEST: float = -60.0
const HOTTEST: float = 700.0

var _label: Label = Label.new()
var _world: CellWorld
var _cell: Vector2i


func _ready() -> void:
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color(0.07, 0.08, 0.11))
	add_child(_label)
	hide()


func setup(world: CellWorld) -> void:
	_world = world


func _physics_process(delta: float) -> void:
	if not visible:
		return
	_cell = Vector2i((get_global_mouse_position() / CellWorld.CELL).floor())
	var heating: float = Input.get_axis("debug_cool", "debug_heat")
	for y: int in range(_cell.y - RADIUS_CELLS, _cell.y + RADIUS_CELLS + 1):
		for x: int in range(_cell.x - RADIUS_CELLS, _cell.x + RADIUS_CELLS + 1):
			if not _is_inside(x, y) or Vector2(_cell).distance_to(Vector2(x, y)) > RADIUS_CELLS + 0.3:
				continue
			if heating != 0.0:
				var degrees: float = _world.degrees_at(x, y) + heating * DEGREES_PER_SECOND * delta
				_world.heat[y * _world.width + x] = MaterialSet.to_units(
					clampf(degrees, COLDEST, HOTTEST))
			if Input.is_action_pressed("debug_water"):
				_place(x, y, &"water")
			elif Input.is_action_pressed("debug_wood"):
				_place(x, y, &"wood")


func _process(_delta: float) -> void:
	queue_redraw()
	_label.visible = _is_inside(_cell.x, _cell.y)
	if _label.visible:
		var kind: int = _world.material[_cell.y * _world.width + _cell.x]
		_label.position = get_global_mouse_position() + Vector2(30, -34)
		_label.text = "%s, %d°" % [
			_world.materials.types[kind].title, roundi(_world.degrees_at(_cell.x, _cell.y))]


func _draw() -> void:
	draw_arc(get_global_mouse_position(), (RADIUS_CELLS + 0.5) * CellWorld.CELL,
		0.0, TAU, 32, Color(1, 1, 1, 0.5), 1.5)


func _place(x: int, y: int, id: StringName) -> void:
	if _world.material[y * _world.width + x] == CellWorld.EMPTY \
			and not _world.keep_open.has_point(Vector2i(x, y)):
		_world.put(x, y, _world.materials.index_of(id))


func _is_inside(x: int, y: int) -> bool:
	return x > 0 and y > 0 and x < _world.width - 1 and y < _world.height - 1
