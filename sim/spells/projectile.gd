extends RefCounted
## Летящий сгусток тепла. Несёт ровно столько, сколько забрали у источника.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
## Шаг проверки столкновений, вдвое мельче клетки.
const PROBE: float = 4.0

var position: Vector2
var direction: Vector2
var speed: float
var energy: int
var blast_cells: float
var landed: bool = false

## Если маг стреляет из-под воды, сначала даём снаряду из неё вылететь.
var _was_outside_liquid: bool = false


func _init(
	start: Vector2, aim: Vector2, flight_speed: float, carried_energy: int, blast: float
) -> void:
	position = start
	direction = aim.normalized()
	speed = flight_speed
	energy = carried_energy
	blast_cells = blast


## Летит на расстояние distance. При ударе останавливается, landed становится true.
func fly(world: CellWorld, distance: float) -> void:
	while distance > 0.0 and not landed:
		var part: float = minf(distance, PROBE)
		distance -= part
		position += direction * part
		var cell: Vector2i = Vector2i((position / CellWorld.CELL).floor())
		if world.is_solid(cell.x, cell.y):
			landed = true
		elif world.is_liquid(cell.x, cell.y):
			landed = _was_outside_liquid
		else:
			_was_outside_liquid = true


## Отдаёт всё тепло клеткам вокруг места удара.
func burst(world: CellWorld) -> void:
	world.add_energy(Vector2i((position / CellWorld.CELL).floor()), blast_cells, energy)
	energy = 0
