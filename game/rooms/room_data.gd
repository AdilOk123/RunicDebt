extends Resource
## Комната, нарисованная буквами: один знак равен одной клетке.
## # камень, . пусто, P место появления героя (левая нижняя клетка).

const SolidMap: GDScript = preload("res://sim/solid_map.gd")

@export_multiline var map: String


func build_solid_map() -> SolidMap:
	var rows: PackedStringArray = _rows()
	var solid_map: SolidMap = SolidMap.new(rows[0].length(), rows.size())
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "#":
				solid_map.solid[y * solid_map.width + x] = 1
	return solid_map


## Левый нижний угол места появления, в точках экрана.
func start_point() -> Vector2:
	var rows: PackedStringArray = _rows()
	for y: int in rows.size():
		var x: int = rows[y].find("P")
		if x >= 0:
			return Vector2(x, y + 1) * SolidMap.CELL
	push_error("В комнате нет места появления P")
	return Vector2.ZERO


func _rows() -> PackedStringArray:
	return map.strip_edges().split("\n")
