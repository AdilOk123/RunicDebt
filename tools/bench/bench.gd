extends Control
## Замер скорости симуляции клеток. Обычный запуск: tools\bench.cmd
## Один шаг симуляции на кадр, на экране видно ту же сетку, которую меряем.

const CellGrid: GDScript = preload("res://sim/cell_grid.gd")
const SampleRoom: GDScript = preload("res://sim/sample_room.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(80, 45), Vector2i(160, 90), Vector2i(240, 135), Vector2i(320, 180), Vector2i(480, 270),
]
const WARMUP_TICKS: int = 30
const MEASURED_TICKS: int = 300
const ROOM_SEED: int = 1

@onready var _picture: TextureRect = $Picture
@onready var _label: Label = $Label

var _size_index: int = -1
var _grid: CellGrid
var _texture: ImageTexture
var _step_usec: PackedInt64Array = []
var _draw_usec: PackedInt64Array = []


func _ready() -> void:
	print("Процессор: %s, потоков %d" % [OS.get_processor_name(), OS.get_processor_count()])
	print("Сборка: %s" % ("отладочная" if OS.is_debug_build() else "выпускная"))
	print("Время в миллисекундах, %d шагов на каждый размер" % MEASURED_TICKS)
	print("сетка | клеток | среднее | 99% шагов не дольше | худший | передача картинки")
	_next_size()


func _process(_delta: float) -> void:
	if _grid == null:
		return
	var started: int = Time.get_ticks_usec()
	_grid.step()
	var stepped: int = Time.get_ticks_usec()
	_texture.update(_make_image())
	var drawn: int = Time.get_ticks_usec()
	if _grid.tick <= WARMUP_TICKS:
		return
	_step_usec.append(stepped - started)
	_draw_usec.append(drawn - stepped)
	if _step_usec.size() == MEASURED_TICKS:
		_print_result()
		_next_size()


func _next_size() -> void:
	_size_index += 1
	if _size_index == SIZES.size():
		_grid = null
		print("ЗАМЕР ГОТОВ (done)")
		get_tree().quit()
		return
	var grid_size: Vector2i = SIZES[_size_index]
	_grid = SampleRoom.build(grid_size.x, grid_size.y, ROOM_SEED)
	_texture = ImageTexture.create_from_image(_make_image())
	_picture.texture = _texture
	_label.text = "Замер %d из %d: сетка %d × %d" % [
		_size_index + 1, SIZES.size(), grid_size.x, grid_size.y]
	_step_usec.clear()
	_draw_usec.clear()


## Номера материалов уходят в видеокарту как есть, цвет выбирает шейдер.
func _make_image() -> Image:
	return Image.create_from_data(
		_grid.width, _grid.height, false, Image.FORMAT_R8, _grid.material)


func _print_result() -> void:
	_step_usec.sort()
	_draw_usec.sort()
	print("%d×%d | %d | %.2f | %.2f | %.2f | %.2f" % [
		_grid.width, _grid.height, _grid.width * _grid.height, _average_msec(_step_usec),
		_step_usec[int(MEASURED_TICKS * 0.99) - 1] / 1000.0,
		_step_usec[MEASURED_TICKS - 1] / 1000.0, _average_msec(_draw_usec),
	])


func _average_msec(values: PackedInt64Array) -> float:
	var total: int = 0
	for value: int in values:
		total += value
	return total / 1000.0 / values.size()
