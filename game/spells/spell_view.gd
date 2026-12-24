extends Node2D
## Показывает магию: откуда придёт энергия, куда попадёт выстрел, полёт и удар.
## Бледные клетки: здесь заберём. Оранжевое: тепло. Зелёное: движение. Красное: платит маг.
## Тепло рисуется кругами, движение ромбами и стрелками, чтобы различать не только цветом.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
## Что станет с источником: замёрзнет или застынет.
const TAKEN: Dictionary[Rune.Essence, Color] = {
	Rune.Essence.HEAT: Color(0.6, 0.92, 1.0), Rune.Essence.MOTION: Color(0.76, 0.76, 0.9)}
const GIVEN: Dictionary[Rune.Essence, Color] = {
	Rune.Essence.HEAT: Color(1.0, 0.6, 0.15), Rune.Essence.MOTION: Color(0.45, 0.95, 0.55)}
const CORE: Dictionary[Rune.Essence, Color] = {
	Rune.Essence.HEAT: Color(1.0, 0.93, 0.65), Rune.Essence.MOTION: Color(0.88, 1.0, 0.88)}
const NAME: Dictionary[Rune.Essence, String] = {
	Rune.Essence.HEAT: "тепло", Rune.Essence.MOTION: "движение"}
const NAME_PART: Dictionary[Rune.Essence, String] = {
	Rune.Essence.HEAT: "тепла", Rune.Essence.MOTION: "движения"}
const DEBT: Color = Color(1.0, 0.25, 0.25)
const WorldView: GDScript = preload("res://game/rooms/world_view.gd")
const GlowView: GDScript = preload("res://game/glow_view.gd")
const BAR_SIZE: Vector2 = Vector2(90.0, 10.0)
const BAR_LIFT: float = 62.0
const FLOW_DOTS: int = 36
const FLOW_TIME: float = 0.32
const BURST_TIME: float = 0.3
const TRAIL_LENGTH: int = 9
## Толчок с такой скоростью рисуется стрелкой наибольшей длины.
const LONG_ARROW_SPEED: float = 760.0
const LONG_ARROW: float = 80.0

@onready var _price: Label = $Price

var _session: Session
var _aim: Vector2
var _time: float = 0.0
## Летящие к магу огоньки: откуда, чего и сколько уже летят.
var _flow_from: PackedVector2Array = []
var _flow_essence: Rune.Essence
var _flow_age: float = FLOW_TIME
## Недавние удары снарядов и волны, и сколько секунд прошло.
var _bursts: Dictionary[Projectile, float] = {}
var _waves: Dictionary[Wave, float] = {}
var _trails: Dictionary[Projectile, PackedVector2Array] = {}


func setup(session: Session) -> void:
	_session = session
	_flow_age = FLOW_TIME
	_bursts.clear()
	_waves.clear()
	_trails.clear()


## Вызывается после каждого шага игры.
func after_step(aim: Vector2) -> void:
	_aim = aim
	if _session.cast_plan != null:
		_flow_from = _pick_places(_session.cast_plan, FLOW_DOTS)
		_flow_essence = _session.cast_plan.essence
		_flow_age = 0.0
	for projectile: Projectile in _session.bursts:
		_bursts[projectile] = 0.0
		_trails.erase(projectile)
	for wave: Wave in _session.waves:
		_waves[wave] = 0.0
	for projectile: Projectile in _session.projectiles:
		var trail: PackedVector2Array = _trails.get(projectile, PackedVector2Array())
		trail.append(projectile.position)
		if trail.size() > TRAIL_LENGTH:
			trail.remove_at(0)
		_trails[projectile] = trail


