## Случайные нажатия в настоящей игре: ищет поломки и нарушения закона долга. Число в конце это сид.
## Запуск: <Godot> --headless --path . --fixed-fps 60 -s res://tools/bots/monkey.gd -- 1
extends SceneTree
const ACTIONS: Array[String] = ["move_left","move_right","jump","cast","cancel_cast","spell_1","spell_2","spell_3","spell_previous","spell_next","spell_editor","ui_cancel","pause","ui_accept","ui_down","ui_right","restart"]
func _initialize() -> void: play.call_deferred()
func play() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = OS.get_cmdline_user_args()[0].to_int()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var session: Object = main._session
	var law: Vector2i = Vector2i(session.total_energy(), session.total_motion())
	var casts: int = 0; var pauses: int = 0; var stuns: int = 0; var deaths: int = 0; var broken: int = 0; var restarts: int = 0
	var was_paused: bool = false; var was_stunned: bool = false; var was_dead: bool = false
	for n: int in 3600:
		if r.randf() < 0.25:
			var name: String = ACTIONS[r.randi_range(0, ACTIONS.size() - 1)]
			if name == "restart" and r.randf() > 0.05: name = "cast"
			var e: InputEventAction = InputEventAction.new()
			e.action = name; e.pressed = r.randf() < 0.55
			Input.parse_input_event(e)
		main._aim = Vector2.from_angle(r.randf_range(-PI, PI)) if r.randf() < 0.1 else main._aim
		await process_frame
		if main._session != session:
			session = main._session; restarts += 1
			law = Vector2i(session.total_energy(), session.total_motion())
		if n % 30 == 0 and Vector2i(session.total_energy(), session.total_motion()) != law: broken += 1
		casts += 1 if session.cast_plan != null and not paused else 0
		pauses += 1 if paused and not was_paused else 0
		stuns += 1 if session.mage.stunned and not was_stunned else 0
		deaths += 1 if session.mage.dead and not was_dead else 0
		if paused != (main._spell_editor.visible or main._pause_menu.visible): broken += 1000
		was_paused = paused; was_stunned = session.mage.stunned; was_dead = session.mage.dead
	print("сид %d: выстрелов %d, пауз %d, оцепенений %d, смертей %d, рестартов %d, НАРУШЕНИЙ %d" % [OS.get_cmdline_user_args()[0].to_int(), casts, pauses, stuns, deaths, restarts, broken])
	quit()
