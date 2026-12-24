extends "res://tests/test_case.gd"
## Заставка и начальный экран: история идёт до конца, её можно торопить и пропустить,
## во второй раз она сама не начинается, а «Играть» открывает игру.

const Intro: GDScript = preload("res://game/intro/intro.gd")
const Shots: GDScript = preload("res://game/intro/shots.gd")
const Logo: GDScript = preload("res://game/intro/logo.gd")
const Main: GDScript = preload("res://game/main.gd")
const SettingsFile: GDScript = preload("res://game/settings_file.gd")
const FILE: String = "user://test_settings.cfg"

var _intro: Intro


func test_shots_are_complete() -> void:
	for shot: Dictionary in Shots.SHOTS + [Shots.TITLE]:
		check(shot["seconds"] > 0.0, "сцена длится")
		for title: Variant in shot:
			if shot[title] is Array:
				check(Shots.ORDINARY.has(StringName(title)), "известное значение: %s" % title)
				check((shot[title] as Array).size() in [2, 4], "было и стало: %s" % title)
		if shot.has("sound"):
			check(shot["sound"] in Intro.SOUNDS, "звук в списке: %s" % shot["sound"])
	for title: StringName in Intro.SOUNDS + Intro.LOOPS:
		var stream: AudioStreamWAV = load(Intro.FOLDER % title)
		check(stream != null, "есть звук: " + title)
		check_equal(stream.loop_mode != AudioStreamWAV.LOOP_DISABLED, title in Intro.LOOPS, "повтор: " + title)
	var guitar: AudioStreamWAV = load(Intro.FOLDER % &"story_guitar")
	var beat: AudioStreamWAV = load(Intro.FOLDER % &"story_beat")
	check_equal(guitar.loop_end, beat.loop_end, "гитара и бит одной длины")
	check(Shots.full_length() < 60.0, "заставка короче минуты")
	for letter: String in Logo.TITLE:
		check(letter == " " or Logo.LETTERS.has(letter), "буква нарисована: " + letter)


## Последняя сцена переходит в начальный экран без скачка.
func test_last_shot_meets_title() -> void:
	for title: StringName in Shots.ORDINARY:
		var last: float = Shots.value(Shots.SHOTS[-1], title, 1.0)
		check_near(Shots.value(Shots.TITLE, title, 0.0), last, 0.21, "стык: " + title)


func test_story_reaches_title_and_is_remembered() -> void:
	await _start(true)
	check(not _intro._on_title and _intro._number == 0, "началась история")
	for n: int in Shots.SHOTS.size():
		check_equal(_intro._number, n, "сцена по порядку")
		check_equal(_intro._caption.text, Shots.SHOTS[n]["text"], "текст сцены")
		_intro._time = Shots.SHOTS[n]["seconds"]
		await tree.process_frame
	check(_intro._on_title and _intro._logo.visible and _intro._menu.visible, "начальный экран")
	check(SettingsFile.has_seen_story(), "запомнили")
	await _finish()
	await _start(false)
	check(_intro._on_title, "во второй раз сразу начальный экран")
	_intro._time = 5.0
	_button("История").pressed.emit()
	check(not _intro._on_title and not _intro._menu.visible, "историю можно посмотреть снова")
	await _finish()


func test_story_can_be_hurried_and_skipped() -> void:
	await _start(true)
	await _press("ui_accept")
	check(_intro._hurried or _intro._number == 1, "пробел торопит сцену")
	await _wait(Intro.DIP + 0.3)
	check_equal(_intro._number, 1, "следующая сцена")
	await _press("pause")
	check(_intro._on_title, "Esc пропускает всё")
	await _press("ui_accept")
	check(not _intro._leaving, "лишний пробел не запускает игру")
	await _press("pause")
	check(_intro._on_title and not tree.paused, "Esc на начальном экране ничего не ломает")
	await _finish()


func test_play_opens_game() -> void:
	await _start(false)
	_intro._time = 5.0
	_intro._play.pressed.emit()
	_intro._play.pressed.emit()
	check(_intro._leaving, "уходим в игру")
	await _wait(Intro.DIP + 0.6)
	check(tree.current_scene is Main, "игра открылась")
	if tree.current_scene != null:
		tree.current_scene.queue_free()
	await _finish()


## Испорченный файл настроек не мешает запуску.
func test_broken_settings_are_ignored() -> void:
	SettingsFile.use_file(FILE)
	var file: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("version=1\n")
	file.close()
	check(not SettingsFile.has_seen_story(), "считаем, что заставку не видели")
	SettingsFile.remember_story()
	check(SettingsFile.has_seen_story(), "файл снова рабочий")


func _button(text: String) -> Button:
	for node: Node in _intro._menu.get_children():
		if node is Button and (node as Button).text == text:
			return node
	return null


func _start(first_time: bool) -> void:
	SettingsFile.use_file(FILE)
	if first_time:
		DirAccess.remove_absolute(FILE)
	else:
		SettingsFile.remember_story()
	_intro = (load("res://game/intro/intro.tscn") as PackedScene).instantiate()
	tree.root.add_child(_intro)
	await tree.process_frame


func _finish() -> void:
	_intro.queue_free()
	await tree.process_frame


func _wait(seconds: float) -> void:
	await tree.create_timer(seconds, true, false, true).timeout


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await tree.process_frame
		await tree.process_frame
