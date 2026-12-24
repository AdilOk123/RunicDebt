extends "res://tests/test_case.gd"
## Бой в настоящей игре: враги видны и слышны, смерть объяснена, новая игра начинается сразу.

const Main: GDScript = preload("res://game/main.gd")
const Hud: GDScript = preload("res://game/hud.gd")
const EnemyView: GDScript = preload("res://game/enemies/enemy_view.gd")
const SoundView: GDScript = preload("res://game/sounds/sound_view.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")

var _main: Main


func test_every_enemy_is_drawn_and_explained() -> void:
	await _start()
	for type: EnemyType in _main.enemy_types:
		check(EnemyView.DRAWINGS.has(type.id), "нет рисунка: " + type.title)
		check(Hud.DEATHS.has(type.id), "нет причины смерти: " + type.title)
	check(_main._session.wave_count > 0, "в комнате есть волны")
	check(_main._session.coming[0].size() > 0, "первая волна не пустая")
	await _finish()


func test_enemies_are_heard() -> void:
	await _start()
	_main._session._break_left = 1
	await _steps(3)
	check(_heard(&"appear"), "появление")
	var enemy: Enemy = _main._session.enemies[0]
	enemy.state = Enemy.State.WALKING
	enemy.vitals.hurt(1, &"slam")
	await _steps(1)
	_main._session.body.x = enemy.body.x + 50.0
	_main._session.body.y = enemy.body.y - 20.0
	await _steps(60)
	check(_heard(&"growl") and _heard(&"lunge"), "рык и бросок")
	enemy.vitals.hurt(100, &"slam")
	await _steps(3)
	check(_heard(&"enemy_fall"), "гибель")
	check(_main._enemy_view._now.is_empty(), "погибшего больше не рисуем")
	await _finish()


## Гибель врага на миг замедляет время и показывает вспышку, потом всё возвращается само.
func test_kill_is_felt_and_passes() -> void:
	await _start()
	_main._session._break_left = 1
	await _steps(3)
	var enemy: Enemy = _main._session.enemies[0]
	enemy.state = Enemy.State.WALKING
	enemy.vitals.hurt(100, &"fire")
	await _steps(1)
	await tree.process_frame
	await tree.process_frame
	check(Engine.time_scale < 0.5, "время замерло: %.2f" % Engine.time_scale)
	check(_main._flashes._flashes.size() >= 2, "вспышка и звезда")
	check(_main._effects._places.size() > 100, "враг рассыпался")
	await tree.create_timer(1.6, true, false, true).timeout
	check_equal(Engine.time_scale, 1.0, "время вернулось")
	check(_main._flashes._flashes.is_empty(), "вспышки погасли")
	check(_main.transform.x.is_equal_approx(Vector2.RIGHT) or _main.scale.x < 1.002, "картинка вернулась")
	await _finish()


## Прыгал в момент смерти: экран с причиной не должен мелькнуть и пропасть.
func test_death_is_shown_before_restart() -> void:
	await _start()
	var session: RefCounted = _main._session
	_main._session.mage.hurt(100, &"shooter")
	await _steps(3)
	await _press("jump")
	await _steps(3)
	check(_main._session == session, "ранний прыжок не перезапускает")
	await _steps(45)
	await _press("jump")
	await _steps(3)
	check(_main._session != session, "потом перезапускает")
	check(not _main._session.mage.dead and _main._session.enemies.is_empty(), "всё сначала")
	check_equal(_main._session.wave_number(), 0, "волны сначала")
	_main._session.mage.hurt(100, &"fire")
	session = _main._session
	await _steps(2)
	await _press("restart")
	await _steps(2)
	check(_main._session != session, "R перезапускает сразу")
	await _finish()


func _heard(title: StringName) -> bool:
	var sounds: SoundView = _main.get_node("Sounds")
	return sounds._last_played.has(title)


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(_main)
	await tree.process_frame


func _finish() -> void:
	_main.queue_free()
	await tree.process_frame


func _steps(count: int) -> void:
	for n: int in count:
		await tree.physics_frame


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await tree.physics_frame
		await tree.physics_frame