## Снаряды, удары и волны освещают комнату вокруг.
func light_up(world_view: WorldView, glow: GlowView) -> void:
	for projectile: Projectile in _session.projectiles:
		var place: Vector2 = _place_of(projectile)
		var color: Color = GIVEN[projectile.essence]
		world_view.add_light(place, 210.0, color, 1.6)
		glow.add(place, 46.0, Color(color, 0.8))
	for projectile: Projectile in _bursts:
		var fade: float = 1.0 - _bursts[projectile] / BURST_TIME
		var color: Color = GIVEN[projectile.essence]
		world_view.add_light(projectile.position, 330.0, color, 2.6 * fade)
		glow.add(projectile.position, 100.0, Color(color, fade))
	for wave: Wave in _waves:
		var share: float = _waves[wave] / BURST_TIME
		var place: Vector2 = wave.origin + wave.direction * 90.0 * sqrt(share)
		world_view.add_light(place, 260.0, GIVEN[wave.essence], 2.2 * (1.0 - share))
		glow.add(place, 80.0, Color(GIVEN[wave.essence], 0.6 * (1.0 - share)))


## Снаряд между шагами игры движется плавно, иначе при замедлении он скачет.
func _place_of(projectile: Projectile) -> Vector2:
	var trail: PackedVector2Array = _trails.get(projectile, PackedVector2Array())
	if trail.size() < 2:
		return projectile.position
	return trail[trail.size() - 2].lerp(
		trail[trail.size() - 1], Engine.get_physics_interpolation_fraction())


func _process(delta: float) -> void:
	# Мигание подсказок не должно замедляться вместе с игрой.
	_time += delta / maxf(Engine.time_scale, 0.01)
	_flow_age += delta
	for projectile: Projectile in _bursts.keys():
		_bursts[projectile] += delta
		if _bursts[projectile] > BURST_TIME:
			_bursts.erase(projectile)
	for wave: Wave in _waves.keys():
		_waves[wave] += delta
		if _waves[wave] > BURST_TIME:
			_waves.erase(wave)
	_price.visible = _session.plan != null
	if _price.visible:
		_show_price(_session.plan)
	queue_redraw()


func _draw() -> void:
	if _session.plan != null:
		_draw_plan(_session.plan)
	_draw_flow()
	for wave: Wave in _waves:
		_draw_wave(wave, _waves[wave] / BURST_TIME)
	for projectile: Projectile in _trails:
		var trail: PackedVector2Array = _trails[projectile]
		for n: int in trail.size() - 1:
			var share: float = float(n + 1) / trail.size()
			draw_circle(trail[n], lerpf(2.0, 7.0, share),
				Color(_color_of(projectile), share * 0.45))
	for projectile: Projectile in _session.projectiles:
		var place: Vector2 = _place_of(projectile)
		if projectile.owner != null:
			draw_arc(place, 12.0, 0.0, TAU, 24, DEBT, 3.0)
		_draw_mark(place, 9.0, projectile.essence, _color_of(projectile))
		_draw_mark(place, 5.0, projectile.essence, CORE[projectile.essence])
	for projectile: Projectile in _bursts:
		var share: float = _bursts[projectile] / BURST_TIME
		draw_arc(projectile.position,
			lerpf(8.0, (projectile.blast_cells + 3.5) * CellWorld.CELL, sqrt(share)), 0.0, TAU, 32,
			Color(GIVEN[projectile.essence], 1.0 - share), lerpf(9.0, 1.0, share))


func _draw_plan(plan: SpellPlan) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 7.0)
	var from: Vector2 = _session.center()
	for i: int in plan.cells:
		_draw_cell(i, Color(TAKEN[plan.essence], lerpf(0.4, 0.75, pulse)))
	for enemy: Enemy in plan.enemies:
		_draw_grip(enemy.box().grow(7.0 + 3.0 * pulse), TAKEN[plan.essence])
	# Бегущие к магу точки показывают, что энергия уйдёт отсюда, а не придёт сюда.
	for start: Vector2 in _pick_places(plan, 9):
		var share: float = fposmod(_time * 0.9 + start.x * 0.013 + start.y * 0.007, 1.0)
		_draw_mark(_flow_point(start, from, share), 3.5, plan.essence,
			Color(GIVEN[plan.essence], sin(share * PI)))

	if _session.spell.form().delivery == Rune.Delivery.PROJECTILE:
		_draw_flight(from)
	else:
		_draw_fans(from)

	if plan.from_mage > 0:
		if _session.spell.source().origin != Rune.Origin.SELF:
			# Докуда маг дотягивается: видно, почему дальний источник не помог.
			draw_arc(from, _session.spell.source().reach_cells * CellWorld.CELL, 0.0, TAU, 96,
				Color(TAKEN[plan.essence], 0.35), 1.5)
		draw_arc(from, 32.0 + 3.0 * pulse, 0.0, TAU, 40, Color(DEBT, lerpf(0.5, 1.0, pulse)),
			5.0 if plan.kills_mage or plan.stuns_mage else 3.0)
	# Полоска цены: бледная часть от воды, красная от мага.
	var bar: Vector2 = from + Vector2(-BAR_SIZE.x * 0.5, -BAR_LIFT)
	var world_part: float = BAR_SIZE.x * plan.from_world / plan.needed
	draw_rect(Rect2(bar - Vector2.ONE * 2.0, BAR_SIZE + Vector2.ONE * 4.0), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(bar, Vector2(world_part, BAR_SIZE.y)), TAKEN[plan.essence])
	draw_rect(Rect2(bar + Vector2(world_part, 0.0),
		Vector2(BAR_SIZE.x - world_part, BAR_SIZE.y)), DEBT)


