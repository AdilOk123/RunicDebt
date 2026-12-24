extends CanvasLayer
## Меню паузы: продолжить, начать заново, звук, весь экран, выход и список кнопок.
## Открывается само, если игрок переключился на другое окно.

signal opened
signal restart_chosen
signal quit_chosen
## Нужен звук: название и высота.
signal sounded(title: StringName, pitch: float)

const Parts: GDScript = preload("res://game/ui/parts.gd")
const Journal: GDScript = preload("res://game/journal.gd")
const BUTTON: Vector2 = Vector2(330.0, 52.0)
## Что делать, чем на клавиатуре и мыши, чем на геймпаде.
const CONTROLS: Array[Array] = [
	["Бежать", "A и D или стрелки", "левый стик"],
	["Прыгать", "Пробел или W", "A"],
	["Целиться и бить", "держать и отпустить левую кнопку", "правый стик и правый курок"],
	["Передумать", "правая кнопка", "B"],
	["Сменить заклинание", "1, 2, 3 или Q и E", "LB и RB"],
	["Собрать заклинание", "Tab", "Y"],
	["Начать заново", "R", "Back"],
	["Звук", "M", ""],
	["Во весь экран", "F11", ""],
	["Пауза", "Esc", "Start"],
]

## Проверкам удобнее, когда игра не встаёт сама.
var opens_on_focus_loss: bool = true

var _continue: Button
var _sound: Button
var _screen: Button


func _ready() -> void:
	_build()
	hide()


func open() -> void:
	if visible or get_tree().paused:
		return
	sounded.emit(&"open", 1.0)
	show()
	get_tree().paused = true
	opened.emit()
	_continue.grab_focus()


func close() -> void:
	sounded.emit(&"close", 1.0)
	hide()
	get_tree().paused = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and opens_on_focus_loss and is_node_ready():
		open()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("fullscreen"):
		_switch_screen()
		get_viewport().set_input_as_handled()


## Экран сборки забирает Esc себе, пока открыт, поэтому слушаем после него.
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		if event.is_action_pressed("pause"):
			open()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if visible:
		_sound.text = "Звук: выключен" if AudioServer.is_bus_mute(0) else "Звук: включён"
		_screen.text = "Играть в окне" if _is_fullscreen() else "Во весь экран"


func _switch_sound() -> void:
	AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
	sounded.emit(&"switch", 1.0)


func _switch_screen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if _is_fullscreen()
		else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


func _restart() -> void:
	close()
	restart_chosen.emit()


func _build() -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.035, 0.03, 0.06, 0.86)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var middle: CenterContainer = CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(middle)
	var page: HBoxContainer = HBoxContainer.new()
	page.add_theme_constant_override("separation", 70)
	middle.add_child(page)

	var buttons: VBoxContainer = VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	page.add_child(buttons)
	buttons.add_child(Parts.make_label("Пауза", 40, Parts.TEXT))
	_continue = _add_button(buttons, "Продолжить", close)
	_add_button(buttons, "Начать заново", _restart)
	_sound = _add_button(buttons, "", _switch_sound)
	_screen = _add_button(buttons, "", _switch_screen)
	_add_button(buttons, "Выйти из игры", quit_chosen.emit)
	buttons.add_child(Parts.make_label("Сборка " + Journal.version(), 13, Parts.FAINT))

	var help: VBoxContainer = VBoxContainer.new()
	help.add_theme_constant_override("separation", 18)
	page.add_child(help)
	help.add_child(Parts.make_label("Управление", 26, Parts.ACCENT))
	var table: GridContainer = GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 11)
	help.add_child(table)
	for title: String in ["", "клавиатура и мышь", "геймпад"]:
		table.add_child(Parts.make_label(title, 14, Parts.FAINT))
	for line: Array in CONTROLS:
		table.add_child(Parts.make_label(line[0], 17, Parts.TEXT))
		table.add_child(Parts.make_label(line[1], 17, Parts.ACCENT))
		table.add_child(Parts.make_label(line[2], 17, Parts.FAINT))


func _add_button(into: VBoxContainer, text: String, action: Callable) -> Button:
	var button: Button = Parts.make_button(BUTTON)
	button.toggle_mode = false
	button.text = text
	button.add_theme_font_size_override("font_size", 20)
	button.pressed.connect(action)
	into.add_child(button)
	return button
