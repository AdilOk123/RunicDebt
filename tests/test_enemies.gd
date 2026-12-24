extends "res://tests/test_case.gd"
## Враги: нападают, гибнут, отдают тепло и движение по тем же законам, что и маг.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const MATERIALS: MaterialSet = preload("res://game/materials/materials.tres")
const SETTINGS: PlayerSettings = preload("res://game/player/player_settings.tres")
const BOOK: RuneBook = preload("res://game/spells/rune_book.tres")
const RUNNER: EnemyType = preload("res://game/enemies/runner.tres")
const SHOOTER: EnemyType = preload("res://game/enemies/shooter.tres")
const FLOOR_Y: int = 40
## Дольше паузы между любыми двумя выстрелами, в шагах.
const PAUSE: int = 25

var _heat: int
var _motion: int


func test_runner_reaches_and_hurts() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], RUNNER, 60)
	var seconds: float = _wait_until(session, 10.0,
		func() -> bool: return session.mage.health < session.mage.max_health())
	check(seconds < 5.0, "добежал и ударил за %.1f с" % seconds)
	check(seconds > 1.0, "не мгновенно: %.1f с" % seconds)
	_wait_until(session, 60.0, func() -> bool: return session.mage.dead)
	check(session.mage.dead, "стоять на месте нельзя")
	check_equal(session.mage.killed_by, &"runner", "причина смерти")
	_check_law(session, "бегун")


func test_shooter_pays_for_shots() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], SHOOTER, 65)
	var enemy: Enemy = session.enemies[0]
	var warmth: int = enemy.vitals.warmth
	_wait_until(session, 6.0, func() -> bool: return not session.shots.is_empty())
	check_equal(session.projectiles.size(), 1, "выстрелил")
	check_equal(warmth - enemy.vitals.warmth, session.projectiles[0].energy, "платит своим теплом")
	_wait_until(session, 6.0, func() -> bool: return session.mage.just_hurt)
	check_equal(session.mage.health, session.mage.max_health() - 1, "попал")
	_check_law(session, "стрелок")


func test_stone_hides_from_shooter() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], SHOOTER, 65)
	_fill(session.world, Rect2i(40, 1, 2, FLOOR_Y - 1), &"stone")
	_wait(session, 400)
	check(session.projectiles.is_empty() and session.mage.health == session.mage.max_health(),
		"через стену не стреляет")


func test_stealing_heat_freezes_enemy() -> void:
	var session: Session = _session([&"enemy", &"heat", &"projectile"], RUNNER, 34)
	var enemy: Enemy = session.enemies[0]
	session.step(0.0, false, false, true, false, Vector2.UP)
	check_equal(session.plan.from_earth, 0, "платит враг")
	check_equal(session.plan.enemies.size(), 1, "источник виден")
	_cast(session, Vector2.UP)
	check(enemy.vitals.share() < 0.2, "враг почти замёрз: %.2f" % enemy.vitals.share())
	check(not enemy.vitals.dead, "но жив")
	_wait(session, PAUSE)
	_cast(session, Vector2.UP)
	check_equal(enemy.vitals.killed_by, &"cold", "второй раз замёрз насмерть")
	check(session.enemies.is_empty() and session.fallen == [enemy], "исчез")
	check(session.cast_plan.from_earth > 0, "остаток дала земля")
	check_equal(session.mage.warmth, session.mage.max_warmth, "маг не тронут")
	_check_law(session, "кража тепла")


func test_stealing_motion_stuns_enemy() -> void:
	var session: Session = _session([&"enemy", &"motion", &"projectile"], RUNNER, 34)
	var enemy: Enemy = session.enemies[0]
	_cast(session, Vector2.UP)
	check(enemy.is_weak(), "ослаб, бросаться не может")
	_wait(session, PAUSE)
	_cast(session, Vector2.UP)
	check(enemy.vitals.stunned and not enemy.vitals.dead, "оцепенел")
	var seconds: float = _wait_until(session, 20.0, func() -> bool: return not enemy.vitals.stunned)
	check(seconds > 1.0 and seconds < 8.0, "очнулся за %.1f с" % seconds)
	_check_law(session, "кража движения")


