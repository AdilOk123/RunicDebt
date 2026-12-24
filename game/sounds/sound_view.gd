extends Node
## Озвучивает игру: смотрит, что случилось за шаг, и играет нужный звук.
## На правила не влияет. Сами звуки создаёт tools/sounds/make_sounds.gd.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
const FOLDER: String = "res://game/sounds/%s.wav"
const SHOTS: Array[StringName] = [
	&"step", &"jump", &"land", &"splash", &"heat_cast", &"heat_hit", &"motion_cast",
	&"motion_hit", &"bounce", &"freeze", &"still", &"stun", &"death", &"wave_clear",
	&"hurt", &"enemy_hurt", &"enemy_fall", &"growl", &"lunge", &"charge", &"enemy_shot",
	&"appear", &"win", &"pick", &"switch", &"open", &"close"]
const LOOPS: Array[StringName] = [
	&"aim_loop", &"fire_loop", &"water_loop", &"steam_loop", &"cave_loop"]
const WORLD_BUS: StringName = &"World"
const INTERFACE_BUS: StringName = &"Interface"
## Сколько звуков одновременно. Лишние вытесняют самый старый.
const VOICES: int = 14
const PITCH_SPREAD: float = 0.07
## Один и тот же звук не чаще, иначе он гремит.
const SHORTEST_GAP_MSEC: int = 45
const STEP_LENGTH: float = 74.0
const EARTH_LOUDNESS: float = 0.55
const SOFT_LANDING: float = 220.0
const HARD_LANDING: float = 700.0
## Сколько клеток звучат в полную силу.
const LOUD_FIRE: float = 70.0
const LOUD_STEAM: float = 50.0
const LOUD_WATER: float = 250.0
const FADE_SPEED: float = 5.0
## Пока игрок целится или собирает заклинание, мир звучит глухо, как сквозь стену.
const OPEN_CUTOFF: float = 20000.0
const MUFFLED_CUTOFF: float = 700.0

## Игрок целится: заклинание гудит в руке, мир звучит глухо.
var aiming: bool = false

## Своё случайное число: звук не должен влиять на повтор игры.
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary[StringName, AudioStream] = {}
var _voices: Array[AudioStreamPlayer2D] = []
var _next_voice: int = 0
var _interface: AudioStreamPlayer = AudioStreamPlayer.new()
var _loops: Dictionary[StringName, AudioStreamPlayer] = {}
var _wanted: Dictionary[StringName, float] = {}
var _last_played: Dictionary[StringName, int] = {}
var _muffle: AudioEffectLowPassFilter
var _session: Session
var _walked: float = 0.0
var _was_dead: bool = false
var _turns: Dictionary[Projectile, int] = {}
var _states: Dictionary[Enemy, Enemy.State] = {}
var _stunned: Dictionary[Enemy, bool] = {}
var _was_won: bool = false


func _ready() -> void:
	for title: StringName in SHOTS + LOOPS:
		_streams[title] = load(FOLDER % title)
	for n: int in VOICES:
		var voice: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		voice.bus = WORLD_BUS
		voice.panning_strength = 0.6
		voice.max_distance = 3000.0
		add_child(voice)
		_voices.append(voice)
	_interface.bus = INTERFACE_BUS
	_interface.max_polyphony = 4
	add_child(_interface)
	for title: StringName in LOOPS:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = _streams[title]
		# Гул прицела слышен ясно: он не часть мира.
		player.bus = INTERFACE_BUS if title == &"aim_loop" else WORLD_BUS
		player.volume_linear = 0.0
		add_child(player)
		_loops[title] = player
		_wanted[title] = 0.0
	_wanted[&"cave_loop"] = 1.0
	_muffle = AudioServer.get_bus_effect(AudioServer.get_bus_index(WORLD_BUS), 0)


func _exit_tree() -> void:
	_muffle.cutoff_hz = OPEN_CUTOFF


func setup(session: Session) -> void:
	_session = session
	_walked = 0.0
	_was_dead = false
	_stunned.clear()
	_turns.clear()
	_states.clear()
	_was_won = false


## Игра закрывается: замолкаем насовсем.
func fall_silent() -> void:
	set_process(false)
	for player: Node in get_children():
		player.call("stop")


## Вызывается после каждого шага игры.
func after_step() -> void:
	_hear_mage()
	_hear_magic()
	_hear_enemies()
	_hear_world()


## Герой вошёл в воду или вылетел из неё.
func on_splash(place: Vector2, strength: float) -> void:
	play(&"splash", place, strength)


## Звук экрана сборки. pitch 1.0 обычная высота.
func play_interface(title: StringName, pitch: float = 1.0) -> void:
	_interface.stream = _streams[title]
	_interface.pitch_scale = pitch
	_interface.play()


func play(title: StringName, place: Vector2, loudness: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_played.get(title, -SHORTEST_GAP_MSEC) < SHORTEST_GAP_MSEC:
		return
	_last_played[title] = now
	var voice: AudioStreamPlayer2D = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = _streams[title]
	voice.position = place
	voice.volume_linear = loudness
	voice.pitch_scale = _random.randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	voice.play()


## Клавиша M выключает и включает весь звук. Работает и на паузе.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("mute"):
		AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))


