extends Node2D
## Рисует твёрдые клетки комнаты серыми прямоугольниками.

const SolidMap: GDScript = preload("res://sim/solid_map.gd")
const STONE_COLOR: Color = Color(0.33, 0.35, 0.4)
const EDGE_COLOR: Color = Color(0.5, 0.53, 0.6)
const EDGE_THICKNESS: float = 2.0

var _map: SolidMap


func show_map(map: SolidMap) -> void:
	_map = map
	queue_redraw()


func _draw() -> void:
	if _map == null:
		return
	for y: int in _map.height:
		var x: int = 0
		while x < _map.width:
			var from: int = x
			while x < _map.width and _map.is_solid(x, y):
				x += 1
			if x > from:
				draw_rect(Rect2(Vector2(from, y) * SolidMap.CELL,
					Vector2(x - from, 1) * SolidMap.CELL), STONE_COLOR)
			x += 1
	# Светлая кромка там, где можно стоять.
	for y: int in range(1, _map.height):
		for x: int in _map.width:
			if _map.is_solid(x, y) and not _map.is_solid(x, y - 1):
				draw_rect(Rect2(Vector2(x, y) * SolidMap.CELL,
					Vector2(SolidMap.CELL, EDGE_THICKNESS)), EDGE_COLOR)
