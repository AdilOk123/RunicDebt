extends "res://tests/test_case.gd"
## Все руны вместе: любое сочетание работает и соблюдает закон долга.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const MATERIALS: MaterialSet = preload("res://game/materials/materials.tres")
const SETTINGS: PlayerSettings = preload("res://game/player/player_settings.tres")
const BOOK: RuneBook = preload("res://game/spells/rune_book.tres")
const ENEMY_TYPES: Array[EnemyType] = [
	preload("res://game/enemies/runner.tres"), preload("res://game/enemies/shooter.tres")]
const FLOOR_Y: int = 40


## Случайная игра со случайными заклинаниями в настоящей комнате.
func test_random_spells_keep_the_law() -> void:
	var room: RoomData = load("res://game/rooms/first_room.tres")
	MATERIALS.prepare(CellWorld.STEPS_PER_SECOND / 2)
	var results: Array = run_together(_random_play.bind(room), [0, 0, 1, 1, 2, 3, 4, 5, 6, 7])
	for result: Dictionary in results:
		check(result.casts > 3, "выстрелы были")
		check_equal(result.lost_heat, 0, "закон долга, тепло")
		check_equal(result.lost_motion, 0, "закон долга, движение")
	check(results[0] == results[1] and results[2] == results[3], "игра не повторилась")


func test_every_combination_does_something() -> void:
	var tried: int = 0
	for source: Rune in BOOK.of_kind(Rune.Kind.SOURCE):
		for essence: Rune in BOOK.of_kind(Rune.Kind.ESSENCE):
			for form: Rune in BOOK.of_kind(Rune.Kind.FORM):
				for change: Rune in [null] + BOOK.of_kind(Rune.Kind.CHANGE):
					var spell: Spell = Spell.new()
					for rune: Rune in [source, essence, form, change]:
						if rune != null:
							spell.set_rune(rune)
					_check_combination(spell)
					tried += 1
	check_equal(tried, 24, "сочетаний")


## Руны в случайном порядке: игра либо понимает заклинание, либо объясняет ошибку.
func test_nonsense_spells_do_nothing() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var refused: int = 0
	for attempt: int in 60:
		var spell: Spell = Spell.new()
		for n: int in random.randi_range(0, 6):
			spell.runes.append(BOOK.runes[random.randi_range(0, BOOK.runes.size() - 1)])
		if not spell.find_mistake().is_empty():
			refused += 1
			var session: Session = _session(100, spell)
			_cast(session, Vector2.UP)
			check(session.cast_plan == null, "сработала бессмыслица: " + spell.sentence())
	check(refused > 30, "бессмыслица встречалась")


func test_still_water_hangs() -> void:
	var world: CellWorld = CellWorld.new(30, 30, MATERIALS)
	_fill(world, Rect2i(10, 5, 4, 4), &"water")
	_make_still(world, Rect2i(10, 5, 4, 4))
	for tick: int in 60:
		world.step()
	check(world.is_liquid(10, 5) and world.is_liquid(13, 8), "застывшая вода висит")


## Пруд, у которого угол застыл: живая вода вокруг постепенно его будит.
func test_still_water_wakes_in_pond() -> void:
	var corner: Rect2i = Rect2i(10, 5, 4, 4)
	var world: CellWorld = CellWorld.new(30, 30, MATERIALS)
	_fill(world, Rect2i(9, 5, 12, 11), &"stone")
	_fill(world, Rect2i(10, 5, 10, 10), &"water")
	_make_still(world, corner)
	var motion: int = world.total_motion()
	for tick: int in 900:
		world.step()
	for y: int in range(corner.position.y, corner.end.y):
		for x: int in range(corner.position.x, corner.end.x):
			var store: int = world.motion_store[y * world.width + x]
			check(store >= CellWorld.STILL_BELOW, "проснулась клетка %d, %d: %d" % [x, y, store])
	_fill(world, Rect2i(10, 15, 1, 1), &"empty")
	for tick: int in 900:
		world.step()
	check(not world.is_liquid(10, 5), "проснувшаяся вода стекла")
	check_equal(world.count_of(&"water"), 100, "вода не пропала")
	check_equal(world.total_motion(), motion, "движение не пропало")


func test_taking_motion_from_self_stuns_and_passes() -> void:
	var session: Session = _session(0, _spell([&"self", &"motion", &"wave"]))
	_cast(session, Vector2.LEFT)
	check(not session.mage.stunned, "первый раз не цепенеет")
	session.step(0.0, false, false, true, false, Vector2.LEFT)
	check(session.plan.stuns_mage, "об оцепенении предупредили")
	_cast(session, Vector2.LEFT)
	check(session.mage.stunned and not session.mage.dead, "оцепенел, но жив")
	var seconds: float = 0.0
	while session.mage.stunned and seconds < 20.0:
		_wait(session, 6)
		seconds += 0.1
	check(seconds > 1.0 and seconds < 8.0, "оцепенение прошло за %.1f с" % seconds)


func test_motion_throws_mage_up() -> void:
	for ids: Array in [[&"self", &"motion", &"wave"], [&"self", &"motion", &"projectile"]]:
		var session: Session = _session(0, _spell(ids))
		var ground: float = session.body.y
		var highest: float = ground
		_cast(session, Vector2.DOWN)
		for tick: int in 60:
			_wait(session, 1)
			highest = minf(highest, session.body.y)
		check(ground - highest > SETTINGS.jump_height, "подбросило выше прыжка: %d, %s" % [
			int(ground - highest), session.spell.sentence()])


