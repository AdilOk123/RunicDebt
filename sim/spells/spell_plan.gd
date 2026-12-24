extends RefCounted
## Что произойдёт при выстреле: у кого и сколько тепла заберём.
## Игрок видит этот план до выстрела, и ровно он потом выполняется.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
const Mage: GDScript = preload("res://sim/mage.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")

## Сколько всего нужно, в единицах тепла.
var needed: int = 0
## Клетки мира, у которых берём, и сколько у каждой.
var cells: PackedInt32Array = []
var amounts: PackedInt32Array = []
var from_world: int = 0
## Остаток, который заплатит сам маг.
var from_mage: int = 0
var kills_mage: bool = false


## Берём у ближайшей воды, пока она не замёрзнет. Чего не хватило, платит маг.
static func make(world: CellWorld, mage: Mage, center: Vector2, spell: Spell) -> RefCounted:
	var plan: RefCounted = new()
	plan.needed = MaterialSet.to_units(spell.form().energy)
	for packed: int in _nearest_water(world, center, spell.source().reach_cells):
		if plan.from_world == plan.needed:
			break
		var i: int = packed & 0xFFFFF
		var spare: int = world.heat[i] - world.materials.cold_at[world.material[i]]
		var taken: int = mini(spare, plan.needed - plan.from_world)
		plan.cells.append(i)
		plan.amounts.append(taken)
		plan.from_world += taken
	plan.from_mage = plan.needed - plan.from_world
	plan.kills_mage = plan.from_mage >= mage.warmth
	return plan


func take_energy(world: CellWorld, mage: Mage) -> void:
	for n: int in cells.size():
		world.take_heat(cells[n], amounts[n])
	mage.pay(from_mage)


## Клетки, которым есть что отдать, от ближних к дальним.
## В одном числе и расстояние, и номер клетки: так сортировка быстрая и однозначная.
static func _nearest_water(world: CellWorld, center: Vector2, reach: int) -> PackedInt64Array:
	var found: PackedInt64Array = []
	var middle: Vector2i = Vector2i((center / CellWorld.CELL).floor())
	var motion: PackedByteArray = world.materials.motion
	var cold_at: PackedInt32Array = world.materials.cold_at
	for y: int in range(maxi(1, middle.y - reach), mini(world.height - 1, middle.y + reach + 1)):
		var row: int = y * world.width
		for x: int in range(maxi(1, middle.x - reach), mini(world.width - 1, middle.x + reach + 1)):
			var kind: int = world.material[row + x]
			if motion[kind] != MaterialType.Motion.FALLS or world.heat[row + x] <= cold_at[kind]:
				continue
			var distance: int = (x - middle.x) * (x - middle.x) + (y - middle.y) * (y - middle.y)
			if distance <= reach * reach:
				found.append(distance << 20 | (row + x))
	found.sort()
	return found
