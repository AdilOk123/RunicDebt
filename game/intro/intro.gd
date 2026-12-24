extends Control
## Заставка и начальный экран. Сцены и тексты описаны в shots.gd, пейзаж рисует landscape.gd.
## В первый раз история начинается сама, потом игра сразу открывает начальный экран.

const Landscape: GDScript = preload("res://game/intro/landscape.gd")
const Shots: GDScript = preload("res://game/intro/shots.gd")
const Logo: GDScript = preload("res://game/intro/logo.gd")
const PlayerView: GDScript = preload("res://game/player/player_view.gd")
const GlowView: GDScript = preload("res://game/glow_view.gd")
const Parts: GDScript = preload("res://game/ui/parts.gd")
const Switches: GDScript = preload("res://game/ui/switches.gd")
const SettingsFile: GDScript = preload("res://game/settings_file.gd")
const Journal: GDScript = preload("res://game/journal.gd")
const GAME: String = "res://game/main.tscn"
const FOLDER: String = "res://game/sounds/%s.wav"
const SOUNDS: Array[StringName] = [
	&"heat_cast", &"sun_dies", &"growl", &"title", &"switch", &"open"]
## Гитара звучит всегда, бит и ветер приходят, когда гаснет солнце.
## Гитара и бит одной длины и начинаются вместе, поэтому не расходятся.
const LOOPS: Array[StringName] = [&"story_guitar", &"story_beat", &"story_wind"]
## Сборка проверяет запуск с этим параметром: проходим в игру без ожидания.
const CHECK_ARGUMENT: String = "--check"
const QUIET_BEFORE_QUIT: float = 0.15
## Сцена проступает из темноты и уходит в неё за это время.
const DIP: float = 0.55
const BAR_HEIGHT: float = 74.0
const TEXT_DELAY: float = 0.35
const TEXT_FADE: float = 0.8
const BUTTON: Vector2 = Vector2(300.0, 48.0)
const LEFT: float = 76.0
## Кнопки появляются, когда название уже загорелось.
const MENU_DELAY: float = 1.0
const RUN_SPEED: float = 300.0
const EYE: Color = Color(1.0, 0.36, 0.72)
const EMBER: Color = Color(1.0, 0.62, 0.2)
## Сильнее этого огонёк поднят над головой.
const RAISED_LAMP: float = 0.95
## После заминки сцена не должна перескочить вперёд.
const LONGEST_FRAME: float = 0.1

@onready var _landscape: Landscape = $Landscape
@onready var _eyes: Node2D = $Eyes
@onready var _glow: GlowView = $Glow
@onready var _mage: PlayerView = $Mage

var _number: int = 0
var _time: float = 0.0
var _all_time: float = 0.0
var _on_title: bool = false
## Игрок поторопил сцену: уходим через темноту, даже если склейки не было.
var _hurried: bool = false
var _from_dark: bool = true
var _leaving: bool = false
## Глаза, которые сейчас открыты: место и насколько видны.
var _open_eyes: Array[Vector3] = []
var _bars: float = 1.0
var _dark: float = 1.0
var _last_mage_x: float = 0.0
var _values: Dictionary[StringName, float] = {}
var _shade: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _caption: Label
var _help: Label
var _logo: Logo
var _menu: VBoxContainer
var _version: Label
var _play: Button
var _sound: Button
var _screen: Button
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _voice: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	_eyes.draw.connect(_draw_eyes)
	_build()
	for title: StringName in LOOPS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = load(FOLDER % title)
		player.volume_linear = 0.0
		add_child(player)
		_loops[title] = player
	_start_music()
	_voice.max_polyphony = 4
	add_child(_voice)
	get_tree().auto_accept_quit = false
	if CHECK_ARGUMENT in OS.get_cmdline_user_args():
		_open_title()
		get_tree().create_timer(0.5).timeout.connect(_leave)
	elif SettingsFile.has_seen_story():
		_open_title()
	else:
		start_story()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_softly()


func _start_music() -> void:
	for title: StringName in LOOPS:
		_loops[title].play()


func start_story() -> void:
	_start_music()
	_on_title = false
	_all_time = 0.0
	_logo.hide()
	_menu.hide()
	_version.modulate.a = 0.0
	_open_shot(0)


func _open_shot(number: int) -> void:
	_from_dark = Shots.SHOTS[number]["cut"] or _hurried
	_number = number
	_time = 0.0
	_hurried = false
	_caption.text = Shots.SHOTS[number]["text"]
	_last_mage_x = Shots.value(Shots.SHOTS[number], &"mage_x", 0.0)
	if Shots.SHOTS[number].has("sound"):
		_sing(Shots.SHOTS[number]["sound"])