## Путь снаряда со всеми отскоками и место удара.
func _draw_flight(from: Vector2) -> void:
	var flight: Projectile = _session.predict_flight(_aim)
	var color: Color = GIVEN[flight.essence]
	var points: PackedVector2Array = flight.turns
	points.append(flight.position)
	var start: Vector2 = from + _aim * 26.0
	for point: Vector2 in points:
		draw_dashed_line(start, point, Color(color, 0.85), 2.0, 10.0)
		start = point
	for turn: Vector2 in flight.turns:
		_draw_mark(turn, 5.0, flight.essence, color)
	var blast: float = (flight.blast_cells + 0.5) * CellWorld.CELL
	draw_circle(flight.position, blast, Color(color, 0.2))
	draw_arc(flight.position, blast, 0.0, TAU, 32, color, 2.0)
	_draw_push(from, _session.push_from_projectile(flight, from))


## Веер волны: бледно всё, где она пройдёт, ярко клетки, которым она что-то отдаст.
func _draw_fans(from: Vector2) -> void:
	var waves: Array[Wave] = _session.predict_waves(_aim)
	for wave: Wave in waves:
		var color: Color = GIVEN[wave.essence]
		for i: int in wave.fan:
			_draw_cell(i, Color(color, 0.16))
		for i: int in wave.cells:
			if wave.essence == Rune.Essence.HEAT or _is_water(i):
				_draw_cell(i, Color(color, 0.55))
	_draw_push(from, _session.push_from_waves(waves))


## Волна бежит от мага: светятся клетки, до которых она как раз дошла.
func _draw_wave(wave: Wave, share: float) -> void:
	if wave.fan.is_empty():
		return
	var reach: float = _middle_of(wave.fan[wave.fan.size() - 1]).distance_to(wave.origin)
	var front: float = reach * sqrt(share)
	for i: int in wave.fan:
		var behind: float = front - _middle_of(i).distance_to(wave.origin)
		if behind > 0.0:
			_draw_cell(i, Color(GIVEN[wave.essence],
				maxf(0.0, 1.0 - behind / (reach * 0.45)) * (1.0 - share * 0.6)))


## Стрелка: куда бросит самого мага.
func _draw_push(from: Vector2, push: Vector2) -> void:
	if push.length() < 40.0:
		return
	var way: Vector2 = push.normalized()
	var tip: Vector2 = from + way * (30.0 + LONG_ARROW * minf(1.0, push.length() / LONG_ARROW_SPEED))
	var color: Color = CORE[Rune.Essence.MOTION]
	draw_line(from + way * 30.0, tip, color, 4.0)
	draw_colored_polygon(PackedVector2Array([
		tip + way * 12.0, tip + way.orthogonal() * 9.0, tip - way.orthogonal() * 9.0]), color)