func _process(delta: float) -> void:
	# Замедление времени звук не растягивает.
	delta /= maxf(Engine.time_scale, 0.01)
	_wanted[&"aim_loop"] = 1.0 if aiming else 0.0
	var muffled: bool = aiming or get_tree().paused
	var cutoff: float = MUFFLED_CUTOFF if muffled else OPEN_CUTOFF
	# Ухо слышит частоты по отношению, а не по разнице, поэтому скользим по логарифму.
	_muffle.cutoff_hz = exp(lerpf(log(_muffle.cutoff_hz), log(cutoff), 1.0 - exp(-9.0 * delta)))
	for title: StringName in LOOPS:
		var player: AudioStreamPlayer = _loops[title]
		var loudness: float = lerpf(
			player.volume_linear, _wanted[title], 1.0 - exp(-FADE_SPEED * delta))
		if loudness < 0.002 and _wanted[title] == 0.0:
			player.stop()
			loudness = 0.0
		elif not player.playing:
			# С разных мест, чтобы повторы не совпадали.
			player.play(_random.randf() * player.stream.get_length())
		player.volume_linear = loudness


func _hear_mage() -> void:
	var feet: Vector2 = _session.center()
	if _session.body.just_jumped:
		play(&"jump", feet)
	if _session.body.landing_speed > SOFT_LANDING:
		play(&"land", feet, lerpf(0.25, 1.0,
			clampf(inverse_lerp(SOFT_LANDING, HARD_LANDING, _session.body.landing_speed), 0.0, 1.0)))
		_walked = 0.0
	if _session.body.on_floor:
		_walked += absf(_session.body.speed_x) / CellWorld.STEPS_PER_SECOND
		if _walked > STEP_LENGTH:
			_walked = 0.0
			play(&"step", feet)
	if _session.mage.just_hurt:
		play(&"hurt", feet)
	if _session.mage.dead and not _was_dead:
		play(&"death", feet)
	_was_dead = _session.mage.dead


func _hear_magic() -> void:
	if _session.cast_plan != null:
		var heat: bool = _session.cast_plan.essence == Rune.Essence.HEAT
		play(&"heat_cast" if heat else &"motion_cast", _session.center())
		# Источник слышно отдельно и с его стороны: там забрали. Земля звучит глуше.
		play(&"freeze" if heat else &"still", _source_of(_session.cast_plan),
			1.0 if _session.cast_plan.from_source > 0 else EARTH_LOUDNESS)
	for projectile: Projectile in _session.bursts:
		play(&"heat_hit" if projectile.essence == Rune.Essence.HEAT else &"motion_hit",
			projectile.position)
		_turns.erase(projectile)
	for wave: Wave in _session.waves:
		play(&"heat_hit" if wave.essence == Rune.Essence.HEAT else &"motion_hit",
			wave.origin, 0.65)
	for projectile: Projectile in _session.projectiles:
		if projectile.turns.size() > _turns.get(projectile, 0):
			play(&"bounce", projectile.position)
		_turns[projectile] = projectile.turns.size()


func _hear_enemies() -> void:
	for enemy: Enemy in _session.enemies:
		if enemy.vitals.just_hurt:
			play(&"enemy_hurt", enemy.center())
		if enemy.vitals.stunned and not _stunned.get(enemy, false):
			play(&"stun", enemy.center())
		_stunned[enemy] = enemy.vitals.stunned
		if _states.get(enemy, -1) != enemy.state:
			_states[enemy] = enemy.state
			var lunges: bool = enemy.type.attack == EnemyType.Attack.LUNGE
			match enemy.state:
				Enemy.State.APPEARING:
					play(&"appear", enemy.center())
				Enemy.State.PREPARING:
					play(&"growl" if lunges else &"charge", enemy.center())
				Enemy.State.ATTACKING:
					play(&"lunge", enemy.center())
	for shot: Projectile in _session.shots:
		play(&"enemy_shot", shot.position)
	for enemy: Enemy in _session.fallen:
		_states.erase(enemy)
		_stunned.erase(enemy)
		play(&"freeze" if enemy.vitals.killed_by in [&"cold", &"ice"] else &"enemy_fall",
			enemy.center(), 1.5 if enemy.vitals.killed_by == &"cold" else 1.0)
	if _session.won and not _was_won:
		play_interface(&"win")
	elif _session.wave_cleared and not _session.won:
		play_interface(&"wave_clear")
	_was_won = _session.won


func _hear_world() -> void:
	_wanted[&"fire_loop"] = _fullness(&"fire", LOUD_FIRE)
	_wanted[&"steam_loop"] = _fullness(&"steam", LOUD_STEAM)
	_wanted[&"water_loop"] = _fullness(&"water", LOUD_WATER)


## Несколько клеток уже слышно, а сотня не оглушает.
func _fullness(id: StringName, loud: float) -> float:
	return sqrt(minf(1.0, _session.world.count_of(id) / loud))


func _source_of(plan: SpellPlan) -> Vector2:
	if not plan.enemies.is_empty():
		return plan.enemies[0].center()
	for cells: PackedInt32Array in [plan.cells, plan.earth_cells]:
		if not cells.is_empty():
			return _place_of(cells[0])
	return _session.center()


func _place_of(i: int) -> Vector2:
	return Vector2(i % _session.world.width, i / _session.world.width) * CellWorld.CELL