func test_wave_lights_wood_and_throws_water() -> void:
	var heat: Session = _session(200, _spell([&"nearby_water", &"heat", &"wave"]))
	_fill(heat.world, Rect2i(33, FLOOR_Y - 4, 4, 4), &"wood")
	_cast(heat, Vector2.RIGHT)
	_wait(heat, 4)
	check(heat.world.count_of(&"fire") > 8, "волна подожгла: %d" % heat.world.count_of(&"fire"))
	var push: Session = _session(0, _spell([&"self", &"motion", &"wave"]))
	_fill(push.world, Rect2i(31, FLOOR_Y - 5, 3, 5), &"water")
	_cast(push, Vector2.RIGHT)
	var far: int = 0
	for y: int in range(1, FLOOR_Y):
		for x: int in range(38, 79):
			far += 1 if push.world.is_liquid(x, y) else 0
	check(far >= 10, "вода отлетела: %d клеток" % far)


func test_wave_from_above_splashes_pond() -> void:
	var session: Session = _session(200, _spell([&"self", &"motion", &"wave"]))
	session.body.x = 32.0 * CellWorld.CELL
	session.body.y -= 3.0 * CellWorld.CELL
	_cast(session, Vector2.DOWN)
	var above: int = 0
	for y: int in range(1, FLOOR_Y):
		for x: int in range(1, 79):
			above += 1 if session.world.is_liquid(x, y) else 0
	check(above >= 20, "вода плеснула вверх: %d клеток" % above)
	_wait(session, 400)
	check_equal(session.world.count_of(&"water"), 200, "вода на месте")


## Сменил заклинание, пока целишься: план сразу про новое.
func test_choosing_spell_while_aiming_updates_plan() -> void:
	var session: Session = _session(200, _spell([&"nearby_water", &"heat", &"projectile"]))
	session.step(0.0, false, false, true, false, Vector2.UP)
	check_equal(session.plan.from_mage, 0, "платит пруд")
	session.choose(_spell([&"self", &"motion", &"wave"]))
	check_equal(session.plan.essence, Rune.Essence.MOTION, "теперь движение")
	check_equal(session.plan.from_world, 0, "теперь платит маг")


func test_projectile_bounces() -> void:
	var session: Session = _session(0, _spell([&"self", &"heat", &"projectile", &"bounce"]))
	var flight: Projectile = session.predict_flight(Vector2(1.0, -1.0))
	check_equal(flight.turns.size(), 3, "отскоков")
	check(flight.landed, "в конце ударил")


func _check_combination(spell: Spell) -> void:
	var title: String = spell.sentence()
	check_equal(spell.find_mistake(), "", title)
	var session: Session = _session(200, spell)
	var heat: int = session.total_energy()
	var motion: int = session.total_motion()
	_cast(session, Vector2(1.0, -0.3))
	check(session.cast_plan != null, "сработало: " + title)
	_wait(session, 200)
	check(session.projectiles.is_empty(), "снаряд куда-то попал: " + title)
	check_equal(session.total_energy(), heat, "тепло: " + title)
	check_equal(session.total_motion(), motion, "движение: " + title)


func _random_play(run_seed: int, room: RoomData) -> Dictionary:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = run_seed
	var spell: Spell = _spell([&"nearby_water", &"heat", &"wave"])
	var session: Session = Session.new(
		room.build_world(MATERIALS), SETTINGS, spell, room.start_point(),
		room.build_waves(ENEMY_TYPES).slice(3), room.doors())
	var heat: int = session.total_energy()
	var motion: int = session.total_motion()
	var move: float = 1.0
	var casts: int = 0
	for tick: int in 500:
		if random.randf() < 0.03:
			move = random.randf_range(-1.0, 1.0)
		if random.randf() < 0.05:
			spell.set_rune(BOOK.runes[random.randi_range(0, BOOK.runes.size() - 1)])
		if random.randf() < 0.02:
			spell.remove_change()
		if session.mage.dead:
			# Чтобы проверка не кончалась на первой смерти, забираем тепло из стены.
			session.mage.dead = false
			session.mage.health = session.mage.max_health()
			var needed: int = session.mage.max_warmth - session.mage.warmth
			session.world.heat[0] -= needed
			session.mage.warmth += needed
		session.step(move, random.randf() < 0.1, random.randf() < 0.8, random.randf() < 0.3,
			random.randf() < 0.05, Vector2.from_angle(random.randf_range(-PI, PI)))
		casts += 1 if session.cast_plan != null else 0
	return {
		casts = casts, lost_heat = heat - session.total_energy(),
		lost_motion = motion - session.total_motion(), cells = session.world.material,
	}


func _spell(ids: Array) -> Spell:
	var spell: Spell = Spell.new()
	for rune: Rune in BOOK.runes:
		if rune.id in ids:
			spell.set_rune(rune)
	return spell


## Маг на полу, рядом пруд из стольких клеток воды.
func _session(water_cells: int, spell: Spell) -> Session:
	var world: CellWorld = CellWorld.new(80, 60, MATERIALS)
	_fill(world, Rect2i(1, FLOOR_Y, 78, 19), &"stone")
	_fill(world, Rect2i(28, FLOOR_Y, 20, water_cells / 20), &"water")
	var session: Session = Session.new(
		world, SETTINGS, spell, Vector2(24, FLOOR_Y) * CellWorld.CELL)
	_wait(session, 2)
	return session


func _wait(session: Session, ticks: int) -> void:
	for tick: int in ticks:
		session.step(0.0, false, false, false, false, Vector2.ZERO)


func _cast(session: Session, aim: Vector2) -> void:
	session.step(0.0, false, false, false, true, aim)


func _make_still(world: CellWorld, area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			world.motion_store[y * world.width + x] = 0


func _fill(world: CellWorld, area: Rect2i, id: StringName) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			world.put(x, y, MATERIALS.index_of(id))
