extends "res://tests/test_case.gd"
## Экран сборки в настоящей игре: пауза, смена рун, возвращение.

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const Main: GDScript = preload("res://game/main.gd")
const SpellEditor: GDScript = preload("res://game/spells/spell_editor.gd")

var _main: Main
var _editor: SpellEditor


func test_open_change_close() -> void:
	await _start()
	var before: String = _main.first_spells[0].sentence()
	await _press("spell_editor")
	check(_editor.visible and tree.paused, "открылся и поставил паузу")
	var tick: int = _main._session.world.tick
	_card(&"earth").pressed.emit()
	_card(&"wave").pressed.emit()
	_card(&"bounce").pressed.emit()
	check_equal(_main._session.spell.sentence(), "Земля → тепло → волна → отскок", "собрали")
	_card(&"").pressed.emit()
	check_equal(_main._session.spell.sentence(), "Земля → тепло → волна", "сняли изменение")
	await _press("spell_3")
	check(_main._session.spell == _main._spells[2], "выбрали третье")
	await tree.physics_frame
	await tree.physics_frame
	check_equal(_main._session.world.tick, tick, "мир стоял")
	await _press("spell_editor")
	check(not _editor.visible and not tree.paused, "закрылся с первого нажатия")
	_main._restart()
	check_equal(_main._spells[0].sentence(), "Земля → тепло → волна", "после смерти руны остались")
	check_equal(_main.first_spells[0].sentence(), before, "исходное заклинание не тронуто")
	await _finish()


func test_opening_cancels_aiming() -> void:
	await _start()
	_main._aiming = true
	await tree.physics_frame
	await tree.physics_frame
	await _press("spell_editor")
	check(not _main._aiming and _main._session.plan == null, "прицел снят")
	check_equal(Engine.time_scale, 1.0, "время обычное")
	await _press("ui_cancel")
	for frame: int in 5:
		await tree.physics_frame
	check(_main._session.projectiles.is_empty(), "лишнего выстрела нет")
	await _finish()


func test_keys_choose_spells_around() -> void:
	await _start()
	await _press("spell_previous")
	check_equal(_main._chosen, 2, "с первого назад на последнее")
	await _press("spell_next")
	check_equal(_main._chosen, 0, "и обратно")
	await _press("spell_2")
	check(_main._session.spell == _main._spells[1], "в руке второе")
	await _finish()


func test_hints_and_hud_follow_player() -> void:
	await _start()
	await _press("spell_2")
	check(_main._hud._done.has(&"switch"), "сменил заклинание, подсказка больше не нужна")
	check(not _main._hud._done.has(&"editor"), "экран сборки ещё не открывал")
	await _press("spell_editor")
	check(not _main._hud.visible, "полоски не мешают экрану сборки")
	await _press("spell_editor")
	check(_main._hud.visible, "полоски вернулись")
	check(_main._hud._done.has(&"editor"), "экран сборки уже знает")
	await _finish()


## Каждой руне из книги нужен свой значок, иначе на экране будет знак вопроса.
func test_every_rune_has_icon() -> void:
	var book: RuneBook = load("res://game/spells/rune_book.tres")
	for rune: Rune in book.runes:
		check(RuneIcons.DRAWINGS.has(rune.id), "нет значка: " + rune.title)
		check_equal(RuneIcons.icon(rune).get_size(), Vector2(11.0, 11.0), "размер: " + rune.title)


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_editor = _main.get_node("SpellEditor")
	tree.root.add_child(_main)
	await tree.process_frame


func _finish() -> void:
	tree.paused = false
	_main.queue_free()
	await tree.process_frame


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await tree.process_frame
		await tree.process_frame


## Кнопка руны, пустое имя означает «Ничего».
func _card(id: StringName) -> Button:
	for button: Button in _editor._rune_buttons:
		var rune: Rune = _editor._rune_buttons[button]
		if (&"" if rune == null else rune.id) == id:
			return button
	return null
