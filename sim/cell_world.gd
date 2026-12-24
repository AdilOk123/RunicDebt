extends RefCounted
## Мир из клеток: вода течёт, лёд тает, дерево горит. Не знает про графику.
## Одинаковое начало всегда даёт одинаковый результат.
##
## Закон долга: total_energy() не меняется, пока мир живёт сам по себе.
## Энергия клетки: тепло + топливо + тепло, спрятанное в состоянии (лёд, вода, пар).
## Так же хранится движение: total_motion() не меняется. Его носит с собой вода,
## а камень служит общим запасом: что в него ударило, то он впитал.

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
## Сколько единиц движения в полной клетке воды.
const FULL_MOTION: int = 300
## С меньшим запасом вода не течёт, а висит как студень.
const STILL_BELOW: int = 60
## Какая доля разницы движения переходит к соседней воде за шаг: 1/16.
const MOTION_SHARING: int = 16
## Земля огромна: её запасов хватит на любую игру.
const GROUND_MOTION: int = 1000000 * FULL_MOTION
const GROUND_HEAT: int = 1000000000 * MaterialSet.DEGREE

var width: int
var height: int
var materials: MaterialSet
var material: PackedByteArray = []
var heat: PackedInt32Array = []
var fuel: PackedInt32Array = []
var motion_store: PackedInt32Array = []
## Движение, впитанное камнем.
var ground_motion: int = GROUND_MOTION
## Тепло глубоко под комнатой. Отсюда берёт магия, когда камень рядом уже весь в инее.
var ground_heat: int = GROUND_HEAT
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
	motion_store.resize(count)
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
	var total: int = ground_heat
	for i: int in heat.size():
		total += heat[i] + fuel[i] + materials.stored[material[i]]
	return total


func total_motion() -> int:
	var total: int = ground_motion
	for amount: int in motion_store:
		total += amount
	return total


# --- Магия: только переносит, ничего не создаёт ---

## Забирает движение у клетки воды.
func take_motion(i: int, amount: int) -> void:
	motion_store[i] -= amount


## Толкает жидкость в этих клетках и отдаёт ей движение, остаток впитывает камень.
## away: от какой точки толкать. direction: куда толкать, если волна направленная.
func push(cells: PackedInt32Array, amount: int, distance: int, away: Vector2, direction: Vector2) -> void:
	var order: PackedInt64Array = []
	for i: int in cells:
		if materials.motion[material[i]] == MaterialType.Motion.FALLS:
			var from: Vector2 = Vector2(i % width, i / width) - away
			order.append(int(from.length_squared() * 16.0) << 20 | i)
	order.sort()
	order.reverse()
	var blocked: PackedInt32Array = []
	# Дальние клетки уходят первыми и освобождают место ближним.
	for n: int in order.size():
		var i: int = order[n] & 0xFFFFF
		var given: int = mini(amount / (order.size() - n), FULL_MOTION)
		motion_store[i] += given
		amount -= given
		var way: Vector2 = direction
		if way == Vector2.ZERO:
			way = Vector2(i % width, i / width) - away + Vector2(0.0, -1.5)
		way = way.normalized()
		if not _throw(i, way, distance) and way.y > 0.0:
			blocked.append(i)
	ground_motion += amount
	# Ударили по воде сверху, и вниз ей некуда: плещет вверх. Теперь первыми летят
	# ближние, они и лежат у поверхности.
	blocked.reverse()
	for i: int in blocked:
		var way: Vector2 = direction
		if way == Vector2.ZERO:
			way = Vector2(i % width, i / width) - away
		_throw(i, Vector2(way.x, -way.y).normalized(), distance)


## Возвращает false, если клетке некуда лететь.
func _throw(i: int, way: Vector2, distance: int) -> bool:
	var from: Vector2 = Vector2(i % width, i / width)
	var target: int = i
	for step_count: int in range(1, distance + 1):
		var cell: Vector2i = Vector2i((from + way * step_count).round())
		if cell.x < 1 or cell.y < 1 or cell.x > width - 2 or cell.y > height - 2:
			break
		var next: int = cell.y * width + cell.x
		if next == i:
			continue
		if material[next] != EMPTY:
			break
		target = next
	if target == i:
		return false
	_swap(i, target, 0)
	return true


# --- Вмешательство снаружи: постройка комнаты и отладка. Закон долга не соблюдает ---

func put(cell_x: int, cell_y: int, kind: int) -> void:
	var i: int = cell_y * width + cell_x
	material[i] = kind
	heat[i] = materials.start_heat[kind]
	fuel[i] = materials.fuel[kind]
	motion_store[i] = FULL_MOTION if materials.motion[kind] == MaterialType.Motion.FALLS else 0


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
				_share_motion(i, w)
				if motion_store[i] >= STILL_BELOW:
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


## Вода оживляет соседнюю застывшую воду, отдавая ей часть своего движения.
func _share_motion(i: int, w: int) -> void:
	for next: int in [i + 1, i + w]:
		if motion_store[i] != motion_store[next] \
				and materials.motion[material[next]] == MaterialType.Motion.FALLS:
			var given: int = (motion_store[i] - motion_store[next]) / MOTION_SHARING
			motion_store[i] -= given
			motion_store[next] += given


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
			motion_store[target] = motion_store[i]
			motion_store[i] = 0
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


## Тепло и движение едут вместе с веществом.
func _swap(i: int, target: int, mark: int) -> void:
	var kind: int = material[i]
	var warmth: int = heat[i]
	material[i] = material[target]
	heat[i] = heat[target]
	material[target] = kind
	heat[target] = warmth
	var store: int = motion_store[i]
	motion_store[i] = motion_store[target]
	motion_store[target] = store
	_moved[i] = mark
	_moved[target] = mark