func _open_title() -> void:
	_from_dark = not _on_title and (_hurried or _all_time == 0.0)
	_hurried = false
	_on_title = true
	_time = 0.0
	_caption.text = ""
	_last_mage_x = Shots.value(Shots.TITLE, &"mage_x", 0.0)
	_logo.start()
	_logo.show()
	_menu.modulate.a = 0.0
	_menu.show()
	_play.grab_focus()
	_sing(&"title")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		Switches.switch_sound()
	elif event.is_action_pressed("fullscreen"):
		Switches.switch_screen()
	elif _on_title or _leaving:
		return
	elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		_finish_story("пропустил на %d-й секунде" % roundi(_all_time))
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("cast"):
		_hurry()
	else:
		return
	get_viewport().set_input_as_handled()


## Следующая сцена. Тот, кто читает быстро, не обязан ждать.
func _hurry() -> void:
	var left: float = Shots.SHOTS[_number]["seconds"] - _time
	if left > DIP:
		_hurried = true
		_time = Shots.SHOTS[_number]["seconds"] - DIP


func _finish_story(how: String) -> void:
	Journal.note_story(how)
	SettingsFile.remember_story()
	_hurried = how.begins_with("пропустил")
	_open_title()


func _process(delta: float) -> void:
	delta = minf(delta, LONGEST_FRAME)
	_time += delta
	var shot: Dictionary = Shots.TITLE if _on_title else Shots.SHOTS[_number]
	if not _on_title:
		_all_time += delta
		if _time >= shot["seconds"]:
			if _number + 1 < Shots.SHOTS.size():
				_open_shot(_number + 1)
			else:
				_finish_story("досмотрел")
			shot = Shots.TITLE if _on_title else Shots.SHOTS[_number]
	_show_shot(shot, delta)
	_show_text(shot, delta)
	_show_sound(delta)


func _show_shot(shot: Dictionary, delta: float) -> void:
	var share: float = _time / shot["seconds"]
	for title: StringName in Shots.ORDINARY:
		_values[title] = Shots.value(shot, title, share)
	_landscape.look(Vector2(_values[&"camera_x"], _values[&"camera_y"]), _values[&"zoom"])
	for title: StringName in [&"life", &"sun_down", &"drain", &"frost", &"snow"]:
		_landscape.set_state(title, _values[title])
	_show_mage(delta)
	_show_eyes(_values[&"eyes"])

	var target: float = 0.0
	if _from_dark:
		target = 1.0 - _time / DIP
	if not _on_title:
		var next_cut: bool = _hurried or (_number + 1 < Shots.SHOTS.size()
			and Shots.SHOTS[_number + 1]["cut"])
		if next_cut:
			target = maxf(target, 1.0 - (shot["seconds"] - _time) / DIP)
	if _leaving:
		_dark = move_toward(_dark, 1.0, delta / DIP)
	else:
		_dark = clampf(target, 0.0, 1.0)
	_shade.color.a = _dark


func _show_mage(delta: float) -> void:
	var x: float = _values[&"mage_x"]
	var speed: float = (x - _last_mage_x) * Landscape.DOT / maxf(delta, 0.001)
	_last_mage_x = x
	var lamp: float = _values[&"lamp"]
	_mage.visible = lamp > 0.0
	_glow.start_frame()
	if not _mage.visible:
		_landscape.set_lamp(Vector2.ZERO, 0.0)
		return
	_mage.position = _landscape.to_screen(Vector2(x, Landscape.bank(x) + 1.0))
	_mage.animate(delta, clampf(speed / RUN_SPEED, -1.0, 1.0), 1.0, false, true)
	_mage.hold_spell(delta, Vector2(0.35, -1.25), lamp > RAISED_LAMP, EMBER)
	var flicker: float = lamp * (0.94 + 0.06 * sin(Time.get_ticks_msec() * 0.009))
	_landscape.set_lamp(_mage.hand_place(), flicker)
	_glow.add(_mage.hand_place(), 60.0 * flicker, Color(EMBER, 0.42))
	_glow.add(_mage.hand_place(), 22.0 * flicker, Color(EMBER, 0.8))
	_glow.add(_mage.hand_place(), 7.0, Color.WHITE)


func _show_text(shot: Dictionary, delta: float) -> void:
	_bars = move_toward(_bars, 0.0 if _on_title else 1.0, delta * 1.4)
	var height: float = BAR_HEIGHT * smoothstep(0.0, 1.0, _bars)
	_bar_top.size.y = height
	_bar_bottom.position.y = size.y - height
	_bar_bottom.size.y = height
	_help.modulate.a = 0.0 if _on_title else clampf(_all_time - 1.0, 0.0, 1.0) * _bars
	var shown: float = clampf((_time - TEXT_DELAY) / TEXT_FADE, 0.0, 1.0)
	_caption.modulate.a = minf(shown, clampf((shot["seconds"] - _time) / DIP, 0.0, 1.0))
	if _on_title:
		_version.modulate.a = _menu.modulate.a
		_menu.modulate.a = clampf((_time - MENU_DELAY) / 0.7, 0.0, 1.0)
		_sound.text = Switches.sound_text()
		_screen.text = Switches.screen_text()


