extends RefCounted
## Пробная симуляция клеток для замера скорости (этап 0).
## Не знает про графику. Одинаковое начало всегда даёт одинаковый результат.
##
## Закон долга: heat + fuel в сумме не меняются. Тепло целочисленное,
## поэтому равенство точное, без ошибок округления.

enum { EMPTY, STONE, WOOD, FIRE, WATER, ICE, STEAM }

## Единиц тепла в одном градусе.
const DEGREE: int = 16
const FREEZE_AT: int = 0
const MELT_AT: int = 4 * DEGREE
const CONDENSE_AT: int = 80 * DEGREE
const BOIL_AT: int = 100 * DEGREE
const IGNITE_AT: int = 250 * DEGREE
const BURN_PER_TICK: int = 30 * DEGREE
## Как хорошо материал проводит тепло, от 0 до 64. Порядок как в enum.
const CONDUCTIVITY: PackedByteArray = [6, 24, 10, 40, 32, 32, 8]

var width: int
var height: int
var material: PackedByteArray
var heat: PackedInt32Array
var fuel: PackedInt32Array
var tick: int = 0

## Когда клетка двигалась в последний раз, чтобы не двигать её дважды за шаг.
var _moved: PackedByteArray


func _init(grid_width: int, grid_height: int, start_heat: int = 20 * DEGREE) -> void:
	width = grid_width
	height = grid_height
	var count: int = width * height
	material.resize(count)
	heat.resize(count)
	heat.fill(start_heat)
	fuel.resize(count)
	_moved.resize(count)
	# Каменная рамка: внутренние клетки могут не проверять край карты.
	for x: int in width:
		material[x] = STONE
		material[count - 1 - x] = STONE
	for y: int in height:
		material[y * width] = STONE
		material[y * width + width - 1] = STONE


func step() -> void:
	tick += 1
	_spread_heat()
	_react_and_move()


func _spread_heat() -> void:
	var w: int = width
	for y: int in height - 1:
		var row: int = y * w
		for i: int in range(row, row + w - 1):
			var here: int = heat[i]
			var conductivity: int = CONDUCTIVITY[material[i]]
			var difference: int = here - heat[i + 1]
			if difference != 0:
				var flow: int = difference * (conductivity + CONDUCTIVITY[material[i + 1]]) / 512
				here -= flow
				heat[i + 1] += flow
			difference = here - heat[i + w]
			if difference != 0:
				var flow: int = difference * (conductivity + CONDUCTIVITY[material[i + w]]) / 512
				here -= flow
				heat[i + w] += flow
			heat[i] = here


func _react_and_move() -> void:
	var w: int = width
	var mark: int = tick % 255 + 1
	var side: int = 1 if tick % 2 == 0 else -1
	for y: int in range(height - 2, 0, -1):
		var row: int = y * w
		for i: int in range(row + 1, row + w - 1):
			var kind: int = material[i]
			if kind <= STONE or _moved[i] == mark:
				continue
			var warmth: int = heat[i]
			if kind == WATER:
				if warmth >= BOIL_AT:
					material[i] = STEAM
				elif warmth <= FREEZE_AT:
					material[i] = ICE
				else:
					_flow(i, w, side, mark)
			elif kind == FIRE:
				var burned: int = mini(fuel[i], BURN_PER_TICK)
				fuel[i] -= burned
				heat[i] = warmth + burned
				if fuel[i] == 0:
					material[i] = EMPTY
			elif kind == STEAM:
				if warmth < CONDENSE_AT:
					material[i] = WATER
				else:
					_flow(i, -w, side, mark)
			elif kind == WOOD:
				if warmth >= IGNITE_AT:
					material[i] = FIRE
			elif warmth >= MELT_AT:
				material[i] = WATER


## Сдвигает клетку: прямо, наискосок или вбок. ahead равен w (вниз) или -w (вверх).
func _flow(i: int, ahead: int, side: int, mark: int) -> void:
	var target: int = i + ahead
	if material[target] != EMPTY:
		target = i + ahead + side
		if material[target] != EMPTY:
			target = i + ahead - side
			if material[target] != EMPTY:
				target = i + side
				if material[target] != EMPTY:
					target = i - side
					if material[target] != EMPTY:
						return
	# Тепло едет вместе с веществом, воздух уходит на его место.
	var kind: int = material[i]
	var warmth: int = heat[i]
	material[i] = EMPTY
	heat[i] = heat[target]
	material[target] = kind
	heat[target] = warmth
	_moved[target] = mark


func put(x: int, y: int, kind: int, cell_heat: int, cell_fuel: int = 0) -> void:
	var i: int = y * width + x
	material[i] = kind
	heat[i] = cell_heat
	fuel[i] = cell_fuel


func count_of(kinds: PackedByteArray) -> int:
	var total: int = 0
	for kind: int in kinds:
		total += material.count(kind)
	return total


func total_energy() -> int:
	var total: int = 0
	for i: int in heat.size():
		total += heat[i] + fuel[i]
	return total
