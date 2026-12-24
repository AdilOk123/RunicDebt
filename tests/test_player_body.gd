extends "res://tests/test_case.gd"

const SolidMap: GDScript = preload("res://sim/solid_map.gd")
const PlayerBody: GDScript = preload("res://sim/player_body.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const FLOOR_Y: int = 50

var _settings: PlayerSettings = load("res://game/player/player_settings.tres")


func test_runs_and_stops() -> void:
	var body: PlayerBody = _standing_body(_empty_map())
	_hold(body, 1.0, 30)
	check_near(body.speed_x, _settings.run_speed, 0.01, "полная скорость")
	_hold(body, 0.0, 10)
	check_equal(body.speed_x, 0.0, "остановился")
	check(body.on_floor, "бежит по земле")


func test_jump_height_matches_settings() -> void:
	check_near(_jump_height(60), _settings.jump_height, 2.0, "полный прыжок")
	var short: float = _jump_height(1)
	check(short > 8.0 and short < _settings.jump_height * 0.5, "короткий прыжок ниже: %s" % short)


func test_late_jump_works_only_briefly() -> void:
	var allowed: int = roundi(_settings.late_jump_time * PlayerBody.TICKS_PER_SECOND)
	check(_jumps_after_leaving_edge(allowed - 1), "сразу после края прыгает")
	check(not _jumps_after_leaving_edge(allowed + 1), "позже уже не прыгает")


func test_early_press_jumps_on_landing() -> void:
	var body: PlayerBody = PlayerBody.new(_empty_map(), _settings, 200.0, 200.0)
	var jumped: bool = false
	while not body.on_floor and body.y + _settings.body_height < FLOOR_Y * 8 - 30:
		body.step(0.0, false, false)
	body.step(0.0, true, true)
	check(not body.on_floor, "нажали ещё в воздухе")
	for tick: int in 8:
		body.step(0.0, false, true)
		jumped = jumped or body.just_jumped
	check(jumped, "прыгнул после приземления")


func test_no_double_jump() -> void:
	var body: PlayerBody = _standing_body(_empty_map())
	body.step(0.0, true, true)
	_hold(body, 0.0, 10)
	body.step(0.0, true, true)
	check(not body.just_jumped, "второй прыжок в воздухе")


func test_wall_stops() -> void:
	var map: SolidMap = _empty_map()
	_fill(map, 40, 30, 41, FLOOR_Y)
	var body: PlayerBody = _standing_body(map)
	_hold(body, 1.0, 120)
	check_equal(body.x, 40.0 * 8 - _settings.body_width, "вплотную к стене")


func test_walks_small_steps_both_ways() -> void:
	var map: SolidMap = _empty_map()
	for i: int in 6:
		_fill(map, 34 + i * 2, FLOOR_Y - 1 - i, 58 - i * 2, FLOOR_Y - i)
	var body: PlayerBody = _standing_body(map)
	var highest: float = body.y
	var ticks_in_air: int = 0
	for tick: int in 90:
		body.step(1.0, false, false)
		highest = minf(highest, body.y)
		ticks_in_air += 0 if body.on_floor else 1
	check_equal(highest, (FLOOR_Y - 6) * 8.0 - _settings.body_height, "забежал наверх")
	check(body.x > 58 * 8, "сбежал с другой стороны")
	check_equal(ticks_in_air, 0, "шагов в воздухе")


func test_head_slides_around_corner() -> void:
	var map: SolidMap = _empty_map()
	_fill(map, 20, FLOOR_Y - 10, 26, FLOOR_Y - 9)
	var body: PlayerBody = PlayerBody.new(
		map, _settings, 26 * 8 - 5.0, FLOOR_Y * 8 - _settings.body_height)
	body.step(0.0, false, false)
	body.step(0.0, true, true)
	_hold(body, 0.0, 15)
	check(body.y + _settings.body_height < (FLOOR_Y - 10) * 8, "прыгнул мимо угла")


## Случайные кнопки в настоящей комнате: не застревает в стенах, путь повторяется.
func test_random_input_in_real_room() -> void:
	var room: RoomData = load("res://game/rooms/first_room.tres")
	for run_seed: int in 10:
		var first: Vector3 = _random_run(room, run_seed)
		check(first == _random_run(room, run_seed), "путь не повторился, сид %d" % run_seed)


func _random_run(room: RoomData, run_seed: int) -> Vector3:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = run_seed
	var map: SolidMap = room.build_solid_map()
	var start: Vector2 = room.start_point()
	var body: PlayerBody = PlayerBody.new(map, _settings, start.x, start.y - _settings.body_height)
	var stuck_ticks: int = 0
	var move: float = 0.0
	var held: bool = false
	for tick: int in 1200:
		if random.randf() < 0.05:
			move = random.randf_range(-1.5, 1.5)
		var pressed: bool = random.randf() < 0.1
		held = pressed or held and random.randf() < 0.9
		body.step(move, pressed, held)
		if not map.is_free(body.x, body.y, _settings.body_width, _settings.body_height):
			stuck_ticks += 1
	check_equal(stuck_ticks, 0, "шагов внутри стены, сид %d" % run_seed)
	return Vector3(body.x, body.y, body.speed_y)


func _empty_map() -> SolidMap:
	var map: SolidMap = SolidMap.new(80, 60)
	_fill(map, 0, FLOOR_Y, 80, 60)
	return map


func _fill(map: SolidMap, from_x: int, from_y: int, to_x: int, to_y: int) -> void:
	for y: int in range(from_y, to_y):
		for x: int in range(from_x, to_x):
			map.solid[y * map.width + x] = 1


func _standing_body(map: SolidMap) -> PlayerBody:
	var body: PlayerBody = PlayerBody.new(
		map, _settings, 200.0, FLOOR_Y * 8 - _settings.body_height)
	body.step(0.0, false, false)
	check(body.on_floor, "стоит на земле")
	return body


func _hold(body: PlayerBody, move: float, ticks: int) -> void:
	for tick: int in ticks:
		body.step(move, false, true)


func _jump_height(held_ticks: int) -> float:
	var body: PlayerBody = _standing_body(_empty_map())
	var highest: float = body.y
	var ground: float = body.y
	for tick: int in 60:
		body.step(0.0, tick == 0, tick < held_ticks)
		highest = minf(highest, body.y)
	return ground - highest


func _jumps_after_leaving_edge(ticks: int) -> bool:
	var map: SolidMap = SolidMap.new(80, 60)
	_fill(map, 0, 30, 30, 32)
	var body: PlayerBody = PlayerBody.new(map, _settings, 200.0, 30 * 8 - _settings.body_height)
	while body.x < 30 * 8:
		body.step(1.0, false, false)
	while body.on_floor:
		body.step(1.0, false, false)
	for tick: int in ticks - 1:
		body.step(1.0, false, false)
	body.step(1.0, true, true)
	return body.just_jumped
