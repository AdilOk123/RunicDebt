## Восемь ботов разной ловкости проходят волны, у второй половины дрожит рука: грубая оценка сложности, закон долга и время шага.
## Веселье и понятность они проверить не могут. Запуск: <Godot> --headless --path . -s res://tools/bots/bot.gd
extends SceneTree
const Session: GDScript = preload("res://sim/session.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
func spell(names: Array) -> Variant:
	var s: Variant = load("res://sim/spells/spell.gd").new()
	for r: Variant in load("res://game/spells/rune_book.tres").runes:
		if r.id in names: s.set_rune(r)
	return s
func _initialize() -> void:
	var room: Variant = load("res://game/rooms/first_room.tres"); var mats: Variant = load("res://game/materials/materials.tres"); mats.prepare(30)
	var types: Array[EnemyType] = [load("res://game/enemies/runner.tres"), load("res://game/enemies/shooter.tres")]
	var threads: Array[Thread] = []
	for skill: int in 8:
		var spells: Array = [spell([&"nearby_water",&"heat",&"projectile"]), spell([&"earth",&"motion",&"wave"]), spell([&"enemy",&"heat",&"projectile"])]
		var t: Thread = Thread.new(); t.start(run.bind(skill, room.build_world(mats), spells, room.build_waves(types), room.doors(), room.start_point())); threads.append(t)
	for t: Thread in threads: print(t.wait_to_finish())
	quit()
func run(skill: int, world: Variant, spells: Array, waves: Array[Array], doors: PackedVector2Array, start: Vector2) -> String:
	var r: RandomNumberGenerator = RandomNumberGenerator.new(); r.seed = skill
	var react: int = [20, 30, 45, 60, 75, 30, 45, 60][skill]
	var s: Variant = Session.new(world, load("res://game/player/player_settings.tres"), spells[0], start, waves, doors)
	var wait: int = 0; var hunt: int = 0; var casts: int = 0; var log: String = ""; var last: int = 0; var move: float = 1.0; var flee: int = 0; var away: float = 1.0
	var worst: int = 0; var total: int = 0; var n: int = 0
	var law: Vector2i = Vector2i(s.total_energy(), s.total_motion())
	while n < 60 * 150 and not s.mage.dead and not s.won:
		n += 1; wait -= 1
		var near: Variant = null
		for e: Variant in s.enemies:
			if e.is_here() and (near == null or e.center().distance_to(s.center()) < near.center().distance_to(s.center())): near = e
		var jump: bool = false; var cast: bool = false; var aim: Vector2 = Vector2.RIGHT
		var home: float = 420.0 if s.center().x < 600 else 800.0
		move = signf(home - s.center().x) if absf(home - s.center().x) > 24 else 0.0
		if near != null:
			var to: Vector2 = near.center() - s.center(); aim = to.normalized()
			if to.length() < 90 and near.state in [2, 3]: jump = r.randf() < 0.25; move = -signf(to.x)
			if wait <= 0:
				for k: int in [2, 0]:
					s.choose(spells[k])
					var f: Variant = s.predict_flight(aim)
					if f.position.distance_to(near.center()) < 40: cast = true; break
				if not cast and to.length() < 90: s.choose(spells[1]); cast = true
				if cast: wait = react; casts += 1
				elif to.length() > 130: hunt = 60
			if hunt > 0:
				hunt -= 1
				move = signf(to.x) if absf(to.x) > 100 else 0.0
				if s.body.on_floor and (s.body.crash_speed > 0 or to.y < -60 and n % 50 == 0): jump = true
		for shot: Variant in s.projectiles:
			if shot.owner != null and shot.position.distance_to(s.center()) < 120 and skill % 2 == 0: jump = true
		if s.body.in_water() > 0: jump = true
		if s.mage.just_hurt: flee = 45; away = -away
		if flee > 0: flee -= 1; move = away; jump = jump or flee == 40
		if cast: aim = aim.rotated(deg_to_rad(r.randfn(0.0, [0.0, 0.0, 0.0, 0.0, 8.0, 8.0, 14.0, 14.0][skill])))
		var t0: int = Time.get_ticks_usec()
		s.step(move, jump, true, false, cast, aim)
		var dt: int = Time.get_ticks_usec() - t0; total += dt; worst = maxi(worst, dt)
		if s.wave_number() != last: last = s.wave_number(); log += " в%d@%dс/%dзд" % [last, n / 60, s.mage.health]
	return "реакция %.2f: %s, %d с, выстрелов %d, закон %s, шаг ср %.2f макс %.1f мс |%s" % [react / 60.0, "ПОБЕДА" if s.won else ("погиб " + s.mage.killed_by), n / 60, casts, law == Vector2i(s.total_energy(), s.total_motion()), total / 1000.0 / n, worst / 1000.0, log]