func test_heat_kills_in_two_hits() -> void:
	for form: StringName in [&"projectile", &"wave"]:
		var session: Session = _session([&"earth", &"heat", form], RUNNER, 31)
		var enemy: Enemy = session.enemies[0]
		_cast(session, Vector2.RIGHT)
		enemy.state = Enemy.State.PREPARING
		_wait_until(session, 0.5, func() -> bool: return enemy.vitals.just_hurt)
		check_equal(enemy.vitals.health, 1, "ранен: %s" % form)
		var place: float = enemy.center().x
		_wait(session, 12)
		check(enemy.center().x > place + 15.0, "отлетел от удара: %s" % form)
		check(enemy.state == Enemy.State.WALKING, "замах сбит: %s" % form)
		check_equal(enemy.vitals.health, 1, "сам полёт не ранит: %s" % form)
		check_equal(session.mage.health, session.mage.max_health(), "маг не обжёгся: %s" % form)
		_check_law(session, "огонь по врагу")


## Толчок сам не ранит, а удар о камень ранит.
func test_motion_slams_enemy_into_wall() -> void:
	var session: Session = _session([&"earth", &"motion", &"wave"], RUNNER, 31)
	_fill(session.world, Rect2i(44, 1, 3, FLOOR_Y - 1), &"stone")
	var enemy: Enemy = session.enemies[0]
	var before: float = enemy.center().x
	_cast(session, Vector2.RIGHT)
	check_equal(enemy.vitals.health, enemy.vitals.max_health(), "сразу не ранит")
	_wait(session, 25)
	check(enemy.center().x > before + 40.0, "отлетел")
	check(enemy.vitals.health < enemy.vitals.max_health(), "ударился о стену")
	_check_law_motion(session, "толчок")


func test_enemy_freezes_into_ice() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], RUNNER, 60)
	var enemy: Enemy = session.enemies[0]
	_fill(session.world, Rect2i(56, FLOOR_Y - 5, 10, 5), &"ice")
	_wait(session, 10)
	check(enemy.trapped, "вмёрз")
	var place: Vector2 = enemy.center()
	_wait_until(session, 10.0, func() -> bool: return enemy.vitals.dead)
	check_equal(enemy.vitals.killed_by, &"ice", "погиб во льду")
	check_equal(enemy.center(), place, "с места не сдвинулся")


func test_fire_burns_everyone() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], SHOOTER, 60)
	_fill(session.world, Rect2i(22, FLOOR_Y, 8, 1), &"fire")
	_fill(session.world, Rect2i(57, FLOOR_Y, 8, 1), &"fire")
	_wait(session, 5)
	check_equal(session.mage.health, session.mage.max_health() - 1, "маг обжёгся")
	check(session.enemies[0].vitals.health < session.enemies[0].vitals.max_health(), "враг обжёгся")


## Снаряд врага не разбирает, где свои.
func test_enemies_hit_each_other() -> void:
	var session: Session = _session([&"earth", &"heat", &"wave"], SHOOTER, 65)
	var runner: Enemy = _add(session, RUNNER, 45)
	runner.vitals.pay_motion(runner.vitals.vigor)
	_wait_until(session, 6.0, func() -> bool: return runner.vitals.just_hurt)
	check(runner.vitals.health < runner.vitals.max_health(), "попал в своего")


func test_waves_come_and_end() -> void:
	var world: CellWorld = _world()
	var waves: Array[Array] = [[RUNNER], [RUNNER, SHOOTER]]
	var session: Session = Session.new(world, SETTINGS, _spell([&"earth", &"heat", &"wave"]),
		Vector2(24, FLOOR_Y) * CellWorld.CELL, waves,
		PackedVector2Array([Vector2(30, FLOOR_Y) * 8.0, Vector2(70, FLOOR_Y) * 8.0]))
	_remember(session)
	check_equal(session.wave_number(), 0, "сначала тихо")
	session.mage.health = 3
	for wave: int in [1, 2]:
		_wait_until(session, 5.0, func() -> bool: return not session.enemies.is_empty())
		check_equal(session.wave_number(), wave, "волна")
		check_equal(session.enemies.size(), wave, "врагов")
		check(session.enemies[0].center().distance_to(session.center()) > 200.0, "появился не рядом")
		check(not session.enemies[0].is_here(), "сначала только появляется")
		_wait(session, 80)
		for enemy: Enemy in session.enemies:
			enemy.vitals.hurt(100, &"slam")
		_wait(session, 1)
		check_equal(session.enemies.size(), 0, "все пали")
		check(session.wave_cleared, "об этом сообщили")
	check(session.won, "победа")
	check_equal(session.mage.health, 3 + 2 * Session.HEAL_AFTER_WAVE, "после каждой волны лечит")
	_check_law(session, "волны")


