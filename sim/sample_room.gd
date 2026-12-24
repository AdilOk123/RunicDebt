extends RefCounted
## Пробная комната для замеров: полки, вода сверху, горящее дерево.
## Картинка одна и та же для любого размера сетки, меняется только мелкость клеток.

const CellGrid: GDScript = preload("res://sim/cell_grid.gd")
const WOOD_FUEL: int = 4000 * CellGrid.DEGREE
const ROOM_HEAT: int = 20 * CellGrid.DEGREE


static func build(width: int, height: int, room_seed: int) -> CellGrid:
	var grid: CellGrid = CellGrid.new(width, height, ROOM_HEAT)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = room_seed
	for shelf: int in 8:
		var left: float = random.randf_range(0.02, 0.7)
		var top: float = 0.35 + 0.075 * shelf
		_fill(grid, Rect2(left, top, random.randf_range(0.12, 0.28), 0.02), CellGrid.STONE)
		# На каждой полке дрова, нижний ряд уже горит.
		_fill(grid, Rect2(left + 0.02, top - 0.04, 0.09, 0.04), CellGrid.WOOD)
		_fill(grid, Rect2(left + 0.02, top - 0.015, 0.09, 0.015), CellGrid.FIRE)
	_fill(grid, Rect2(0.05, 0.05, 0.9, 0.22), CellGrid.WATER)
	return grid


static func _fill(grid: CellGrid, area: Rect2, kind: int) -> void:
	var from_x: int = maxi(1, roundi(area.position.x * grid.width))
	var from_y: int = maxi(1, roundi(area.position.y * grid.height))
	var to_x: int = mini(grid.width - 1, maxi(from_x + 1, roundi(area.end.x * grid.width)))
	var to_y: int = mini(grid.height - 1, maxi(from_y + 1, roundi(area.end.y * grid.height)))
	var burns: bool = kind == CellGrid.WOOD or kind == CellGrid.FIRE
	for y: int in range(from_y, to_y):
		for x: int in range(from_x, to_x):
			var warmth: int = CellGrid.IGNITE_AT if kind == CellGrid.FIRE else ROOM_HEAT
			grid.put(x, y, kind, warmth, WOOD_FUEL if burns else 0)
