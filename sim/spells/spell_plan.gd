extends RefCounted
## Что произойдёт при выстреле: у кого и сколько заберём.
## Игрок видит этот план до выстрела, и ровно он потом выполняется.
## У самого мага не берём никогда: чего не хватило у источника, даёт земля.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
## До скольких градусов остывает камень. Дальше тепло идёт из глубины.
const COLDEST_STONE: int = -40 * MaterialSet.DEGREE
## Докуда маг дотягивается до камня, в клетках.
const EARTH_REACH: int = 20
## Сколько клеток камня отзывается, когда у земли берут движение. Только для картинки.
const EARTH_SHOWN: int = 60
const LONGEST_REACH: int = 32

## Сдвиги клеток вокруг мага, от ближних к дальним: x и y по очереди. Посчитаны один раз,
## поэтому искать ближний источник быстро: идём по порядку и останавливаемся, когда хватило.
static var _around: PackedInt32Array = _sort_offsets()
## Сколько клеток не дальше n от мага.
static var _count_within: PackedInt32Array = _count_offsets()

var essence: Rune.Essence
## Сколько всего нужно, в единицах тепла или движения.
var needed: int = 0
## Клетки воды, у которых берём, и сколько у каждой.
var cells: PackedInt32Array = []
var amounts: PackedInt32Array = []
## Враги, у которых берём, и сколько у каждого.
var enemies: Array[Enemy] = []
var enemy_amounts: PackedInt32Array = []
## Клетки камня, которые остынут, и сколько тепла даст каждая.
var earth_cells: PackedInt32Array = []
var earth_amounts: PackedInt32Array = []
## Сколько всего заплатят вода и враги.
var from_source: int = 0
## Остаток, который заплатит земля.
var from_earth: int = 0


## Берём у ближайшего источника, пока у него есть что взять. Чего не хватило, даёт земля.
static func make(
	world: CellWorld, center: Vector2, spell: Spell, around: Array[Enemy]
) -> RefCounted:
	var plan: RefCounted = new()
	plan.essence = spell.essence()
	plan.needed = to_units(spell.form().cost(plan.essence), plan.essence)
	var middle: Vector2i = Vector2i((center / CellWorld.CELL).floor())
	if spell.source().origin == Rune.Origin.WATER:
		plan._take_from_water(world, middle, spell.source().reach_cells)
	elif spell.source().origin == Rune.Origin.ENEMY:
		plan._take_from_enemies(around, center, spell.source().reach_cells * CellWorld.CELL)
	plan.from_earth = plan.needed - plan.from_source
	if plan.from_earth > 0:
		plan._take_from_earth(world, middle)
	return plan


static func to_units(amount: float, what: Rune.Essence) -> int:
	if what == Rune.Essence.HEAT:
		return MaterialSet.to_units(amount)
	return roundi(amount * CellWorld.FULL_MOTION)


func execute(world: CellWorld) -> void:
	if essence == Rune.Essence.MOTION:
		for n: int in cells.size():
			world.take_motion(cells[n], amounts[n])
		for n: int in enemies.size():
			enemies[n].vitals.pay_motion(enemy_amounts[n])
		world.ground_motion -= from_earth
		return
	for n: int in cells.size():
		world.take_heat(cells[n], amounts[n])
	for n: int in enemies.size():
		enemies[n].vitals.pay_heat(enemy_amounts[n])
	var from_depth: int = from_earth
	for n: int in earth_cells.size():
		world.take_heat(earth_cells[n], earth_amounts[n])
		from_depth -= earth_amounts[n]
	world.ground_heat -= from_depth


func _take_from_water(world: CellWorld, middle: Vector2i, reach: int) -> void:
	var width: int = world.width
	var height: int = world.height
	var material: PackedByteArray = world.material
	var motion: PackedByteArray = world.materials.motion
	for n: int in _count_within[reach]:
		var x: int = middle.x + _around[n * 2]
		var y: int = middle.y + _around[n * 2 + 1]
		if x < 1 or y < 1 or x > width - 2 or y > height - 2 \
				or motion[material[y * width + x]] != MaterialType.Motion.FALLS:
			continue
		var taken: int = mini(_spare(world, y * width + x), needed - from_source)
		if taken > 0:
			cells.append(y * width + x)
			amounts.append(taken)
			from_source += taken
			if from_source == needed:
				return


## Враг отдаёт всё, что у него есть: без тепла замёрзнет, без движения оцепенеет.
func _take_from_enemies(around: Array[Enemy], center: Vector2, reach: float) -> void:
	var near: Array[Enemy] = around.filter(func(enemy: Enemy) -> bool:
		return enemy.is_here() and enemy.center().distance_to(center) <= reach)
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.center().distance_squared_to(center) < b.center().distance_squared_to(center))
	for enemy: Enemy in near:
		var has: int = enemy.vitals.warmth if essence == Rune.Essence.HEAT else enemy.vitals.vigor
		var taken: int = mini(has, needed - from_source)
		if taken > 0:
			enemies.append(enemy)
			enemy_amounts.append(taken)
			from_source += taken


## Ближний камень остывает до предела, остальное приходит из глубины. Движение даёт вся
## земля сразу, поэтому клетки тогда лишь показывают, откуда оно идёт.
func _take_from_earth(world: CellWorld, middle: Vector2i) -> void:
	var width: int = world.width
	var height: int = world.height
	var material: PackedByteArray = world.material
	var stone: int = world.materials.index_of(world.materials.wall)
	var heat: bool = essence == Rune.Essence.HEAT
	var left: int = from_earth
	for n: int in _count_within[EARTH_REACH]:
		var x: int = middle.x + _around[n * 2]
		var y: int = middle.y + _around[n * 2 + 1]
		if x < 1 or y < 1 or x > width - 2 or y > height - 2 or material[y * width + x] != stone:
			continue
		var taken: int = mini(world.heat[y * width + x] - COLDEST_STONE, left) if heat else 0
		if heat and taken <= 0:
			continue
		earth_cells.append(y * width + x)
		earth_amounts.append(taken)
		left -= taken
		if left == 0 or not heat and earth_cells.size() == EARTH_SHOWN:
			return


## Сколько клетка воды может отдать: тепло до замерзания или всё своё движение.
func _spare(world: CellWorld, i: int) -> int:
	if essence == Rune.Essence.HEAT:
		return world.heat[i] - world.materials.cold_at[world.material[i]]
	return world.motion_store[i]


## Порядок однозначный: одинаковая игра даёт одинаковый результат.
static func _sort_offsets() -> PackedInt32Array:
	var packed: PackedInt64Array = []
	var side: int = LONGEST_REACH * 2 + 1
	for y: int in side:
		for x: int in side:
			var distance: int = (Vector2i(x, y) - Vector2i.ONE * LONGEST_REACH).length_squared()
			if distance <= LONGEST_REACH * LONGEST_REACH:
				packed.append(distance << 20 | (y * side + x))
	packed.sort()
	var sorted: PackedInt32Array = []
	for number: int in packed:
		sorted.append((number & 0xFFFFF) % side - LONGEST_REACH)
		sorted.append((number & 0xFFFFF) / side - LONGEST_REACH)
	return sorted


static func _count_offsets() -> PackedInt32Array:
	var counts: PackedInt32Array = []
	counts.resize(LONGEST_REACH + 1)
	for n: int in _around.size() / 2:
		var distance: int = _around[n * 2] * _around[n * 2] + _around[n * 2 + 1] * _around[n * 2 + 1]
		for reach: int in range(ceili(sqrt(distance)), LONGEST_REACH + 1):
			counts[reach] += 1
	return counts
