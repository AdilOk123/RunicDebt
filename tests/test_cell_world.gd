extends "res://tests/test_case.gd"

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const MaterialType: GDScript = preload("res://sim/material_type.gd")
const SampleRoom: GDScript = preload("res://sim/sample_room.gd")
const MATERIALS: MaterialSet = preload("res://game/materials/materials.tres")


func test_energy_and_water_are_conserved() -> void:
	for room_seed: int in 4:
		var world: CellWorld = SampleRoom.build(64, 36, room_seed, MATERIALS)
		var energy: int = world.total_energy()
		var water: int = _all_water(world)
		var kinds_seen: Dictionary[int, bool] = {}
		check(water > 0, "в комнате должна быть вода")
		for tick: int in 900:
			world.step()
			if tick % 50 == 0:
				for kind: int in MATERIALS.types.size():
					if world.material.has(kind):
						kinds_seen[kind] = true
		check_equal(world.total_energy(), energy, "энергия, сид %d" % room_seed)
		check_equal(_all_water(world), water, "количество воды, сид %d" % room_seed)
		check_equal(kinds_seen.size(), MATERIALS.types.size(), "встретились все материалы")


func test_same_seed_gives_same_result() -> void:
	var first: CellWorld = SampleRoom.build(64, 36, 7, MATERIALS)
	var second: CellWorld = SampleRoom.build(64, 36, 7, MATERIALS)
	for tick: int in 400:
		first.step()
		second.step()
	check(first.material == second.material, "материалы разошлись")
	check(first.heat == second.heat, "тепло разошлось")


func test_materials_data_is_valid() -> void:
	check_equal(MATERIALS.types[0].id, &"empty", "нулевой материал")
	var letters: Dictionary[String, bool] = {}
	for type: MaterialType in MATERIALS.types:
		check(type.letter.length() == 1 and not letters.has(type.letter), "знак на карте: " + type.title)
		letters[type.letter] = true
		check(type.conductivity <= MaterialSet.MAX_CONDUCTIVITY, "проводимость: " + type.title)
		# После превращения клетка не должна тут же превращаться обратно.
		if type.hot_into:
			var into: MaterialType = MATERIALS.types[MATERIALS.index_of(type.hot_into)]
			var after: float = type.hot_at + type.stored_heat - into.stored_heat
			check(not into.cold_into or after > into.cold_at, "туда-обратно от жары: " + type.title)
		if type.cold_into:
			var into: MaterialType = MATERIALS.types[MATERIALS.index_of(type.cold_into)]
			var after: float = type.cold_at + type.stored_heat - into.stored_heat
			check(not into.hot_into or after < into.hot_at, "туда-обратно от холода: " + type.title)


func test_water_becomes_level_and_calm() -> void:
	var world: CellWorld = CellWorld.new(42, 24, MATERIALS)
	_fill(world, Rect2i(1, 3, 6, 20), &"water")
	_steps(world, 900)
	for x: int in range(1, 41):
		check_equal(_id_at(world, x, 22), &"water", "нижний слой в столбце %d" % x)
		check_equal(_id_at(world, x, 21), &"water", "второй слой в столбце %d" % x)
		check_equal(_id_at(world, x, 18), &"empty", "над водой в столбце %d" % x)
	var before: PackedByteArray = world.material.duplicate()
	_steps(world, 60)
	check(world.material == before, "спокойная вода не должна дрожать")


## Жар едет с воздухом не быстрее клетки за шаг, в какую бы сторону ни текла вода.
func test_hot_air_does_not_jump_across_pond() -> void:
	for hot_x: int in [1, 30, 58]:
		var world: CellWorld = CellWorld.new(60, 12, MATERIALS)
		_fill(world, Rect2i(1, 7, 58, 4), &"water")
		world.put(hot_x, 8, CellWorld.EMPTY)
		world.heat[8 * 60 + hot_x] = MaterialSet.to_units(1000)
		_steps(world, 6)
		for x: int in range(1, 59):
			if absi(x - hot_x) > 6:
				for y: int in range(5, 11):
					check(world.degrees_at(x, y) < 25.0, "жар из %d попал в %d, %d" % [hot_x, x, y])


