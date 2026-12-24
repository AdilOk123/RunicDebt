extends RefCounted
## Один враг. Ходит тем же телом, что и герой, и живёт на таких же запасах:
## без тепла замерзает насмерть, без движения цепенеет. Случайностей нет.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const PlayerBody: GDScript = preload("res://sim/player_body.gd")
const Vitals: GDScript = preload("res://sim/vitals.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")

enum State { APPEARING, WALKING, PREPARING, ATTACKING, RESTING }

const APPEAR_TIME: float = 1.1
## Удар о стену и о пол, от которого больно брошенному врагу, точек в секунду.
const WALL_SLAM: float = 300.0
const FLOOR_SLAM: float = 650.0
const HARD_SLAM: float = 560.0
const THROW_LIFT: float = 170.0
const THROW_TICKS: int = 12
## Вмёрзший в лёд теряет здоровье раз в столько шагов.
const ICE_HURT_TICKS: int = 60
const LOOK_EVERY: int = 8
const LOOK_STEP: float = 6.0
## За столько до выстрела прицел замирает: от выстрела можно уйти.
const AIM_LOCK_TICKS: int = 14
const JUMP_PAUSE_TICKS: int = 40
const DETOUR_TICKS: int = 80
## С такой доли тела в воде враг только плывёт.
const DEEP: float = 0.3

var type: EnemyType
var vitals: Vitals
var body: PlayerBody
var state: State = State.APPEARING
## Сколько шагов осталось до конца состояния и сколько было всего.
var timer: int = 0
var timer_start: int = 1
var facing: float = -1.0
## Куда смотрит стрелок.
var aim: Vector2 = Vector2.LEFT
## Вмёрз в лёд.
var trapped: bool = false
## Летит от чужого толчка и сам не управляет собой.
var thrown: bool = false
## С какой силой и куда его толкнули на этом шаге.
var last_blow: Vector2 = Vector2.ZERO
## Выстрелил на этом шаге.
var just_shot: bool = false

var _trapped_ticks: int = 0
var _thrown_ticks: int = 0
var _sees: bool = false
var _jump_pause: int = 0
var _detour: int = 0
var _ticks: int = 0


func _init(enemy_type: EnemyType) -> void:
	type = enemy_type
	vitals = Vitals.new(type.body)


## feet: середина низа тела.
func appear(world: CellWorld, feet: Vector2) -> void:
	body = PlayerBody.new(
		world, type.body, feet.x - type.body.body_width * 0.5, feet.y - type.body.body_height)
	_enter(State.APPEARING, APPEAR_TIME)


func box() -> Rect2:
	return Rect2(body.x, body.y, type.body.body_width, type.body.body_height)


func center() -> Vector2:
	return box().get_center()


## Появившийся не до конца враг ещё не здесь: его нельзя ни задеть, ни обобрать.
func is_here() -> bool:
	return state != State.APPEARING and not vitals.dead


## Какая доля текущего состояния прошла, от 0 до 1.
func progress() -> float:
	return 1.0 - float(timer) / timer_start


func step(world: CellWorld, target: Vector2, hunting: bool) -> void:
	just_shot = false
	last_blow = Vector2.ZERO
	_ticks += 1
	timer = maxi(0, timer - 1)
	if state == State.APPEARING:
		facing = signf(target.x - center().x)
		if timer == 0:
			state = State.WALKING
		return
	vitals.recover()
	trapped = not world.is_free(body.x, body.y, type.body.body_width, type.body.body_height)
	if trapped:
		_suffer_in_ice()
		return
	_trapped_ticks = 0
	vitals.warm_up(world, center())
	vitals.rest(world, body.on_floor)
	body.run_scale = vitals.run_scale()
	_thrown_ticks = maxi(0, _thrown_ticks - 1)
	if thrown and body.on_floor and _thrown_ticks == 0:
		thrown = false
	if thrown or vitals.stunned:
		state = State.WALKING
		body.step(0.0, false, false)
		_feel_slam()
		return
	_jump_pause = maxi(0, _jump_pause - 1)
	if type.attack == EnemyType.Attack.SHOT and (_ticks % LOOK_EVERY == 0 or state == State.PREPARING):
		_sees = _can_see(world, target)
	_act(world, target, hunting)


## Чужое движение бросает врага. Пока не приземлится, он беспомощен.
func throw(velocity: Vector2) -> void:
	last_blow = velocity
	if velocity == Vector2.ZERO or trapped:
		return
	body.push(Vector2(velocity.x, minf(velocity.y, -THROW_LIFT)))
	thrown = true
	_thrown_ticks = THROW_TICKS


func finish_attack() -> void:
	_enter(State.RESTING, type.rest_time)


func is_weak() -> bool:
	var left: float = vitals.vigor_share() if type.attack == EnemyType.Attack.LUNGE else vitals.share()
	return left < type.weak_below


