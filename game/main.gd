extends Node2D
## Главная сцена: читает кнопки, делает шаги игры, показывает результат.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const WorldView: GDScript = preload("res://game/rooms/world_view.gd")
const PlayerView: GDScript = preload("res://game/player/player_view.gd")
const SpellView: GDScript = preload("res://game/spells/spell_view.gd")
const SpellEditor: GDScript = preload("res://game/spells/spell_editor.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const EnemyView: GDScript = preload("res://game/enemies/enemy_view.gd")
const FlashView: GDScript = preload("res://game/spells/flash_view.gd")
const Hud: GDScript = preload("res://game/hud.gd")
const Effects: GDScript = preload("res://game/effects.gd")
const GlowView: GDScript = preload("res://game/glow_view.gd")
const SoundView: GDScript = preload("res://game/sounds/sound_view.gd")
const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const PauseMenu: GDScript = preload("res://game/ui/pause_menu.gd")
const Journal: GDScript = preload("res://game/journal.gd")
## Есть только у разработчика: в сборку этот файл не попадает, поэтому без preload.
const MAGIC_MOUSE: String = "res://game/debug/magic_mouse.gd"
## Скорость времени, пока игрок целится, и как быстро она меняется.
const AIMING_TIME_SCALE: float = 0.15
const TIME_SCALE_CHANGE: float = 9.0
## Удар на миг останавливает время, поэтому чувствуется весомым: сколько секунд и как сильно.
## Последний враг волны падает медленно и красиво.
const HURT_HOLD: Vector2 = Vector2(0.05, 0.05)
const KILL_HOLD: Vector2 = Vector2(0.09, 0.05)
const LAST_KILL_HOLD: Vector2 = Vector2(0.55, 0.28)
## С этим параметром игра сама закрывается через секунду: так сборка проверяет запуск.
const CHECK_ARGUMENT: String = "--check"
## Движку нужно время, чтобы доиграть и отпустить звуки, иначе при выходе он пишет ошибку.
const QUIET_BEFORE_QUIT: float = 0.15
const SPLASH_SPEED: float = 90.0
## Столько шагов после смерти прыжок ещё не начинает заново: игрок мог просто прыгать.
const RESTART_PAUSE: int = 35
const LANTERN: Color = Color(1.0, 0.86, 0.68)
const LANTERN_RADIUS: float = 230.0
const LANTERN_STRENGTH: float = 1.1

@export var room: RoomData
@export var materials: MaterialSet
@export var player_settings: PlayerSettings
## С какими заклинаниями игрок начинает. Сами ресурсы не меняются, меняются их копии.
@export var first_spells: Array[Spell]
@export var rune_book: RuneBook
@export var enemy_types: Array[EnemyType]

@onready var _world_view: WorldView = $World
@onready var _enemy_view: EnemyView = $Enemies
@onready var _player_view: PlayerView = $Player
@onready var _spell_view: SpellView = $Spells
@onready var _flashes: FlashView = $Flashes
@onready var _effects: Effects = $Effects
@onready var _glow: GlowView = $Glow
@onready var _sounds: SoundView = $Sounds
@onready var _spell_editor: SpellEditor = $SpellEditor
@onready var _hud: Hud = $Hud
@onready var _pause_menu: PauseMenu = $PauseMenu

var _session: Session
var _spells: Array[Spell] = []
var _chosen: int = 0
## Где герой был шаг назад: между шагами рисуем плавный переход.
var _previous_feet: Vector2
var _aiming: bool = false
var _cast_requested: bool = false
var _aim: Vector2 = Vector2.RIGHT
var _was_wet: bool = false
var _hold_left: float = 0.0
var _hold_scale: float = 1.0
var _dead_steps: int = 0
var _magic_mouse: Node2D
## Только в собранной игре, в редакторе и тестах null.
var _journal: Journal


func _ready() -> void:
	for spell: Spell in first_spells:
		_spells.append(spell.copy())
	_spell_editor.setup(_spells, rune_book)
	_spell_editor.opened.connect(_stop_aiming)
	_spell_editor.opened.connect(_hud.learn.bind(&"editor"))
	_spell_editor.slot_chosen.connect(_choose_spell)
	_spell_editor.spells_changed.connect(_show_spells)
	_spell_editor.visibility_changed.connect(
		func() -> void: _hud.visible = not _spell_editor.visible)
	_spell_editor.sounded.connect(_sounds.play_interface)
	_pause_menu.opened.connect(_stop_aiming)
	_pause_menu.sounded.connect(_sounds.play_interface)
	_pause_menu.restart_chosen.connect(_restart)
	_pause_menu.quit_chosen.connect(_quit_softly)
	if OS.has_feature("editor"):
		_magic_mouse = (load(MAGIC_MOUSE) as GDScript).new()
		add_child(_magic_mouse)
	elif CHECK_ARGUMENT not in OS.get_cmdline_user_args():
		_journal = Journal.new()
		_journal.start(OS.get_executable_path().get_base_dir())
		OS.add_logger(_journal)
	_restart()
	_show_spells()
	get_tree().auto_accept_quit = false
	if CHECK_ARGUMENT in OS.get_cmdline_user_args():
		# Эту строку сборка ищет в журнале проверки: до самой игры дошли.
		print("GAME STARTED")
		get_tree().create_timer(1.0).timeout.connect(_quit_softly)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_tree().auto_accept_quit = true
	if _journal != null:
		OS.remove_logger(_journal)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit_softly()


func _quit_softly() -> void:
	if _journal != null:
		_journal.finish_run(_session, "вышел из игры")
	get_tree().paused = true
	_sounds.fall_silent()
	await get_tree().create_timer(QUIET_BEFORE_QUIT, true, false, true).timeout
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var slot: int = SpellEditor.slot_of(event, _spells.size())
	if event.is_action_pressed("spell_previous"):
		slot = posmod(_chosen - 1, _spells.size())
	elif event.is_action_pressed("spell_next"):
		slot = (_chosen + 1) % _spells.size()
	if slot >= 0:
		_choose_spell(slot)
		_sounds.play_interface(&"switch", 1.0 + slot * 0.12)
		_hud.learn(&"switch")


func _physics_process(_delta: float) -> void:
	var jump_pressed: bool = Input.is_action_just_pressed("jump")
	_dead_steps = _dead_steps + 1 if _session.mage.dead else 0
	if Input.is_action_just_pressed("restart") or _dead_steps > RESTART_PAUSE and jump_pressed:
		_restart()
		return
	_previous_feet = _feet()
	if _cast_requested:
		_hud.learn(&"cast")
	_session.step(
		Input.get_axis("move_left", "move_right"), jump_pressed, Input.is_action_pressed("jump"),
		_aiming, _cast_requested, _aim)
	_cast_requested = false
	_world_view.refresh()
	_spell_view.after_step(_aim)
	_enemy_view.after_step()
	_flashes.after_step(_session.cast_aim)
	_effects.after_step()
	_feel_blows()
	_sounds.after_step()
	_watch_splash()
	if _journal != null:
		_journal.after_step(_session)
	if _session.cast_plan != null:
		_player_view.on_cast(_session.cast_aim)
	if absf(_session.body.speed_x) > player_settings.run_speed * 0.8:
		_hud.learn(&"run")
	if _session.body.just_jumped:
		_player_view.on_jumped()
		_hud.learn(&"jump")
	if _session.body.landing_speed > 0.0:
		_player_view.on_landed(_session.body.landing_speed)
	if _session.body.step_shift != 0.0:
		# Плавность подъёма целиком на рисунке, поэтому прошлую точку тоже сдвигаем.
		_previous_feet.y += _session.body.step_shift
		_player_view.on_stepped(_session.body.step_shift)


func _process(delta: float) -> void:
	_read_aim()
	# Прицел читаем каждый кадр: при замедлении шаги игры идут редко.
	var real_delta: float = delta / Engine.time_scale
	var wanted: float = AIMING_TIME_SCALE if _aiming else 1.0
	_hold_left -= real_delta
	if _hold_left > 0.0:
		Engine.time_scale = minf(wanted, _hold_scale)
	else:
		Engine.time_scale = move_toward(Engine.time_scale, wanted, TIME_SCALE_CHANGE * real_delta)
	_player_view.position = _previous_feet.lerp(_feet(), Engine.get_physics_interpolation_fraction())
	_player_view.animate(
		delta, _session.body.speed_x / player_settings.run_speed, _session.body.on_floor)
	_player_view.blinking = _session.mage.is_immune() and not _session.mage.dead
	var essence_color: Color = RuneIcons.color(_session.spell.runes[1])
	_player_view.hold_spell(real_delta, _aim, _session.plan != null, essence_color)
	_light_up()
	_sounds.aiming = _session.plan != null
	transform = _effects.view_transform(real_delta)
	_hud.show_session(_session, real_delta)
	if _journal != null:
		_journal.after_frame(real_delta)


## Попадание, гибель врага и конец волны на миг замедляют время.
func _feel_blows() -> void:
	if _session.wave_cleared:
		_hold(LAST_KILL_HOLD)
	elif not _session.fallen.is_empty():
		_hold(KILL_HOLD)
	elif _session.enemies.any(func(enemy: Enemy) -> bool: return enemy.vitals.just_hurt):
		_hold(HURT_HOLD)


func _hold(length_and_scale: Vector2) -> void:
	_hold_left = length_and_scale.x
	_hold_scale = length_and_scale.y


## Герой влетел в воду или выскочил из неё: брызги и звук тем сильнее, чем быстрее.
func _watch_splash() -> void:
	var share: float = _session.world.liquid_share(_session.body.x, _session.body.y,
		player_settings.body_width, player_settings.body_height)
	var wet: bool = share > (0.05 if _was_wet else 0.2)
	if wet != _was_wet and absf(_session.body.speed_y) > SPLASH_SPEED:
		var strength: float = clampf(absf(_session.body.speed_y) / player_settings.max_fall_speed, 0.3, 1.0)
		_effects.splash(_feet(), strength)
		_sounds.on_splash(_feet(), strength)
	_was_wet = wet


## Всё, что светится: огонёк в руке, снаряды, удары.
func _light_up() -> void:
	var hand: Vector2 = _player_view.hand_place()
	var color: Color = _player_view.hand_color()
	_glow.start_frame()
	if not _session.mage.dead:
		_world_view.add_light(hand, LANTERN_RADIUS, LANTERN.lerp(color, 0.3), LANTERN_STRENGTH)
		_glow.add(hand, 26.0, Color(color, 0.75))
		_glow.add(hand, 7.0, Color.WHITE)
	_enemy_view.light_up(_world_view, _glow)
	_flashes.light_up(_world_view, _glow)
	_spell_view.light_up(_world_view, _glow)
	_world_view.show_lights()


func _read_aim() -> void:
	if _magic_mouse != null and Input.is_action_just_pressed("debug_toggle"):
		_magic_mouse.visible = not _magic_mouse.visible
	if _magic_mouse != null and _magic_mouse.visible or _session.mage.dead:
		_aiming = false
		return
	var stick: Vector2 = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	if stick != Vector2.ZERO:
		_aim = stick.normalized()
	elif Input.get_last_mouse_velocity() != Vector2.ZERO or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var to_mouse: Vector2 = get_local_mouse_position() - _session.center()
		if to_mouse.length() > 1.0:
			_aim = to_mouse.normalized()
	if Input.is_action_just_pressed("cast"):
		_aiming = true
	if Input.is_action_just_pressed("cancel_cast"):
		_aiming = false
	if Input.is_action_just_released("cast") and _aiming:
		_aiming = false
		_cast_requested = true
		# Сразу возвращаем время, чтобы выстрел не запаздывал.
		Engine.time_scale = 1.0


func _choose_spell(slot: int) -> void:
	_chosen = slot
	_spell_editor.remember_slot(slot)
	_session.choose(_spells[slot])
	_show_spells()


func _show_spells() -> void:
	_hud.show_spells(_spells, _chosen)


## Экран сборки или пауза открылись посреди прицеливания: выстрела не будет.
func _stop_aiming() -> void:
	_sounds.aiming = false
	_aiming = false
	_cast_requested = false
	_session.plan = null
	_hold_left = 0.0
	Engine.time_scale = 1.0


## Комната и герой с самого начала. Собранные заклинания остаются.
func _restart() -> void:
	if _journal != null:
		if _session != null:
			_journal.finish_run(_session, "начал заново")
		_journal.start_run()
	_session = Session.new(
		room.build_world(materials), player_settings, _spells[_chosen], room.start_point(),
		room.build_waves(enemy_types), room.doors())
	_aiming = false
	_cast_requested = false
	_hold_left = 0.0
	_world_view.show_world(_session.world)
	_spell_view.setup(_session)
	_flashes.setup(_session)
	_enemy_view.setup(_session)
	_effects.setup(_session)
	_dead_steps = 0
	_sounds.setup(_session)
	_was_wet = false
	if _magic_mouse != null:
		_magic_mouse.call("setup", _session.world)
	_previous_feet = _feet()
	_player_view.on_respawned()


func _feet() -> Vector2:
	return Vector2(_session.body.x + player_settings.body_width * 0.5,
		_session.body.y + player_settings.body_height)
