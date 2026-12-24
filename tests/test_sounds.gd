extends "res://tests/test_case.gd"
## Звуки: все на месте, повторяются там, где надо, и играют в нужный момент.

const Main: GDScript = preload("res://game/main.gd")
const SoundView: GDScript = preload("res://game/sounds/sound_view.gd")

var _main: Main
var _sounds: SoundView


func test_all_sounds_load() -> void:
	for title: StringName in SoundView.SHOTS + SoundView.LOOPS:
		var stream: AudioStreamWAV = load(SoundView.FOLDER % title)
		check(stream != null and stream.get_length() > 0.05, "есть звук: " + title)
		var loops: bool = stream.loop_mode != AudioStreamWAV.LOOP_DISABLED
		check_equal(loops, title in SoundView.LOOPS, "повтор: " + title)


func test_magic_is_heard() -> void:
	await _start()
	_main._cast_requested = true
	await _steps(3)
	check(_heard(&"heat_cast"), "выстрел теплом")
	await _press("spell_2")
	_main._cast_requested = true
	# Второй выстрел ждёт своей очереди.
	await _steps(25)
	check(_heard(&"motion_cast") and _heard(&"motion_hit"), "волна движения")
	_main._session.mage.hurt(100, &"fire")
	await _steps(3)
	check(_heard(&"death"), "смерть")
	await _finish()


func test_fire_loop_follows_fire() -> void:
	await _start()
	await _steps(3)
	check_equal(_sounds._wanted[&"fire_loop"], 0.0, "без огня тихо")
	_main._session.world.add_energy(Vector2i(119, 60), 3.0, 900000)
	await _steps(8)
	check(_sounds._wanted[&"fire_loop"] > 0.3, "огонь трещит")
	await _finish()


func test_world_is_muffled_only_while_needed() -> void:
	await _start()
	await _press("spell_editor")
	await _wait(0.6)
	check(_sounds._muffle.cutoff_hz < 1500.0, "на паузе глухо: %d" % _sounds._muffle.cutoff_hz)
	await _press("spell_editor")
	await _wait(0.8)
	check(_sounds._muffle.cutoff_hz > 12000.0, "снова ясно: %d" % _sounds._muffle.cutoff_hz)
	await _press("mute")
	check(AudioServer.is_bus_mute(0), "M выключает звук")
	await _press("mute")
	check(not AudioServer.is_bus_mute(0), "M включает звук")
	await _finish()


func _heard(title: StringName) -> bool:
	return _sounds._last_played.has(title)


func _start() -> void:
	_main = (load("res://game/main.tscn") as PackedScene).instantiate()
	_sounds = _main.get_node("Sounds")
	tree.root.add_child(_main)
	await tree.process_frame


func _finish() -> void:
	tree.paused = false
	_main.queue_free()
	await tree.process_frame


func _steps(count: int) -> void:
	for n: int in count:
		await tree.physics_frame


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
