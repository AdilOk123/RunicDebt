extends RefCounted
## Мир из клеток: вода течёт, лёд тает, дерево горит. Не знает про графику.
## Одинаковое начало всегда даёт одинаковый результат.
##
## Закон долга: total_energy() не меняется, пока мир живёт сам по себе.
## Энергия клетки: тепло + топливо + тепло, спрятанное в состоянии (лёд, вода, пар).

const MaterialType: GDScript = preload("res://sim/material_type.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
## Размер клетки в точках экрана.
const CELL: int = 8
const STEPS_PER_SECOND: int = 60
const EMPTY: int = 0
## Как далеко вода за шаг ищет, куда стечь.
const SPREAD_CELLS: int = 6
## Верхний слой время от времени смотрит гораздо дальше, иначе пруд застывает горкой.
const LEVELING_CELLS: int = 80
const LEVELING_EVERY: int = 8
## Делитель проводимости: у двух соседей по 48 за шаг уходит 96/512 разницы.
const CONDUCTION_DIVISOR: int = 512

var width: int
var height: int
var materials: MaterialSet
var material: PackedByteArray = []
var heat: PackedInt32Array = []
var fuel: PackedInt32Array = []
var tick: int = 0
## Клетки, занятые героем: здесь ничего не твердеет, чтобы не замуровать его.
var keep_open: Rect2i = Rect2i()

## Когда клетка двигалась в последний раз, чтобы не двигать её дважды за шаг.
var _moved: PackedByteArray = []


func _init(world_width: int, world_height: int, material_set: MaterialSet) -> void:
	width = world_width
	height = world_height
	materials = material_set
	# Тепло и движение считаются по очереди, каждое 30 раз в секунду.
	materials.prepare(STEPS_PER_SECOND / 2)
	var count: int = width * height
	material.resize(count)
	heat.resize(count)
	heat.fill(materials.start_heat[EMPTY])
	fuel.resize(count)
	_moved.resize(count)
	# Глухая рамка: внутренние клетки могут не проверять край карты.
	var wall: int = materials.index_of(materials.wall)
	for x: int in width:
		put(x, 0, wall)
		put(x, height - 1, wall)
	for y: int in height:
		put(0, y, wall)
		put(width - 1, y, wall)


func step() -> void:
	tick += 1
	if tick % 2 == 1:
		_spread_heat()
	else:
		_react_and_move()


# --- Вопросы к миру ---

## Всё за краем карты твёрдое, выпасть нельзя.
func is_solid(cell_x: int, cell_y: int) -> bool:
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return true
	return materials.solid[material[cell_y * width + cell_x]] != 0


func is_liquid(cell_x: int, cell_y: int) -> bool:
	if cell_x < 0 or cell_y < 0 or cell_x >= width or cell_y >= height:
		return false
	return materials.motion[material[cell_y * width + cell_x]] == MaterialType.Motion.FALLS


## Номера клеток в круге, края карты отсекаются.
func cells_around(middle: Vector2i, radius: float) -> PackedInt32Array:
	var found: PackedInt32Array = []
	var reach: int = ceili(radius)
	for y: int in range(maxi(0, middle.y - reach), mini(height, middle.y + reach + 1)):
		for x: int in range(maxi(0, middle.x - reach), mini(width, middle.x + reach + 1)):
			if Vector2(x - middle.x, y - middle.y).length() <= radius:
				found.append(y * width + x)
	return found


## Раздаёт тепло поровну всем клеткам круга, до последней единицы.
func add_energy(middle: Vector2i, radius: float, amount: int) -> void:
	var cells: PackedInt32Array = cells_around(middle, radius)
	for n: int in cells.size():
		var portion: int = amount / (cells.size() - n)
		heat[cells[n]] += portion
		amount -= portion


## Забирает тепло у клетки. Если она остыла до предела, меняет состояние сразу:
## иначе соседи успеют её подогреть, и пруд замёрзнет дырами.
func take_heat(i: int, amount: int) -> void:
	heat[i] -= amount
	if heat[i] <= materials.cold_at[material[i]]:
		_change(i, materials.cold_into[material[i]])


## Свободен ли прямоугольник в точках экрана. Касание края столкновением не считается.
func is_free(left: float, top: float, box_width: float, box_height: float) -> bool:
	var cells: Rect2i = cells_under(left, top, box_width, box_height)
	for cell_y: int in range(cells.position.y, cells.end.y):
		for cell_x: int in range(cells.position.x, cells.end.x):
			if is_solid(cell_x, cell_y):
				return false
	return true


## Какая доля прямоугольника занята жидкостью, от 0 до 1.
func liquid_share(left: float, top: float, box_width: float, box_height: float) -> float:
	var cells: Rect2i = cells_under(left, top, box_width, box_height)
	var liquid: int = 0
	for cell_y: int in range(maxi(0, cells.position.y), mini(height, cells.end.y)):
		for cell_x: int in range(maxi(0, cells.position.x), mini(width, cells.end.x)):
			if materials.motion[material[cell_y * width + cell_x]] == MaterialType.Motion.FALLS:
				liquid += 1
	return float(liquid) / maxi(1, cells.get_area())


static func cells_under(left: float, top: float, box_width: float, box_height: float) -> Rect2i:
	var from: Vector2i = Vector2i(floori(left / CELL), floori(top / CELL))
	return Rect2i(from, Vector2i(
		ceili((left + box_width) / CELL), ceili((top + box_height) / CELL)) - from)


func degrees_at(cell_x: int, cell_y: int) -> float:
	return float(heat[cell_y * width + cell_x]) / MaterialSet.DEGREE


func count_of(id: StringName) -> int:
	return material.count(materials.index_of(id))


func total_energy() -> int:
	var total: int = 0
	for i: int in heat.size():
		total += heat[i] + fuel[i] + materials.stored[material[i]]
	return total


# --- Вмешательство снаружи: постройка комнаты и отладка. Закон долга не соблюдает ---

func put(cell_x: int, cell_y: int, kind: int) -> void:
	var i: int = cell_y * width + cell_x
	material[i] = kind
	heat[i] = materials.start_heat[kind]
	fuel[i] = materials.fuel[kind]


# --- Жизнь мира ---

func _spread_heat() -> void:
	var w: int = width
	var conductivity: PackedInt32Array = materials.conductivity
	for y: int in height - 1:
		var row: int = y * w
		for i: int in range(row, row + w - 1):
			var here: int = heat[i]
			var conducts: int = conductivity[material[i]]
			var difference: int = here - heat[i + 1]
			if difference != 0:
				var flow: int = difference * (conducts + conductivity[material[i + 1]]) \
					/ CONDUCTION_DIVISOR
				here -= flow
				heat[i + 1] += flow
			difference = here - heat[i + w]
			if difference != 0:
				# Вверх тепло уходит вдвое охотнее, чем вниз: жар поднимается.
				if difference < 0:
					difference *= 2
				var flow: int = difference * (conducts + conductivity[material[i + w]]) \
					/ CONDUCTION_DIVISOR
				here -= flow
				heat[i + w] += flow
			heat[i] = here


func _react_and_move() -> void:
	var w: int = width
	var mark: int = (tick / 2) % 255 + 1
	var side: int = 1 if (tick / 2) % 2 == 0 else -1
	var active: PackedByteArray = materials.active
	var hot_at: PackedInt32Array = materials.hot_at
	var cold_at: PackedInt32Array = materials.cold_at
	var motion: PackedByteArray = materials.motion
	var burn: PackedInt32Array = materials.burn_per_step
	for y: int in range(height - 2, 0, -1):
		var row: int = y * w
		for i: int in range(row + 1, row + w - 1):
			var kind: int = material[i]
			if active[kind] == 0 or _moved[i] == mark:
				continue
			var warmth: int = heat[i]
			if warmth >= hot_at[kind]:
				_change(i, materials.hot_into[kind])
			elif warmth <= cold_at[kind]:
				_change(i, materials.cold_into[kind])
			elif motion[kind] == MaterialType.Motion.FALLS:
				_flow(i, w, side, mark)
			elif motion[kind] == MaterialType.Motion.RISES:
				_flow(i, -w, side, mark)
			elif burn[kind] > 0:
				_burn(i, burn[kind])


func _change(i: int, into: int) -> void:
	var from: int = material[i]
	if materials.solid[into] != 0 and materials.solid[from] == 0 \
			and keep_open.has_point(Vector2i(i % width, i / width)):
		return
	material[i] = into
	heat[i] += materials.stored[from] - materials.stored[into]


## Без воздуха рядом огонь не горит, только остывает. Поэтому вода его тушит.
func _burn(i: int, amount: int) -> void:
	if material[i - 1] != EMPTY and material[i + 1] != EMPTY \
			and material[i - width] != EMPTY and material[i + width] != EMPTY:
		return
	var burned: int = mini(fuel[i], amount)
	fuel[i] -= burned
	heat[i] += burned
	if fuel[i] == 0:
		_change(i, materials.burned_into[material[i]])


## Двигает жидкость вниз (ahead = ширина) или газ вверх (ahead = -ширина).
func _flow(i: int, ahead: int, side: int, mark: int) -> void:
	var kind: int = material[i]
	if _can_enter(kind, material[i + ahead], ahead):
		_swap(i, i + ahead, mark)
	elif _can_enter(kind, material[i + ahead + side], ahead):
		_swap(i, i + ahead + side, mark)
	elif _can_enter(kind, material[i + ahead - side], ahead):
		_swap(i, i + ahead - side, mark)
	else:
		# Вбок течёт, только если там есть куда стечь или сзади давит своё же
		# вещество. Поэтому спокойная вода стоит ровно и не дрожит.
		var pushed: bool = material[i - ahead] == kind
		var reach: int = SPREAD_CELLS
		if not pushed and (i + tick / 2) % LEVELING_EVERY == 0:
			reach = LEVELING_CELLS
		var target: int = _find_way(i, kind, ahead, side, pushed, reach, mark)
		if target == i:
			target = _find_way(i, kind, ahead, -side, pushed, reach, mark)
		if absi(target - i) > 1:
			# Перескок через несколько клеток не должен переносить жар: тепло остаётся на месте.
			material[i] = EMPTY
			material[target] = kind
			_moved[target] = mark
		elif target != i:
			_swap(i, target, mark)


## Воздух, уже вытесненный на этом шаге, второй раз не трогаем: иначе пузырёк жара
## проезжает весь пруд за один шаг, меняясь местами с каждой клеткой воды по очереди.
func _find_way(
	i: int, kind: int, ahead: int, side: int, pushed: bool, reach: int, mark: int
) -> int:
	var reached: int = i
	for distance: int in range(1, reach + 1):
		var next: int = i + side * distance
		if material[next] != EMPTY or _moved[next] == mark:
			break
		reached = next
		if _can_enter(kind, material[next + ahead], ahead):
			return next
	return reached if pushed else i


func _can_enter(kind: int, other: int, ahead: int) -> bool:
	if other == EMPTY:
		return true
	if materials.solid[other] != 0:
		return false
	var heavier: int = materials.density[kind] - materials.density[other]
	return heavier > 0 if ahead > 0 else heavier < 0


## Тепло едет вместе с веществом.
func _swap(i: int, target: int, mark: int) -> void:
	var kind: int = material[i]
	var warmth: int = heat[i]
	material[i] = material[target]
	heat[i] = heat[target]
	material[target] = kind
	heat[target] = warmth
	_moved[i] = mark
	_moved[target] = mark