func _show_price(plan: SpellPlan) -> void:
	if plan.kills_mage:
		_price.text = "ЭТО ТЕБЯ УБЬЁТ"
	elif plan.stuns_mage:
		_price.text = "ТЫ ОЦЕПЕНЕЕШЬ"
	elif plan.from_mage == 0:
		_price.text = "%s даст %s" % [NAME[plan.essence].capitalize(),
			"вода" if plan.enemies.is_empty() else "враг"]
	elif _session.spell.source().origin == Rune.Origin.SELF:
		_price.text = "Всё %s из тебя" % NAME[plan.essence]
	elif _session.spell.source().origin == Rune.Origin.ENEMY:
		_price.text = "Рядом нет врага: всё %s из тебя" % NAME[plan.essence] \
			if plan.from_world == 0 else "Враг почти пуст: %d%% %s из тебя" % [
				ceili(100.0 * plan.from_mage / plan.needed), NAME_PART[plan.essence]]
	elif plan.from_world == 0:
		_price.text = "Воде рядом нечего отдать: всё %s из тебя" % NAME[plan.essence]
	else:
		_price.text = "Рядом мало воды: %d%% %s из тебя" % [
			ceili(100.0 * plan.from_mage / plan.needed), NAME_PART[plan.essence]]
	_price.modulate = TAKEN[plan.essence] if plan.from_mage == 0 else DEBT
	var width: float = _price.get_minimum_size().x
	var place: Vector2 = _session.center() + Vector2(-width * 0.5, -BAR_LIFT - 32.0)
	_price.position = Vector2(clampf(place.x, 20.0, 1260.0 - width), maxf(place.y, 20.0))


func _draw_flow() -> void:
	if _flow_age >= FLOW_TIME:
		return
	var share: float = _flow_age / FLOW_TIME
	for start: Vector2 in _flow_from:
		_draw_mark(_flow_point(start, _session.center(), share * share), 4.5,
			_flow_essence, GIVEN[_flow_essence])


## Чужой снаряд красный и в кольце: его не спутать со своим.
func _color_of(projectile: Projectile) -> Color:
	return GIVEN[projectile.essence] if projectile.owner == null else DEBT


## Тепло рисуем кругом, движение ромбом.
func _draw_mark(place: Vector2, size: float, essence: Rune.Essence, color: Color) -> void:
	if essence == Rune.Essence.HEAT:
		draw_circle(place, size, color)
	else:
		size *= 1.3
		draw_colored_polygon(PackedVector2Array([
			place + Vector2(size, 0.0), place + Vector2(0.0, size),
			place - Vector2(size, 0.0), place - Vector2(0.0, size)]), color)


## Уголки вокруг врага, у которого сейчас заберём.
func _draw_grip(area: Rect2, color: Color) -> void:
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var place: Vector2 = area.position + area.size * corner
		var inward: Vector2 = Vector2.ONE - corner * 2.0
		draw_line(place, place + Vector2(inward.x * 10.0, 0.0), color, 3.0)
		draw_line(place, place + Vector2(0.0, inward.y * 10.0), color, 3.0)


func _draw_cell(i: int, color: Color) -> void:
	draw_rect(Rect2(_corner_of(i), Vector2.ONE * CellWorld.CELL), color)


## Огонёк летит дугой, чуть поднимаясь над водой.
func _flow_point(from: Vector2, to: Vector2, share: float) -> Vector2:
	return from.lerp(to, share) + Vector2.UP * sin(share * PI) * 26.0


func _pick_places(plan: SpellPlan, count: int) -> PackedVector2Array:
	var places: PackedVector2Array = []
	for n: int in (mini(count, 14) if not plan.enemies.is_empty() else 0):
		var area: Rect2 = plan.enemies[n % plan.enemies.size()].box()
		places.append(area.position + area.size * Vector2(fmod(n * 0.37, 1.0), fmod(n * 0.61, 1.0)))
	for n: int in mini(count, plan.cells.size()):
		places.append(_middle_of(plan.cells[n * plan.cells.size() / mini(count, plan.cells.size())]))
	return places


func _is_water(i: int) -> bool:
	return _session.world.is_liquid(i % _session.world.width, i / _session.world.width)


func _middle_of(i: int) -> Vector2:
	return _corner_of(i) + Vector2.ONE * CellWorld.CELL * 0.5


func _corner_of(i: int) -> Vector2:
	return Vector2(i % _session.world.width, i / _session.world.width) * CellWorld.CELL