func _act(world: CellWorld, target: Vector2, hunting: bool) -> void:
	var to: Vector2 = target - center()
	if body.in_water() > DEEP and state != State.WALKING:
		# В глубокой воде не до нападения: сначала выплыть.
		state = State.WALKING
	match state:
		State.WALKING:
			if hunting and _can_attack(to):
				_enter(State.PREPARING, type.prepare_time)
				_turn(to.x)
				body.step(0.0, false, false)
			else:
				_walk(world, to, hunting)
		State.PREPARING:
			if timer > AIM_LOCK_TICKS:
				aim = to.normalized()
				_turn(to.x)
			body.step(0.0, false, false)
			if timer == 0:
				_attack()
		State.ATTACKING:
			# Летит по инерции, рулить в броске нельзя: от него можно уйти.
			body.step(0.0, false, false)
			if timer == 0:
				finish_attack()
		State.RESTING:
			body.step(0.0, false, false)
			if timer == 0:
				state = State.WALKING


func _can_attack(to: Vector2) -> bool:
	if is_weak() or body.in_water() > 0.0:
		return false
	if type.attack == EnemyType.Attack.LUNGE:
		return body.on_floor and absf(to.x) < type.attack_cells * CellWorld.CELL \
			and absf(to.y) < type.body.body_height * 1.4
	return _sees and to.length() < type.attack_cells * CellWorld.CELL \
		and vitals.warmth > _shot_cost()


func _attack() -> void:
	if type.attack == EnemyType.Attack.LUNGE:
		_enter(State.ATTACKING, type.lunge_time)
		body.push(Vector2(facing * type.lunge_speed * vitals.run_scale(), -130.0))
		return
	just_shot = _sees and vitals.warmth > _shot_cost()
	finish_attack()


func _shot_cost() -> int:
	return Vitals.MaterialSet.to_units(type.shot.heat_cost)


## Идёт к магу, перепрыгивает стены, из воды выпрыгивает. Стрелок держится подальше.
func _walk(world: CellWorld, to: Vector2, hunting: bool) -> void:
	if not hunting:
		body.step(0.0, false, false)
		return
	var way: float = signf(to.x)
	var wet: bool = body.in_water() > 0.0
	# Из воды стрелок выбирается на берег, даже если уже видит мага.
	if type.attack == EnemyType.Attack.SHOT and _sees and not wet:
		way = -way if to.length() < type.keep_away_cells * CellWorld.CELL else 0.0
		if way != 0.0 and body.on_floor and not _has_floor_ahead(world, way):
			way = 0.0
	elif _detour > 0:
		_detour -= 1
		way = facing
	elif absf(to.x) < type.body.body_width * 0.5:
		way = 0.0
		if absf(to.y) > type.body.body_height * 1.4:
			# Маг прямо над головой или под полом: ищем обход, а не стоим.
			_detour = DETOUR_TICKS
			way = -facing
	var blocked: bool = way != 0.0 and body.crash_speed > 0.0
	if blocked and _detour > 0 and to.y > 0.0:
		# Обход вниз упёрся в стену: пробуем с другой стороны.
		_detour = DETOUR_TICKS
		way = -way
		blocked = false
	var wants_up: bool = to.y < -type.body.body_height and absf(to.x) < type.body.jump_height * 1.8
	var jump: bool = wet or body.on_floor and _jump_pause == 0 and way != 0.0 and (
		blocked or wants_up or to.y < type.body.body_height and not _has_floor_ahead(world, way))
	if jump and not wet:
		_jump_pause = JUMP_PAUSE_TICKS
	_turn(way)
	body.step(way, jump, true)


func _has_floor_ahead(world: CellWorld, way: float) -> bool:
	var x: float = center().x + way * (type.body.body_width * 0.5 + CellWorld.CELL)
	var bottom: int = floori((body.y + type.body.body_height) / CellWorld.CELL)
	for down: int in 3:
		if world.is_solid(floori(x / CellWorld.CELL), bottom + down):
			return true
	return false


func _can_see(world: CellWorld, target: Vector2) -> bool:
	var from: Vector2 = center()
	var steps: int = ceili(from.distance_to(target) / LOOK_STEP)
	for n: int in range(1, steps):
		var cell: Vector2i = Vector2i((from.lerp(target, float(n) / steps) / CellWorld.CELL).floor())
		if world.is_solid(cell.x, cell.y):
			return false
	return true


func _feel_slam() -> void:
	if not thrown:
		return
	var hard: float = maxf(body.crash_speed if body.crash_speed > WALL_SLAM else 0.0,
		body.landing_speed if body.landing_speed > FLOOR_SLAM else 0.0)
	if hard > 0.0:
		vitals.hurt(2 if hard > HARD_SLAM else 1, &"slam")


func _suffer_in_ice() -> void:
	state = State.WALKING
	thrown = false
	_trapped_ticks += 1
	if _trapped_ticks % ICE_HURT_TICKS == 0:
		vitals.hurt(1, &"ice")


func _turn(way: float) -> void:
	if way != 0.0:
		facing = signf(way)


func _enter(new_state: State, seconds: float) -> void:
	state = new_state
	timer = maxi(1, roundi(seconds * CellWorld.STEPS_PER_SECOND))
	timer_start = timer
