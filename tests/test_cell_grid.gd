extends "res://tests/test_case.gd"

const CellGrid: GDScript = preload("res://sim/cell_grid.gd")
const SampleRoom: GDScript = preload("res://sim/sample_room.gd")
const WATER_KINDS: PackedByteArray = [CellGrid.WATER, CellGrid.ICE, CellGrid.STEAM]


func test_energy_and_water_are_conserved() -> void:
	for room_seed: int in 5:
		var grid: CellGrid = SampleRoom.build(64, 36, room_seed)
		var energy: int = grid.total_energy()
		var water: int = grid.count_of(WATER_KINDS)
		var stone: int = grid.count_of([CellGrid.STONE])
		check(water > 0, "в комнате должна быть вода")
		for tick: int in 400:
			grid.step()
		check_equal(grid.total_energy(), energy, "энергия, сид %d" % room_seed)
		check_equal(grid.count_of(WATER_KINDS), water, "количество воды, сид %d" % room_seed)
		check_equal(grid.count_of([CellGrid.STONE]), stone, "количество камня, сид %d" % room_seed)


func test_same_seed_gives_same_result() -> void:
	var first: CellGrid = SampleRoom.build(64, 36, 7)
	var second: CellGrid = SampleRoom.build(64, 36, 7)
	for tick: int in 200:
		first.step()
		second.step()
	check(first.material == second.material, "материалы разошлись")
	check(first.heat == second.heat, "тепло разошлось")


func test_water_falls_to_floor() -> void:
	var grid: CellGrid = CellGrid.new(9, 9)
	grid.put(4, 1, CellGrid.WATER, 20 * CellGrid.DEGREE)
	for tick: int in 6:
		grid.step()
	check_equal(grid.material.slice(7 * 9, 8 * 9).count(CellGrid.WATER), 1, "вода на полу")


func test_heat_changes_water() -> void:
	check_equal(_after_one_step(CellGrid.WATER, 500), CellGrid.STEAM, "горячая вода")
	check_equal(_after_one_step(CellGrid.WATER, -50), CellGrid.ICE, "холодная вода")
	check_equal(_after_one_step(CellGrid.ICE, 90), CellGrid.WATER, "тёплый лёд")
	check_equal(_after_one_step(CellGrid.STEAM, 20), CellGrid.WATER, "остывший пар")


func test_wood_burns_out_and_heats_room() -> void:
	var grid: CellGrid = CellGrid.new(9, 9)
	grid.put(4, 7, CellGrid.WOOD, 400 * CellGrid.DEGREE, 500 * CellGrid.DEGREE)
	var heat_before: int = _sum(grid.heat)
	grid.step()
	check_equal(grid.material[7 * 9 + 4], CellGrid.FIRE, "дерево загорелось")
	for tick: int in 40:
		grid.step()
	check_equal(grid.material[7 * 9 + 4], CellGrid.EMPTY, "дерево сгорело")
	check_equal(_sum(grid.heat) - heat_before, 500 * CellGrid.DEGREE, "всё топливо стало теплом")


func _after_one_step(kind: int, degrees: int) -> int:
	var grid: CellGrid = CellGrid.new(3, 3, degrees * CellGrid.DEGREE)
	grid.put(1, 1, kind, degrees * CellGrid.DEGREE)
	grid.step()
	return grid.material[4]


func _sum(values: PackedInt32Array) -> int:
	var total: int = 0
	for value: int in values:
		total += value
	return total
