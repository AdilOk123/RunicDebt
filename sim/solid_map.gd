extends RefCounted
## Какие клетки твёрдые. Всё за краем карты тоже твёрдое, выпасть нельзя.
## Размеры и координаты в точках экрана, одна клетка CELL × CELL.

const CELL: int = 8

var width: int
var height: int
var solid: PackedByteArray


func _init(map_width: int, map_height: int) -> void:
	width = map_width
	height = map_height
	solid.resize(width * height)


func is_solid(cell_x: int, cell_y: int) -> bool:
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return true
	return solid[cell_y * width + cell_x] != 0


## Свободен ли прямоугольник. Касание края клетки столкновением не считается.
func is_free(left: float, top: float, box_width: float, box_height: float) -> bool:
	for cell_y: int in range(floori(top / CELL), ceili((top + box_height) / CELL)):
		for cell_x: int in range(floori(left / CELL), ceili((left + box_width) / CELL)):
			if is_solid(cell_x, cell_y):
				return false
	return true
