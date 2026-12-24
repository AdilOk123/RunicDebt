extends Resource
## Комната, нарисованная буквами: один знак равен одной клетке.
## Буквы материалов записаны в game/materials/materials.tres,
## P место появления героя (левая нижняя клетка).

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const START_LETTER: String = "P"

@export_multiline var map: String


func build_world(materials: MaterialSet) -> CellWorld:
	var rows: PackedStringArray = _rows()
	var world: CellWorld = CellWorld.new(rows[0].length(), rows.size(), materials)
	for y: int in range(1, world.height - 1):
		for x: int in range(1, world.width - 1):
			var letter: String = rows[y][x]
			if letter == START_LETTER:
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


func _rows() -> PackedStringArray:
	return map.strip_edges().split("\n")