func _show_sound(delta: float) -> void:
	var life: float = _values[&"life"]
	var wanted: Dictionary[StringName, float] = {
		&"story_guitar": 1.0, &"story_beat": sqrt(1.0 - life), &"story_wind": sqrt(1.0 - life)}
	for title: StringName in LOOPS:
		var loudness: float = 0.0 if _leaving else wanted[title]
		_loops[title].volume_linear = move_toward(
			_loops[title].volume_linear, loudness, delta * (1.8 if _leaving else 0.7))


## Глаза загораются по одному и моргают вразнобой.
func _show_eyes(share: float) -> void:
	_open_eyes.clear()
	_eyes.queue_redraw()
	var time: float = Time.get_ticks_msec() * 0.001
	for n: int in Shots.EYES.size():
		var strength: float = clampf(share * Shots.EYES.size() - n, 0.0, 1.0)
		if strength <= 0.0 or fmod(time + n * 1.37, 3.1) < 0.14:
			continue
		var place: Vector2 = _landscape.to_screen(Shots.EYES[n] + Vector2(sin(time * 0.6 + n) * 1.2, 0.0))
		for side: float in [-1.0, 1.0]:
			var eye: Vector2 = (place + Vector2(side * _eye_size() * 1.5, 0.0)).round()
			_open_eyes.append(Vector3(eye.x, eye.y, strength))
			_glow.add(eye, _eye_size() * 5.0, Color(EYE, 0.55 * strength))


func _eye_size() -> float:
	return _values[&"zoom"] * Landscape.DOT * 1.4


func _draw_eyes() -> void:
	for eye: Vector3 in _open_eyes:
		_eyes.draw_rect(Rect2(Vector2(eye.x, eye.y) - Vector2.ONE * _eye_size() * 0.5,
			Vector2.ONE * _eye_size()), Color(EYE.lightened(0.3), eye.z))


func _sing(title: StringName) -> void:
	_voice.stream = load(FOLDER % title)
	_voice.play()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_sing(&"open")
	await get_tree().create_timer(DIP + 0.15).timeout
	get_tree().change_scene_to_file(GAME)


## Движку нужно время отпустить звуки, иначе при выходе он пишет ошибку.
func _quit_softly() -> void:
	_leaving = true
	set_process(false)
	_voice.stop()
	for title: StringName in LOOPS:
		_loops[title].stop()
	await get_tree().create_timer(QUIET_BEFORE_QUIT).timeout
	get_tree().quit()


# --- Постройка экрана ---

func _build() -> void:
	_logo = Logo.new()
	_logo.position = Vector2(LEFT, 70.0)
	add_child(_logo)
	_menu = VBoxContainer.new()
	_menu.position = Vector2(LEFT, 238.0)
	_menu.add_theme_constant_override("separation", 12)
	add_child(_menu)
	_play = _add_button("Играть", _leave)
	_add_button("История", start_story)
	_sound = _add_button("", Switches.switch_sound)
	_screen = _add_button("", Switches.switch_screen)
	_add_button("Выйти", _quit_softly)
	_version = Parts.make_label("Ранняя версия. Сборка " + Journal.version(), 13, Parts.FAINT)
	_version.position = Vector2(LEFT, 682.0)
	add_child(_version)
	_shade = _add_shade()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar_top = _add_shade()
	_bar_bottom = _add_shade()
	for bar: ColorRect in [_bar_top, _bar_bottom]:
		bar.size = Vector2(1280.0, BAR_HEIGHT)
	_caption = Parts.make_title("", 25, Parts.TEXT)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_caption.offset_top = -BAR_HEIGHT
	_caption.offset_bottom = 0.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_caption)
	_help = Parts.make_label("Пробел: дальше    Esc: пропустить", 14, Parts.FAINT)
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_help.offset_right = -28.0
	_help.offset_bottom = BAR_HEIGHT
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_help)


func _add_shade() -> ColorRect:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	return shade


func _add_button(text: String, action: Callable) -> Button:
	var button: Button = Parts.make_button(BUTTON)
	button.toggle_mode = false
	button.text = text
	button.add_theme_font_override("font", Parts.title_font())
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(func() -> void: _press(action))
	button.focus_entered.connect(func() -> void:
		if _time > MENU_DELAY:
			_sing(&"switch"))
	_menu.add_child(button)
	return button


## Пока кнопки не проступили, случайный пробел из заставки ничего не нажимает.
func _press(action: Callable) -> void:
	if _on_title and not _leaving and _time > MENU_DELAY:
		action.call()
