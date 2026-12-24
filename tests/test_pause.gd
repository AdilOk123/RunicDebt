extends "res://tests/test_case.gd"
## Пауза: мир стоит, прицел снят, из меню не уходят лишние прыжки и выстрелы. И журнал плейтеста.

const Main: GDScript = preload("res://game/main.gd")
const PauseMenu: GDScript = preload("res://game/ui/pause_menu.gd")
const Journal: GDScript = preload("res://game/journal.gd")
const FOLDER: String = "user://test_journal"

var _main: Main
var _menu: PauseMenu


func test_pause_stops_the_world() -> void:
	await _start()
	_main._aiming = true
	await _steps(2)
	await _press("pause")
	check(_menu.visible and tree.paused, "открылось")
	check(not _main._aiming and _main._session.plan == null, "прицел снят")
	check(not _main._hud._done.has(&"editor"), "подсказка про экран сборки осталась")
	var tick: int = _main._session.world.tick
	await _press("spell_editor")
	check(not _main._spell_editor.visible, "экран сборки поверх паузы не открывается")
	await _steps(3)
	check_equal(_main._session.world.tick, tick, "мир стоит")
	await _press("pause")
	check(not _menu.visible and not tree.paused, "закрылось")
	await _steps(3)
	check(_main._session.world.tick > tick, "мир ожил")
	check(_main._session.projectiles.is_empty(), "лишнего выстрела нет")
	await _finish()


## Esc в экране сборки возвращает в игру, а не открывает паузу.
func test_escape_leaves_editor_first() -> void:
	await _start()
	await _press("spell_editor")
	await _press_key(KEY_ESCAPE)
	check(not _main._spell_editor.visible and not _menu.visible, "в игре")
	check(not tree.paused, "без паузы")
	await _press_key(KEY_ESCAPE)
	check(_menu.visible, "второй Esc ставит паузу")
	await _press_key(KEY_ESCAPE)
	check(not _menu.visible and not tree.paused, "третий снимает")
	await _finish()


## «Продолжить» пробелом не должно превратиться в прыжок.
func test_buttons_work_and_do_not_leak() -> void:
	await _start()
	await _steps(5)
	await _press("pause")
	await _press_key(KEY_SPACE)
	check(not _menu.visible, "пробел нажал «Продолжить»")
	for step: int in 5:
		await tree.physics_frame
		check(not _main._session.body.just_jumped, "лишний прыжок")
	var session: RefCounted = _main._session
	await _press("pause")
	_button("Начать заново").pressed.emit()
	check(_main._session != session and not tree.paused, "начали заново")
	await _press("pause")
	_menu._sound.pressed.emit()
	check(AudioServer.is_bus_mute(0), "звук выключен")
	_menu._sound.pressed.emit()
	check(not AudioServer.is_bus_mute(0), "звук включён")
	await _finish()


func test_pauses_when_window_loses_focus() -> void:
	await _start()
	_main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(_menu.visible and tree.paused, "встала на паузу сама")
	await _press("pause")
	await _press("spell_editor")
	_main.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not _menu.visible, "на экране сборки пауза не нужна")
	await _finish()


func test_journal_writes_each_run_once() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.remove_absolute(FOLDER.path_join(Journal.FILE_NAME))
	await _start()
	var journal: Journal = Journal.new()
	journal.start(FOLDER)
	_main._journal = journal
	_main._restart()
	_main._cast_requested = true
	await _steps(3)
	_main._session.mage.hurt(100, &"runner")
	await _steps(10)
	_main._restart()
	_main._restart()
	_main._journal = null
	var text: String = FileAccess.get_file_as_string(journal.path())
	check(text.contains("Забег 1: сбил бегун. Волна 0 из 6"), "первый забег: " + text)
	check(text.contains("1 раз: Вода рядом → тепло → снаряд"), "заклинание")
	check(text.contains("Забег 2: начал заново"), "второй забег")
	check_equal(text.count("Забег"), 2, "каждый забег один раз")
	for private_word: String in [OS.get_environment("USERNAME"), OS.get_environment("COMPUTERNAME")]:
		check(private_word.is_empty() or not text.contains(private_word), "личное не попало")
	await _finish()


func _button(text: String) -> Button:
	for node: Node in _menu.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return node
	return null


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_menu = _main.get_node("PauseMenu")
	tree.root.add_child(_main)
	await tree.process_frame


func _finish() -> void:
	tree.paused = false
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
		await tree.process_frame
		await tree.process_frame


func _press_key(key: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await tree.process_frame
		await tree.process_frame
