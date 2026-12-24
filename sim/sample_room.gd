extends RefCounted
## Случайная комната для замеров и тестов: полки, вода сверху, горящие дрова.
## Картинка похожа для любого размера сетки, меняется только мелкость клеток.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")


static func build(width: int, height: int, room_seed: int, materials: MaterialSet) -> CellWorld:
	var world: CellWorld = CellWorld.new(width, height, materials)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = room_seed
	for shelf: int in 8:
		var left: float = random.randf_range(0.02, 0.7)
		var top: float = 0.35 + 0.075 * shelf
		_fill(world, Rect2(left, top, random.randf_range(0.12, 0.28), 0.02), &"stone")
		# На каждой полке дрова, нижний ряд уже горит.
		_fill(world, Rect2(left + 0.02, top - 0.04, 0.09, 0.04), &"wood")
		_fill(world, Rect2(left + 0.02, top - 0.015, 0.09, 0.015), &"fire")
	_fill(world, Rect2(0.05, 0.05, 0.9, 0.17), &"water")
	_fill(world, Rect2(0.4, 0.22, 0.3, 0.05), &"ice")
	return world


static func _fill(world: CellWorld, area: Rect2, id: StringName) -> void:
	var kind: int = world.materials.index_of(id)
	var from_x: int = maxi(1, roundi(area.position.x * world.width))
	var from_y: int = maxi(1, roundi(area.position.y * world.height))
	var to_x: int = mini(world.width - 1, maxi(from_x + 1, roundi(area.end.x * world.width)))
	var to_y: int = mini(world.height - 1, maxi(from_y + 1, roundi(area.end.y * world.height)))
	for y: int in range(from_y, to_y):
		for x: int in range(from_x, to_x):
			world.put(x, y, kind)
