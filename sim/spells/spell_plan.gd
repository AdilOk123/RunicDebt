extends RefCounted
## Что произойдёт при выстреле: у кого и сколько заберём.
## Игрок видит этот план до выстрела, и ровно он потом выполняется.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
const Vitals: GDScript = preload("res://sim/vitals.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")

var essence: Rune.Essence
## Сколько всего нужно, в единицах тепла или движения.
var needed: int = 0
## Клетки мира, у которых берём, и сколько у каждой.
var cells: PackedInt32Array = []
var amounts: PackedInt32Array = []
## Враги, у которых берём, и сколько у каждого.
var enemies: Array[Enemy] = []
var enemy_amounts: PackedInt32Array = []
## Сколько всего заплатят вода и враги.
var from_world: int = 0
## Остаток, который заплатит сам маг.
var from_mage: int = 0
var kills_mage: bool = false
var stuns_mage: bool = false


## Берём у ближайшего источника, пока у него есть что взять. Чего не хватило, платит маг.
static func make(
	world: CellWorld, mage: Vitals, center: Vector2, spell: Spell, around: Array[Enemy]
) -> RefCounted:
	var plan: RefCounted = new()
	plan.essence = spell.essence()
	plan.needed = to_units(spell.form().cost(plan.essence), plan.essence)
	if spell.source().origin == Rune.Origin.WATER:
		plan._take_from_water(world, center, spell.source().reach_cells)
	elif spell.source().origin == Rune.Origin.ENEMY:
		plan._take_from_enemies(around, center, spell.source().reach_cells * CellWorld.CELL)
	plan.from_mage = plan.needed - plan.from_world
	if plan.essence == Rune.Essence.HEAT:
		plan.kills_mage = plan.from_mage >= mage.warmth
	else:
		plan.stuns_mage = plan.from_mage > 0 and plan.from_mage >= mage.vigor
	return plan


static func to_units(amount: float, what: Rune.Essence) -> int:
	if what == Rune.Essence.HEAT:
		return MaterialSet.to_units(amount)
	return roundi(amount * CellWorld.FULL_MOTION)


func execute(world: CellWorld, mage: Vitals) -> void:
	for n: int in cells.size():
		if essence == Rune.Essence.HEAT:
			world.take_heat(cells[n], amounts[n])
		else:
			world.take_motion(cells[n], amounts[n])
	for n: int in enemies.size():
		if essence == Rune.Essence.HEAT:
			enemies[n].vitals.pay_heat(enemy_amounts[n])
		else:
			enemies[n].vitals.pay_motion(enemy_amounts[n])
	if essence == Rune.Essence.HEAT:
		mage.pay_heat(from_mage)
	else:
		mage.pay_motion(from_mage)


func _take_from_water(world: CellWorld, center: Vector2, reach: int) -> void:
	for packed: int in _nearest_water(world, center, reach):
		if from_world == needed:
			break
		var i: int = packed & 0xFFFFF
		var taken: int = mini(_spare(world, i), needed - from_world)
		cells.append(i)
		amounts.append(taken)
		from_world += taken


## Враг отдаёт всё, что у него есть: без тепла замёрзнет, без движения оцепенеет.
func _take_from_enemies(around: Array[Enemy], center: Vector2, reach: float) -> void:
	var near: Array[Enemy] = around.filter(func(enemy: Enemy) -> bool:
		return enemy.is_here() and enemy.center().distance_to(center) <= reach)
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.center().distance_squared_to(center) < b.center().distance_squared_to(center))
	for enemy: Enemy in near:
		var has: int = enemy.vitals.warmth if essence == Rune.Essence.HEAT else enemy.vitals.vigor
		var taken: int = mini(has, needed - from_world)
		if taken > 0:
			enemies.append(enemy)
			enemy_amounts.append(taken)
			from_world += taken


## Сколько клетка может отдать: тепло до замерзания или всё своё движение.
func _spare(world: CellWorld, i: int) -> int:
	if essence == Rune.Essence.HEAT:
		return world.heat[i] - world.materials.cold_at[world.material[i]]
	return world.motion_store[i]


## Клетки, которым есть что отдать, от ближних к дальним.
## В одном числе и расстояние, и номер клетки: так сортировка быстрая и однозначная.
func _nearest_water(world: CellWorld, center: Vector2, reach: int) -> PackedInt64Array:
	var found: PackedInt64Array = []
	var middle: Vector2i = Vector2i((center / CellWorld.CELL).floor())
	var motion: PackedByteArray = world.materials.motion
	for y: int in range(maxi(1, middle.y - reach), mini(world.height - 1, middle.y + reach + 1)):
		var row: int = y * world.width
		for x: int in range(maxi(1, middle.x - reach), mini(world.width - 1, middle.x + reach + 1)):
			if motion[world.material[row + x]] != MaterialType.Motion.FALLS:
				continue
			var distance: int = (x - middle.x) * (x - middle.x) + (y - middle.y) * (y - middle.y)
			if distance <= reach * reach and _spare(world, row + x) > 0:
				found.append(distance << 20 | (row + x))
	found.sort()
	return found
