extends Resource
## Комната, нарисованная буквами: один знак равен одной клетке.
## Буквы материалов записаны в game/materials/materials.tres,
## P место появления героя (левая нижняя клетка), E место, где появляются враги.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const START_LETTER: String = "P"
const DOOR_LETTER: String = "E"

@export_multiline var map: String
## Волны врагов по порядку. Одна буква это один враг, буквы записаны в game/enemies/*.tres.
@export var waves: PackedStringArray


func build_world(materials: MaterialSet) -> CellWorld:
	var rows: PackedStringArray = _rows()
	var world: CellWorld = CellWorld.new(rows[0].length(), rows.size(), materials)
	for y: int in range(1, world.height - 1):
		for x: int in range(1, world.width - 1):
			var letter: String = rows[y][x]
			if letter in [START_LETTER, DOOR_LETTER]:
				continue
			var kind: int = materials.index_of_letter(letter)
			if kind < 0:
				push_error("Неизвестный знак «%s» на карте: %d, %d" % [letter, x, y])
			elif kind != CellWorld.EMPTY:
				world.put(x, y, kind)
	return world


## Левый нижний угол места появления, в точках экрана.
func start_point() -> Vector2:
	var rows: PackedStringArray = _rows()
	for y: int in rows.size():
		var x: int = rows[y].find(START_LETTER)
		if x >= 0:
			return Vector2(x, y + 1) * CellWorld.CELL
	push_error("В комнате нет места появления P")
	return Vector2.ZERO


## Места появления врагов: середина низа клетки, в точках экрана.
func doors() -> PackedVector2Array:
	var found: PackedVector2Array = []
	var rows: PackedStringArray = _rows()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == DOOR_LETTER:
				found.append(Vector2(x + 0.5, y + 1.0) * CellWorld.CELL)
	return found


func build_waves(types: Array[EnemyType]) -> Array[Array]:
	var built: Array[Array] = []
	for letters: String in waves:
		var wave: Array = []
		for letter: String in letters:
			var found: Array[EnemyType] = types.filter(
				func(type: EnemyType) -> bool: return type.letter == letter)
			if found.is_empty():
				push_error("Неизвестный враг «%s» в волне" % letter)
			else:
				wave.append(found[0])
		built.append(wave)
	return built


func _rows() -> PackedStringArray:
	return map.strip_edges().split("\n")
