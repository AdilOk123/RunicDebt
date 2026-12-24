extends Node2D
## Показывает магию: откуда придёт тепло, куда попадёт выстрел, полёт и удар.
## Холодный голубой: здесь заберём. Тёплый оранжевый: сюда отдадим. Красный: платит маг.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const COLD: Color = Color(0.6, 0.92, 1.0)
const HOT: Color = Color(1.0, 0.6, 0.15)
const HOT_CORE: Color = Color(1.0, 0.93, 0.65)
const DEBT: Color = Color(1.0, 0.25, 0.25)
const BAR_SIZE: Vector2 = Vector2(90.0, 10.0)
const BAR_LIFT: float = 62.0
const FLOW_DOTS: int = 36
const FLOW_TIME: float = 0.32
const BURST_TIME: float = 0.3
const TRAIL_LENGTH: int = 9

@onready var _price: Label = $Price

var _session: Session
var _aim: Vector2
var _time: float = 0.0
## Летящие к магу огоньки тепла: откуда и сколько уже летят.
var _flow_from: PackedVector2Array = []
var _flow_age: float = FLOW_TIME
var _burst_places: PackedVector2Array = []
var _burst_ages: PackedFloat32Array = []
var _trail: PackedVector2Array = []


func setup(session: Session) -> void:
	_session = session
	_flow_age = FLOW_TIME
	_burst_places.clear()
	_burst_ages.clear()
	_trail.clear()


## Вызывается после каждого шага игры.
func after_step(aim: Vector2) -> void:
	_aim = aim
	if _session.cast_plan != null:
		_start_flow(_session.cast_plan)
	for place: Vector2 in _session.bursts:
		_burst_places.append(place)
		_burst_ages.append(0.0)
	for projectile: Projectile in _session.projectiles:
		_trail.append(projectile.position)
	while _trail.size() > TRAIL_LENGTH * maxi(0, _session.projectiles.size()):
		_trail.remove_at(0)


func _process(delta: float) -> void:
	# Мигание подсказок не должно замедляться вместе с игрой.
	_time += delta / maxf(Engine.time_scale, 0.01)
	_flow_age += delta
	for n: int in range(_burst_ages.size() - 1, -1, -1):
		_burst_ages[n] += delta
		if _burst_ages[n] > BURST_TIME:
			_burst_ages.remove_at(n)
			_burst_places.remove_at(n)
	_price.visible = _session.plan != null
	if _price.visible:
		_show_price(_session.plan)
	queue_redraw()


func _draw() -> void:
	if _session.plan != null:
		_draw_plan(_session.plan)
	_draw_flow()
	for n: int in _trail.size():
		var share: float = float(n + 1) / _trail.size()
		draw_circle(_trail[n], lerpf(2.0, 7.0, share), Color(HOT, share * 0.45))
	for projectile: Projectile in _session.projectiles:
		draw_circle(projectile.position, 10.0, HOT)
		draw_circle(projectile.position, 6.0, HOT_CORE)
	for n: int in _burst_places.size():
		var share: float = _burst_ages[n] / BURST_TIME
		draw_arc(_burst_places[n], lerpf(8.0, 46.0, sqrt(share)), 0.0, TAU, 32,
			Color(HOT, 1.0 - share), lerpf(9.0, 1.0, share))


func _draw_plan(plan: SpellPlan) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 7.0)
	var from: Vector2 = _session.center()
	for i: int in plan.cells:
		draw_rect(Rect2(_corner_of(i), Vector2.ONE * CellWorld.CELL),
			Color(COLD, lerpf(0.4, 0.75, pulse)))
	# Бегущие к магу точки показывают, что тепло уйдёт отсюда, а не придёт сюда.
	for start: Vector2 in _pick_places(plan, 9):
		var share: float = fposmod(_time * 0.9 + start.x * 0.013 + start.y * 0.007, 1.0)
		draw_circle(_flow_point(start, from, share), 3.0, Color(HOT, sin(share * PI)))

	var hit: Vector2 = _session.predict_hit(_aim)
	draw_dashed_line(from + _aim * 26.0, hit, Color(HOT, 0.85), 2.0, 10.0)
	var blast: float = (_session.spell.form().blast_cells + 0.5) * CellWorld.CELL
	draw_circle(hit, blast, Color(HOT, 0.2))
	draw_arc(hit, blast, 0.0, TAU, 32, HOT, 2.0)

	if plan.from_mage > 0:
		# Докуда маг дотягивается: видно, почему дальняя вода не помогла.
		draw_arc(from, _session.spell.source().reach_cells * CellWorld.CELL, 0.0, TAU, 96,
			Color(COLD, 0.35), 1.5)
		draw_arc(from, 32.0 + 3.0 * pulse, 0.0, TAU, 40, Color(DEBT, lerpf(0.5, 1.0, pulse)),
			5.0 if plan.kills_mage else 3.0)
	# Полоска цены: голубая часть от воды, красная от мага.
	var bar: Vector2 = from + Vector2(-BAR_SIZE.x * 0.5, -BAR_LIFT)
	var world_part: float = BAR_SIZE.x * plan.from_world / plan.needed
	draw_rect(Rect2(bar - Vector2.ONE * 2.0, BAR_SIZE + Vector2.ONE * 4.0), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(bar, Vector2(world_part, BAR_SIZE.y)), COLD)
	draw_rect(Rect2(bar + Vector2(world_part, 0.0),
		Vector2(BAR_SIZE.x - world_part, BAR_SIZE.y)), DEBT)


func _show_price(plan: SpellPlan) -> void:
	if plan.kills_mage:
		_price.text = "ЭТО ТЕБЯ УБЬЁТ"
	elif plan.from_mage == 0:
		_price.text = "Тепло даст вода"
	elif plan.from_world == 0:
		_price.text = "Воды рядом нет: всё тепло из тебя"
	else:
		_price.text = "Рядом мало воды: %d%% тепла из тебя" % ceili(100.0 * plan.from_mage / plan.needed)
	_price.modulate = COLD if plan.from_mage == 0 else DEBT
	var width: float = _price.get_minimum_size().x
	var place: Vector2 = _session.center() + Vector2(-width * 0.5, -BAR_LIFT - 32.0)
	_price.position = Vector2(clampf(place.x, 20.0, 1260.0 - width), maxf(place.y, 20.0))


func _start_flow(plan: SpellPlan) -> void:
	_flow_from = _pick_places(plan, FLOW_DOTS)
	_flow_age = 0.0


func _draw_flow() -> void:
	if _flow_age >= FLOW_TIME:
		return
	for start: Vector2 in _flow_from:
		var share: float = _flow_age / FLOW_TIME
		draw_circle(_flow_point(start, _session.center(), share * share), 4.0, HOT)


## Огонёк летит дугой, чуть поднимаясь над водой.
func _flow_point(from: Vector2, to: Vector2, share: float) -> Vector2:
	return from.lerp(to, share) + Vector2.UP * sin(share * PI) * 26.0


func _pick_places(plan: SpellPlan, count: int) -> PackedVector2Array:
	var places: PackedVector2Array = []
	for n: int in mini(count, plan.cells.size()):
		places.append(_corner_of(plan.cells[n * plan.cells.size() / mini(count, plan.cells.size())])
			+ Vector2.ONE * CellWorld.CELL * 0.5)
	return places


func _corner_of(i: int) -> Vector2:
	return Vector2(i % _session.world.width, i / _session.world.width) * CellWorld.CELL