## В настоящей комнате каждый враг добирается до стоящего мага сам.
func test_enemies_find_mage_in_real_room() -> void:
	var room: RoomData = load("res://game/rooms/first_room.tres")
	check_equal(room.build_waves([RUNNER, SHOOTER]).size(), room.waves.size(), "волны собраны")
	MATERIALS.prepare(CellWorld.STEPS_PER_SECOND / 2)
	var inputs: Array = []
	for type: EnemyType in [RUNNER, SHOOTER]:
		# Последняя точка: дно ямы справа, враг должен из неё выбраться.
		for door: Vector2 in room.doors() + PackedVector2Array([Vector2(1170, 660)]):
			inputs.append([type, door])
	for result: Array in run_together(_hunt.bind(room), inputs):
		check(result[2] < 25.0, "%s от двери %s ранил мага за %.1f с" % result)


func _hunt(input: Array, room: RoomData) -> Array:
	var session: Session = Session.new(room.build_world(MATERIALS), SETTINGS,
		_spell([&"earth", &"heat", &"wave"]), Vector2(110, 78) * CellWorld.CELL)
	# Крышка ямы сгорела.
	_fill(session.world, Rect2i(140, 78, 12, 1), &"empty")
	var enemy: Enemy = Enemy.new(input[0])
	enemy.appear(session.world, input[1])
	session.enemies.append(enemy)
	var seconds: float = _wait_until(session, 25.0, func() -> bool: return session.mage.just_hurt)
	return [input[0].id, input[1], seconds]


func _world() -> CellWorld:
	var world: CellWorld = CellWorld.new(80, 60, MATERIALS)
	_fill(world, Rect2i(1, FLOOR_Y, 78, 19), &"stone")
	return world


## Маг на ровном полу в клетке 24, один готовый враг в клетке cell.
func _session(ids: Array, type: EnemyType, cell: int) -> Session:
	var session: Session = Session.new(
		_world(), SETTINGS, _spell(ids), Vector2(24, FLOOR_Y) * CellWorld.CELL)
	_add(session, type, cell)
	_wait(session, 1)
	_remember(session)
	return session


func _add(session: Session, type: EnemyType, cell: int) -> Enemy:
	var enemy: Enemy = Enemy.new(type)
	enemy.appear(session.world, Vector2(cell, FLOOR_Y) * CellWorld.CELL)
	enemy.state = Enemy.State.WALKING
	session.enemies.append(enemy)
	return enemy


func _spell(ids: Array) -> Spell:
	var spell: Spell = Spell.new()
	for rune: Rune in BOOK.runes:
		if rune.id in ids:
			spell.set_rune(rune)
	return spell


func _remember(session: Session) -> void:
	_heat = session.total_energy()
	_motion = session.total_motion()


func _check_law(session: Session, title: String) -> void:
	check_equal(session.total_energy(), _heat, "закон долга, тепло: " + title)
	_check_law_motion(session, title)


func _check_law_motion(session: Session, title: String) -> void:
	check_equal(session.total_motion(), _motion, "закон долга, движение: " + title)


func _wait(session: Session, ticks: int) -> void:
	for tick: int in ticks:
		session.step(0.0, false, false, false, false, Vector2.ZERO)


## Сколько секунд прошло, пока не выполнилось условие.
func _wait_until(session: Session, seconds: float, condition: Callable) -> float:
	for tick: int in int(seconds * CellWorld.STEPS_PER_SECOND):
		if condition.call():
			return float(tick) / CellWorld.STEPS_PER_SECOND
		_wait(session, 1)
	return seconds


func _cast(session: Session, aim: Vector2) -> void:
	session.step(0.0, false, false, false, true, aim)


func _fill(world: CellWorld, area: Rect2i, id: StringName) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			world.put(x, y, MATERIALS.index_of(id))
