extends "res://tests/test_case.gd"

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const MATERIALS: MaterialSet = preload("res://game/materials/materials.tres")
const SETTINGS: PlayerSettings = preload("res://game/player/player_settings.tres")
const SPELL: Spell = preload("res://game/spells/first_spell.tres")
const FLOOR_Y: int = 40


func test_spell_grammar() -> void:
	check_equal(SPELL.find_mistake(), "", "первое заклинание составлено верно")
	var wrong: Spell = Spell.new()
	check(not wrong.find_mistake().is_empty(), "пустое заклинание")
	wrong.runes = [SPELL.runes[1], SPELL.runes[0], SPELL.runes[2]]
	check(not wrong.find_mistake().is_empty(), "руны не по порядку")
	wrong.runes = SPELL.runes.duplicate()
	wrong.runes.append_array(SPELL.runes)
	check(not wrong.find_mistake().is_empty(), "слишком много рун")
	wrong.runes = SPELL.runes.duplicate()
	wrong.runes.append(SPELL.runes[2])
	check(not wrong.find_mistake().is_empty(), "лишние руны")


func test_pond_pays_and_freezes() -> void:
	var session: Session = _session(200)
	var energy: int = session.total_energy()
	_aim(session)
	var plan: SpellPlan = session.plan
	check_equal(plan.from_mage, 0, "маг не платит")
	check_equal(plan.from_world, plan.needed, "пруд платит всё")
	_cast(session, Vector2.UP)
	check_equal(session.projectiles.size(), 1, "снаряд летит")
	check_equal(session.projectiles[0].energy, plan.needed, "снаряд несёт всё забранное")
	_wait(session, 4)
	check(session.world.count_of(&"ice") > 100, "пруд замёрз: %d" % session.world.count_of(&"ice"))
	check_equal(session.total_energy(), energy, "закон долга")


func test_plan_takes_nearest_water_first() -> void:
	var session: Session = _session(200)
	_aim(session)
	var middle: Vector2i = Vector2i((session.center() / CellWorld.CELL).floor())
	var farthest_taken: int = 0
	for i: int in session.plan.cells:
		farthest_taken = maxi(farthest_taken, _distance(session.world, i, middle))
	for i: int in session.world.material.size():
		if session.world.is_liquid(i % session.world.width, i / session.world.width) \
				and i not in session.plan.cells:
			check(_distance(session.world, i, middle) >= farthest_taken, "пропущена ближняя вода")


func test_mage_pays_the_rest() -> void:
	var session: Session = _session(40)
	_aim(session)
	var plan: SpellPlan = session.plan
	check(plan.from_world > 0 and plan.from_mage > 0, "платят оба")
	check(not plan.kills_mage, "предупреждения о смерти нет")
	var before: int = session.mage.warmth
	_cast(session, Vector2.UP)
	check_equal(before - session.mage.warmth, plan.from_mage, "маг заплатил ровно по плану")
	check(not session.mage.dead, "маг жив")


func test_debt_can_kill_but_warns() -> void:
	var session: Session = _session(0)
	_aim(session)
	check(not session.plan.kills_mage, "первый выстрел из себя не убивает")
	_cast(session, Vector2.UP)
	check(session.mage.run_scale() < 1.0, "замёрзший маг медленнее")
	_aim(session)
	check(session.plan.kills_mage, "о смертельном выстреле предупредили")
	_cast(session, Vector2.UP)
	check(session.mage.dead, "маг замёрз насмерть")
	_cast(session, Vector2.UP)
	check(session.cast_plan == null, "мёртвый не колдует")


func test_mage_warms_up_faster_near_heat() -> void:
	var gained: Array[int] = []
	for degrees: float in [-20.0, 20.0, 60.0]:
		var session: Session = _session(0)
		session.world.heat.fill(MaterialSet.to_units(degrees))
		session.mage.warmth = session.mage.max_warmth / 4
		var energy: int = session.total_energy()
		var before: int = session.mage.warmth
		_wait(session, 60)
		gained.append(session.mage.warmth - before)
		check_equal(session.total_energy(), energy, "закон долга при %d°" % int(degrees))
	check_equal(gained[0], 0, "на морозе не греется")
	check(gained[2] > gained[1] and gained[1] > 0, "в тепле греется быстрее: %s" % [gained])