func test_steam_rises_through_water() -> void:
	var world: CellWorld = CellWorld.new(9, 20, MATERIALS)
	_fill(world, Rect2i(1, 8, 7, 11), &"water")
	for i: int in world.heat.size():
		world.heat[i] = MaterialSet.to_units(90)
	world.put(4, 18, MATERIALS.index_of(&"steam"))
	_steps(world, 60)
	check_equal(world.count_of(&"steam"), 1, "пар цел")
	check(world.material.find(MATERIALS.index_of(&"steam")) < 8 * 9, "пар вышел из воды")


func test_heat_changes_state() -> void:
	check_equal(_state_at(&"water", 160), &"steam", "вода при 160°")
	check_equal(_state_at(&"water", 90), &"water", "вода при 90°")
	check_equal(_state_at(&"water", -15), &"ice", "вода при -15°")
	check_equal(_state_at(&"ice", 15), &"water", "лёд при 15°")
	check_equal(_state_at(&"ice", 0), &"ice", "лёд при 0°")
	check_equal(_state_at(&"steam", 50), &"water", "пар при 50°")
	check_equal(_state_at(&"wood", 260), &"fire", "дерево при 260°")
	check_equal(_state_at(&"fire", 100), &"wood", "горящее дерево при 100°")


func test_fire_spreads_and_burns_out() -> void:
	var world: CellWorld = CellWorld.new(30, 20, MATERIALS)
	_fill(world, Rect2i(8, 13, 10, 6), &"wood")
	_fill(world, Rect2i(8, 13, 2, 6), &"fire")
	_steps(world, 60 * 5)
	check(world.count_of(&"wood") < 40, "огонь перекинулся дальше")
	_steps(world, 60 * 35)
	check_equal(world.count_of(&"fire"), 0, "огонь догорел за 40 секунд")
	check(world.count_of(&"wood") <= 6, "дерево почти всё сгорело, осталось %d" % world.count_of(&"wood"))


func test_water_puts_out_fire() -> void:
	var world: CellWorld = CellWorld.new(30, 24, MATERIALS)
	_fill(world, Rect2i(8, 20, 10, 3), &"fire")
	_fill(world, Rect2i(1, 4, 28, 8), &"water")
	_steps(world, 60 * 6)
	check_equal(world.count_of(&"fire"), 0, "горящих клеток")
	check(world.count_of(&"wood") > 0, "часть дерева уцелела")


func test_nothing_hardens_around_player() -> void:
	var world: CellWorld = CellWorld.new(12, 12, MATERIALS)
	_fill(world, Rect2i(1, 1, 10, 10), &"water")
	world.heat.fill(MaterialSet.to_units(-40))
	world.keep_open = Rect2i(4, 4, 3, 5)
	_steps(world, 40)
	for y: int in 12:
		for x: int in 12:
			check(world.is_solid(x, y) != world.keep_open.has_point(Vector2i(x, y)),
				"клетка %d, %d" % [x, y])


func _steps(world: CellWorld, ticks: int) -> void:
	for tick: int in ticks:
		world.step()


func _fill(world: CellWorld, area: Rect2i, id: StringName) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			world.put(x, y, MATERIALS.index_of(id))


func _id_at(world: CellWorld, x: int, y: int) -> StringName:
	return MATERIALS.types[world.material[y * world.width + x]].id


## Состояние единственной клетки, когда вокруг та же температура.
func _state_at(id: StringName, degrees: float) -> StringName:
	var world: CellWorld = CellWorld.new(3, 3, MATERIALS)
	world.put(1, 1, MATERIALS.index_of(id))
	world.heat.fill(MaterialSet.to_units(degrees))
	_steps(world, 2)
	return _id_at(world, 1, 1)


func _all_water(world: CellWorld) -> int:
	return world.count_of(&"water") + world.count_of(&"ice") + world.count_of(&"steam")
