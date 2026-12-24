extends RefCounted
## Волна: расходится от мага веером. Тепло отдаёт ближним клеткам, пока не кончится,
## движением толкает воду, а мага отбрасывает назад.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
## Сколько градусов получает каждая клетка. Дерево от этого загорается, вода вскипает.
const HEAT_PER_CELL: int = 250 * MaterialSet.DEGREE
const THROW_CELLS: int = 12

## Все клетки, через которые пройдёт волна, от ближних к дальним.
var fan: PackedInt32Array = []
## Клетки, которым она что-то отдаст, и сколько тепла получит каждая.
var cells: PackedInt32Array = []
var amounts: PackedInt32Array = []
var essence: Rune.Essence
var energy: int
var origin: Vector2
var direction: Vector2


func _init(
	world: CellWorld, start: Vector2, aim: Vector2, form: Rune, what: Rune.Essence, carried: int
) -> void:
	origin = start
	direction = aim.normalized()
	essence = what
	energy = carried
	fan = _find_fan(world, form.reach(what), deg_to_rad(form.half_angle))
	if essence == Rune.Essence.HEAT:
		_share_heat(world)
	else:
		cells = fan


func execute(world: CellWorld) -> void:
	if essence == Rune.Essence.MOTION:
		world.push(cells, energy, THROW_CELLS, origin / CellWorld.CELL, direction)
	else:
		for n: int in cells.size():
			world.heat[cells[n]] += amounts[n]
			energy -= amounts[n]
		if energy > 0:
			# Веер упёрся в стену и не вместил всё тепло: остаток греет место рядом.
			world.add_energy(Vector2i((origin / CellWorld.CELL).floor()), 3.0, energy)
	energy = 0


## Сначала дерево, вода и лёд, потом воздух. Ближние раньше дальних.
func _share_heat(world: CellWorld) -> void:
	var left: int = energy
	for want_air: bool in [false, true]:
		for i: int in fan:
			if left == 0:
				return
			if (world.material[i] == CellWorld.EMPTY) == want_air:
				var given: int = mini(left, HEAT_PER_CELL)
				cells.append(i)
				amounts.append(given)
				left -= given


## Клетки веера, до которых не мешает дотянуться камень, от ближних к дальним.
func _find_fan(world: CellWorld, reach: float, half_angle: float) -> PackedInt32Array:
	var middle: Vector2i = Vector2i((origin / CellWorld.CELL).floor())
	var stone: int = world.materials.index_of(world.materials.wall)
	var found: PackedInt64Array = []
	for i: int in world.cells_around(middle, reach):
		var offset: Vector2 = Vector2(i % world.width, i / world.width) - Vector2(middle)
		if world.material[i] != stone and offset != Vector2.ZERO \
				and absf(offset.angle_to(direction)) <= half_angle \
				and _is_visible(world, middle, offset, stone):
			found.append(int(offset.length_squared()) << 20 | i)
	found.sort()
	var ordered: PackedInt32Array = []
	for packed: int in found:
		ordered.append(packed & 0xFFFFF)
	return ordered


func _is_visible(world: CellWorld, middle: Vector2i, offset: Vector2, stone: int) -> bool:
	var steps: int = ceili(offset.length())
	for n: int in range(1, steps):
		var cell: Vector2i = middle + Vector2i((offset * n / steps).round())
		if world.material[cell.y * world.width + cell.x] == stone:
			return false
	return true
