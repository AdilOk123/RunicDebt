extends RefCounted
## Движение героя по клеткам. Не знает про графику и кнопки.
## Один вызов step() равен 1/60 секунды. Одинаковый ввод даёт одинаковый путь.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const TICKS_PER_SECOND: int = 60
const TICK: float = 1.0 / TICKS_PER_SECOND

## Левый верхний угол тела.
var x: float
var y: float
var speed_x: float = 0.0
var speed_y: float = 0.0
var on_floor: bool = false
## Замёрзший маг бежит медленнее, 1 означает обычную скорость.
var run_scale: float = 1.0

## Что случилось за последний шаг, для анимации и звука.
var just_jumped: bool = false
## Скорость удара о землю, 0 если приземления не было.
var landing_speed: float = 0.0
## Скорость удара о стену, 0 если удара не было.
var crash_speed: float = 0.0
## На сколько точек подняло (минус) или опустило ступенькой.
var step_shift: float = 0.0

var _world: CellWorld
var _settings: PlayerSettings
var _late_jump_ticks: int = 0
var _early_jump_ticks: int = 0
var _rising_from_jump: bool = false
var _in_water: float = 0.0


func _init(world: CellWorld, settings: PlayerSettings, start_x: float, start_y: float) -> void:
	_world = world
	_settings = settings
	x = start_x
	y = start_y


## Толчок извне: взрыв движения или отдача.
func push(velocity: Vector2) -> void:
	speed_x += velocity.x
	# Толчок вверх гасит падение, иначе в полёте он почти незаметен.
	speed_y = minf(speed_y, 0.0) + velocity.y if velocity.y < 0.0 else speed_y + velocity.y
	if velocity.y < 0.0:
		on_floor = false
		_late_jump_ticks = 0
	_rising_from_jump = false


## Какая часть тела в воде, от 0 до 1.
func in_water() -> float:
	return _in_water


## move от -1 (влево) до 1 (вправо).
func step(move: float, jump_pressed: bool, jump_held: bool) -> void:
	just_jumped = false
	landing_speed = 0.0
	crash_speed = 0.0
	step_shift = 0.0
	_in_water = _world.liquid_share(x, y, _settings.body_width, _settings.body_height)
	if _in_water >= _settings.swim_share:
		_late_jump_ticks = maxi(1, _late_jump_ticks)
	_update_run(clampf(move, -1.0, 1.0))
	_update_jump(jump_pressed, jump_held)
	var fall_distance: float = _update_gravity()
	var was_on_floor: bool = on_floor
	_move_sideways(speed_x * TICK)
	if was_on_floor and not just_jumped:
		_stick_to_steps()
	_move_vertically(fall_distance)
	if on_floor:
		_late_jump_ticks = _to_ticks(_settings.late_jump_time)
		_rising_from_jump = false


func _update_run(move: float) -> void:
	var target: float = move * _settings.run_speed * run_scale * lerpf(1.0, _settings.water_run_scale, _in_water)
	var speeding_up: bool = move != 0.0 and absf(target) >= absf(speed_x) or target * speed_x < 0.0
	var time: float
	if on_floor:
		time = _settings.ground_start_time if speeding_up else _settings.ground_stop_time
	else:
		time = _settings.air_start_time if speeding_up else _settings.air_stop_time
	speed_x = move_toward(speed_x, target, _settings.run_speed / time * TICK)


func _update_jump(jump_pressed: bool, jump_held: bool) -> void:
	_early_jump_ticks = _to_ticks(_settings.early_jump_time) if jump_pressed \
		else maxi(0, _early_jump_ticks - 1)
	if _early_jump_ticks > 0 and _late_jump_ticks > 0:
		speed_y = -_jump_speed() * lerpf(1.0, _settings.water_jump_scale, _in_water)
		on_floor = false
		just_jumped = true
		_rising_from_jump = true
		_early_jump_ticks = 0
		_late_jump_ticks = 0
	else:
		_late_jump_ticks = maxi(0, _late_jump_ticks - 1)
	if _rising_from_jump and not jump_held:
		speed_y = maxf(speed_y, -_jump_speed() * _settings.short_jump_scale)
		_rising_from_jump = false


## Меняет скорость падения и возвращает путь по вертикали за этот шаг.
func _update_gravity() -> float:
	var gravity: float = _jump_speed() / _settings.jump_rise_time
	if speed_y >= 0.0:
		gravity *= _settings.fall_gravity_scale
	var before: float = speed_y
	gravity *= lerpf(1.0, _settings.water_gravity_scale, _in_water)
	var max_fall: float = lerpf(_settings.max_fall_speed, _settings.water_fall_speed, _in_water)
	speed_y = minf(speed_y + gravity * TICK, max_fall)
	return (before + speed_y) * 0.5 * TICK


func _move_sideways(distance: float) -> void:
	var cell: float = CellWorld.CELL
	while distance != 0.0:
		var part: float = clampf(distance, -cell, cell)
		distance -= part
		if _is_free(x + part, y):
			x += part
			continue
		var climb: float = _find_climb(x + part) if on_floor else 0.0
		if climb > 0.0:
			x += part
			y -= climb
			step_shift -= climb
			continue
		if part > 0.0:
			x = (ceilf((x + part + _settings.body_width) / cell) - 1.0) * cell - _settings.body_width
		else:
			x = (floorf((x + part) / cell) + 1.0) * cell
		crash_speed = absf(speed_x)
		speed_x = 0.0
		return


## Высота ступеньки, на которую можно зайти, или 0.
func _find_climb(new_x: float) -> float:
	for cells: int in range(1, _settings.step_cells + 1):
		var climb: float = cells * CellWorld.CELL
		if _is_free(new_x, y - climb) and _is_free(x, y - climb):
			return climb
	return 0.0


## Чтобы герой сбегал по ступенькам, а не слетал с каждой.
func _stick_to_steps() -> void:
	if not _is_free(x, y + 1.0):
		return
	for cells: int in range(1, _settings.step_cells + 1):
		var drop: float = cells * CellWorld.CELL
		if _is_free(x, y + drop) and not _is_free(x, y + drop + 1.0):
			y += drop
			step_shift += drop
			return


func _move_vertically(distance: float) -> void:
	var cell: float = CellWorld.CELL
	var impact: float = speed_y
	var was_on_floor: bool = on_floor
	on_floor = false
	while distance != 0.0:
		var part: float = clampf(distance, -cell, cell)
		distance -= part
		if _is_free(x, y + part):
			y += part
			continue
		if part > 0.0:
			y = (ceilf((y + part + _settings.body_height) / cell) - 1.0) * cell - _settings.body_height
			on_floor = true
			if not was_on_floor:
				landing_speed = impact
		elif _slide_around_corner(y + part):
			y += part
			continue
		else:
			y = (floorf((y + part) / cell) + 1.0) * cell
		speed_y = 0.0
		return


func _slide_around_corner(new_y: float) -> bool:
	for shift: int in range(1, int(_settings.corner_slide) + 1):
		for side: int in [-1, 1]:
			var new_x: float = x + shift * side
			if _is_free(new_x, new_y) and _is_free(new_x, y):
				x = new_x
				return true
	return false


func _is_free(left: float, top: float) -> bool:
	return _world.is_free(left, top, _settings.body_width, _settings.body_height)


func _jump_speed() -> float:
	return 2.0 * _settings.jump_height / _settings.jump_rise_time


func _to_ticks(seconds: float) -> int:
	return roundi(seconds * TICKS_PER_SECOND)
