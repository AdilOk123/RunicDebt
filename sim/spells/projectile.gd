extends RefCounted
## Летящий сгусток тепла или движения. Несёт ровно столько, сколько забрали у источника.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
## Шаг проверки столкновений, вдвое мельче клетки.
const PROBE: float = 4.0

var position: Vector2
var direction: Vector2
var essence: Rune.Essence
var speed: float
var energy: int
var blast_cells: float
var push_speed: float
var damage: int
## Как далеко жар ранит, в точках экрана, и с какой скоростью отбрасывает.
var hurt_reach: float
var heat_push: float
## Кто выстрелил: null означает мага, иначе враг.
var owner: RefCounted
var bounces_left: int
var landed: bool = false
## Где отскочил, для прицела и искр.
var turns: PackedVector2Array = []

## Если маг стреляет из-под воды, сначала даём снаряду из неё вылететь.
var _was_outside_liquid: bool = false


func _init(
	start: Vector2, aim: Vector2, form: Rune, what: Rune.Essence, carried: int, bounces: int
) -> void:
	position = start
	direction = aim.normalized()
	essence = what
	speed = form.speed
	energy = carried
	blast_cells = form.reach(what)
	push_speed = form.push_speed
	damage = form.heat_damage
	hurt_reach = maxf(blast_cells, form.hurt_cells) * CellWorld.CELL
	heat_push = form.heat_push
	bounces_left = bounces


## Летит на расстояние distance. При ударе останавливается, landed становится true.
## targets: тела, в которые можно попасть.
func fly(world: CellWorld, distance: float, targets: Array[Rect2]) -> void:
	while distance > 0.0 and not landed:
		var part: float = minf(distance, PROBE)
		distance -= part
		var next: Vector2 = position + direction * part
		if _is_solid(world, next):
			if bounces_left > 0:
				bounces_left -= 1
				_bounce(world, next)
				continue
			position = next
			landed = true
			return
		position = next
		for target: Rect2 in targets:
			if target.has_point(position):
				landed = true
				return
		var cell: Vector2i = Vector2i((position / CellWorld.CELL).floor())
		if world.is_liquid(cell.x, cell.y):
			landed = _was_outside_liquid
		else:
			_was_outside_liquid = true


## Отдаёт всё, что несёт, клеткам вокруг места удара.
func burst(world: CellWorld) -> void:
	var cell: Vector2i = Vector2i((position / CellWorld.CELL).floor())
	if essence == Rune.Essence.HEAT:
		world.add_energy(cell, blast_cells, energy)
	else:
		world.push(world.cells_around(cell, blast_cells), energy,
			ceili(blast_cells * 2.0), Vector2(cell), Vector2.ZERO)
	energy = 0


func _bounce(world: CellWorld, blocked: Vector2) -> void:
	turns.append(position)
	var side_blocked: bool = _is_solid(world, Vector2(blocked.x, position.y))
	var top_blocked: bool = _is_solid(world, Vector2(position.x, blocked.y))
	if side_blocked or not top_blocked:
		direction.x = -direction.x
	if top_blocked or not side_blocked:
		direction.y = -direction.y


func _is_solid(world: CellWorld, point: Vector2) -> bool:
	var cell: Vector2i = Vector2i((point / CellWorld.CELL).floor())
	return world.is_solid(cell.x, cell.y)