func test_fireball_lights_wood_where_predicted() -> void:
	var session: Session = _session(200)
	_fill(session.world, Rect2i(70, FLOOR_Y - 8, 6, 8), &"wood")
	var predicted: Vector2 = session.predict_flight(Vector2.RIGHT).position
	_cast(session, Vector2.RIGHT)
	for tick: int in 120:
		_wait(session, 1)
		if not session.bursts.is_empty():
			break
	check_equal(session.bursts.size(), 1, "удар был")
	check(session.bursts[0].position.distance_to(predicted) < 4.0, "попал, куда показывал прицел")
	_wait(session, 4)
	check(session.world.count_of(&"fire") > 0, "дерево загорелось")


func test_cast_from_under_water() -> void:
	var session: Session = _session(0)
	_fill(session.world, Rect2i(1, FLOOR_Y - 12, 78, 12), &"water")
	var hit: Vector2 = session.predict_flight(Vector2.UP).position
	check(hit.y < 3 * CellWorld.CELL, "снаряд вылетает из воды до потолка, долетел до %s" % hit.y)


## Случайная игра в настоящей комнате: закон долга держится, результат повторяется.
func test_random_play_keeps_the_law() -> void:
	var room: RoomData = load("res://game/rooms/first_room.tres")
	MATERIALS.prepare(CellWorld.STEPS_PER_SECOND / 2)
	var results: Array = run_together(_random_play.bind(room), [0, 0, 1, 1, 2, 2, 3, 3])
	for n: int in range(0, results.size(), 2):
		var run_seed: int = n / 2
		check(results[n].casts > 0, "выстрелы были, сид %d" % run_seed)
		check_equal(results[n].lost_energy, 0, "закон долга, сид %d" % run_seed)
		check(results[n] == results[n + 1], "игра не повторилась, сид %d" % run_seed)


func _random_play(run_seed: int, room: RoomData) -> Dictionary:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = run_seed
	var session: Session = Session.new(
		room.build_world(MATERIALS), SETTINGS, SPELL, room.start_point())
	var energy: int = session.total_energy()
	var move: float = 1.0
	var casts: int = 0
	for tick: int in 500:
		if random.randf() < 0.03:
			move = random.randf_range(-1.0, 1.0)
		var cast: bool = random.randf() < 0.03
		session.step(move, random.randf() < 0.1, random.randf() < 0.8, random.randf() < 0.3, cast,
			Vector2.from_angle(random.randf_range(-PI, PI)))
		casts += 1 if session.cast_plan != null else 0
	return {
		casts = casts, lost_energy = energy - session.total_energy(), heat = session.world.heat,
	}


## Маг на полу, рядом пруд из стольких клеток воды.
func _session(water_cells: int) -> Session:
	var world: CellWorld = CellWorld.new(80, 60, MATERIALS)
	_fill(world, Rect2i(1, FLOOR_Y, 78, 19), &"stone")
	_fill(world, Rect2i(28, FLOOR_Y, 20, water_cells / 20), &"water")
	var session: Session = Session.new(
		world, SETTINGS, SPELL, Vector2(24, FLOOR_Y) * CellWorld.CELL)
	_wait(session, 2)
	return session


func _wait(session: Session, ticks: int) -> void:
	for tick: int in ticks:
		session.step(0.0, false, false, false, false, Vector2.ZERO)


func _aim(session: Session) -> void:
	session.step(0.0, false, false, true, false, Vector2.UP)


func _cast(session: Session, aim: Vector2) -> void:
	session.step(0.0, false, false, false, true, aim)


func _fill(world: CellWorld, area: Rect2i, id: StringName) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			world.put(x, y, MATERIALS.index_of(id))


func _distance(world: CellWorld, i: int, from: Vector2i) -> int:
	return (Vector2i(i % world.width, i / world.width) - from).length_squared()
