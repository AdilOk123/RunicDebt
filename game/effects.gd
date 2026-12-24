extends Node2D
## Мелочи, от которых мир живой: искры, осколки, брызги, иней, пылинки и тряска экрана.
## Только картинка. На правила и на энергию не влияет.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
const EnemyView: GDScript = preload("res://game/enemies/enemy_view.gd")
const DOT: float = 2.0
const MOST: int = 900
## Быстрая искра рисуется чёрточкой.
const STREAK_SPEED: float = 130.0
const STREAK_TIME: float = 0.02
## Тяжёлые осколки отскакивают от камня.
const BOUNCING_WEIGHT: float = 300.0
## Насколько картинка приближается от удара и как быстро возвращается.
const KILL_ZOOM: float = 0.022
const LAST_KILL_ZOOM: float = 0.055
const ZOOM_RECOVERY: float = 5.0
const LOOKS_PER_STEP: int = 70
const DUST_COUNT: int = 34
const EMBER: Color = Color(1.0, 0.6, 0.2)
const EMBER_HOT: Color = Color(1.0, 0.92, 0.6)
const DROP: Color = Color(0.5, 0.85, 1.0)
const SNOW: Color = Color(0.85, 0.97, 1.0)
const STILL: Color = Color(0.7, 0.71, 0.88)
const MOVED: Color = Color(0.55, 1.0, 0.62)
const BLOOD: Color = Color(0.85, 0.36, 0.68)
const HURT: Color = Color(1.0, 0.3, 0.3)
const DUST: Color = Color(0.75, 0.78, 1.0)
const LONGEST_SHAKE: float = 7.0

## Своё случайное число: картинка не должна влиять на повтор игры.
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _session: Session
var _places: PackedVector2Array = []
var _speeds: PackedVector2Array = []
var _colors: PackedColorArray = []
## Сколько секунд осталось жить и сколько было всего.
var _left: PackedFloat32Array = []
var _lives: PackedFloat32Array = []
var _weights: PackedFloat32Array = []
var _dust: PackedVector2Array = []
var _shake: float = 0.0
var _zoom: float = 0.0
var _zoom_place: Vector2 = Vector2.ZERO
var _time: float = 0.0


func setup(session: Session) -> void:
	_session = session
	_places.clear()
	_speeds.clear()
	_colors.clear()
	_left.clear()
	_lives.clear()
	_weights.clear()
	_shake = 0.0
	_zoom = 0.0
	if _dust.is_empty():
		for n: int in DUST_COUNT:
			_dust.append(Vector2(_random.randf() * 1280.0, _random.randf() * 720.0))


## Вызывается после каждого шага игры.
func after_step() -> void:
	_watch_world()
	if _session.cast_plan != null:
		var heat: bool = _session.cast_plan.essence == Rune.Essence.HEAT
		var cells: PackedInt32Array = _session.cast_plan.cells + _session.cast_plan.earth_cells
		for n: int in mini(40, cells.size()):
			_add(_middle_of(cells[_random.randi_range(0, cells.size() - 1)]),
				_away(50.0) + Vector2.UP * 40.0, SNOW if heat else STILL, 0.7, 60.0)
		_spray(_session.center() + _session.cast_aim * 24.0, _session.cast_aim * 260.0, 14,
			EMBER if heat else MOVED, EMBER_HOT if heat else DROP)
		shake(2.0)
	for projectile: Projectile in _session.projectiles:
		var heat: bool = projectile.essence == Rune.Essence.HEAT
		_add(projectile.position + _away(5.0), projectile.direction * -60.0 + _away(40.0),
			EMBER if heat else MOVED, 0.45, -60.0 if heat else 0.0)
	for projectile: Projectile in _session.bursts:
		_burst(projectile)
	for wave: Wave in _session.waves:
		_sweep(wave)
	for enemy: Enemy in _session.enemies:
		if enemy.vitals.just_hurt:
			_spray(enemy.center(), _blow_of(enemy), 22, EMBER_HOT, BLOOD)
			shake(3.5)
	for enemy: Enemy in _session.fallen:
		var frozen: bool = enemy.vitals.killed_by in [&"cold", &"ice"]
		_shatter(enemy, frozen)
		_spray(enemy.center(), _blow_of(enemy) * 1.3, 34, SNOW if frozen else EMBER_HOT,
			DROP if frozen else BLOOD)
		# Тепло и движение погибшего возвращаются в мир: огоньки медленно всплывают.
		for n: int in 14:
			_add(enemy.center() + _away(20.0), _away(40.0) + Vector2.UP * 30.0,
				SNOW if frozen else EMBER, _random.randf_range(0.9, 1.7), -70.0)
		shake(5.0)
		zoom_in(enemy.center(), LAST_KILL_ZOOM if _session.wave_cleared else KILL_ZOOM)
	if _session.mage.just_hurt:
		_scatter(_session.center(), 22, HURT, SNOW, 200.0)
		shake(LONGEST_SHAKE)


func _scatter(place: Vector2, count: int, color: Color, other: Color, speed: float) -> void:
	for n: int in count:
		_add(place + _away(12.0), _away(speed) + Vector2.UP * 50.0, color if n % 3 else other,
			_random.randf_range(0.3, 0.9), 380.0)


## Сноп искр вдоль удара.
func _spray(place: Vector2, blow: Vector2, count: int, color: Color, other: Color) -> void:
	for n: int in count:
		_add(place + _away(8.0),
			blow.rotated(_random.randf_range(-0.55, 0.55)) * _random.randf_range(0.3, 1.5) + _away(60.0),
			color if n % 3 else other, _random.randf_range(0.2, 0.6), 220.0)


## Враг рассыпается на точки своего рисунка. Замёрзший на ледяные.
func _shatter(enemy: Enemy, frozen: bool) -> void:
	var rows: PackedStringArray = EnemyView.DRAWINGS[enemy.type.id].strip_edges().split("\n")
	var feet: Vector2 = Vector2(enemy.center().x, enemy.box().end.y)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if not EnemyView.COLORS.has(rows[y][x]):
				continue
			var offset: Vector2 = Vector2((x - rows[y].length() * 0.5) * enemy.facing, y - rows.size()) * DOT
			var color: Color = EnemyView.COLORS[rows[y][x]].lightened(0.15)
			_add(feet + offset,
				_blow_of(enemy) * _random.randf_range(0.2, 0.9) + (offset + Vector2(0.0, enemy.type.body.body_height * 0.5)) * 5.0
					+ _away(70.0) + Vector2.UP * 70.0,
				color.lerp(SNOW, 0.7) if frozen else color, _random.randf_range(0.5, 1.4), 520.0)


func _blow_of(enemy: Enemy) -> Vector2:
	return enemy.last_blow if enemy.last_blow != Vector2.ZERO else Vector2.UP * 120.0


func splash(place: Vector2, strength: float) -> void:
	for n: int in int(26 * strength):
		_add(place + Vector2(_random.randf_range(-12.0, 12.0), -8.0),
			Vector2(_random.randf_range(-90.0, 90.0), _random.randf_range(-210.0, -60.0) * strength),
			DROP if n % 3 else SNOW, _random.randf_range(0.35, 0.8), 420.0)


func shake(strength: float) -> void:
	_shake = minf(LONGEST_SHAKE, maxf(_shake, strength))


## Приближает картинку к месту удара.
func zoom_in(place: Vector2, strength: float) -> void:
	if strength >= _zoom:
		_zoom = strength
		_zoom_place = place


## Как сдвинуть и приблизить картинку в этом кадре.
func view_transform(delta: float) -> Transform2D:
	_shake = move_toward(_shake, 0.0, delta * 26.0)
	_zoom = lerpf(_zoom, 0.0, 1.0 - exp(-ZOOM_RECOVERY * delta))
	var offset: Vector2 = Vector2(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0)) * _shake
	return Transform2D(0.0, Vector2.ONE * (1.0 + _zoom), 0.0, offset - _zoom_place * _zoom)


func _process(delta: float) -> void:
	_time += delta
	for n: int in range(_left.size() - 1, -1, -1):
		_left[n] -= delta
		if _left[n] <= 0.0:
			_forget(n)
			continue
		_speeds[n] = _speeds[n] * (1.0 - 1.5 * delta) + Vector2(0.0, _weights[n] * delta)
		var next: Vector2 = _places[n] + _speeds[n] * delta
		if _weights[n] >= BOUNCING_WEIGHT and _is_stone(next):
			_speeds[n] = Vector2(_speeds[n].x * 0.6, _speeds[n].y * -0.4)
			next = _places[n]
		_places[n] = next
	for n: int in _dust.size():
		_dust[n] += Vector2(sin(_time * 0.4 + n) * 7.0, 5.0 + n % 4) * delta
		if _dust[n].y > 720.0:
			_dust[n] = Vector2(_random.randf() * 1280.0, 0.0)
	queue_redraw()


func _draw() -> void:
	if _session == null:
		return
	for n: int in _dust.size():
		var cell: Vector2i = Vector2i(_dust[n] / CellWorld.CELL)
		if not _session.world.is_solid(cell.x, cell.y) and not _session.world.is_liquid(cell.x, cell.y):
			_draw_dot(_dust[n], 1.0, Color(DUST, 0.14 + 0.12 * sin(_time * 1.3 + n * 2.0)))
	for n: int in _places.size():
		var share: float = _left[n] / _lives[n]
		var color: Color = Color(_colors[n], minf(1.0, share * 2.0))
		if _speeds[n].length_squared() > STREAK_SPEED * STREAK_SPEED:
			_draw_dot(_places[n] - _speeds[n] * STREAK_TIME, 1.0, Color(color, color.a * 0.5))
			_draw_dot(_places[n] - _speeds[n] * STREAK_TIME * 0.5, 1.0, Color(color, color.a * 0.8))
		_draw_dot(_places[n], 2.0 if share > 0.5 else 1.0, color)


func _draw_dot(place: Vector2, size: float, color: Color) -> void:
	draw_rect(Rect2((place / DOT).floor() * DOT, Vector2.ONE * DOT * size), color)


## Заглядывает в случайные клетки: над огнём искры, над паром капли.
func _watch_world() -> void:
	var world: CellWorld = _session.world
	var fire: int = world.materials.index_of(&"fire")
	for n: int in LOOKS_PER_STEP:
		var i: int = _random.randi_range(world.width, world.material.size() - 1)
		if world.material[i] == fire and world.material[i - world.width] == CellWorld.EMPTY:
			_add(_middle_of(i), Vector2(_random.randf_range(-22.0, 22.0), -60.0),
				EMBER if _random.randf() < 0.7 else EMBER_HOT, 1.3, -50.0)


func _burst(projectile: Projectile) -> void:
	var heat: bool = projectile.essence == Rune.Essence.HEAT
	for n: int in 34:
		_add(projectile.position - projectile.direction * 6.0,
			_away(230.0) - projectile.direction * 60.0,
			(EMBER if n % 3 else EMBER_HOT) if heat else (MOVED if n % 3 else DROP),
			_random.randf_range(0.3, 0.8), 260.0)
	shake(5.0)


## Искры вдоль всей волны, а над водой брызги.
func _sweep(wave: Wave) -> void:
	var heat: bool = wave.essence == Rune.Essence.HEAT
	for n: int in mini(50, wave.fan.size()):
		var i: int = wave.fan[_random.randi_range(0, wave.fan.size() - 1)]
		var wet: bool = _session.world.is_liquid(i % _session.world.width, i / _session.world.width)
		_add(_middle_of(i), wave.direction * _random.randf_range(80.0, 260.0) + _away(50.0),
			EMBER if heat else (DROP if wet else MOVED), _random.randf_range(0.25, 0.6),
			-40.0 if heat else 200.0)
	shake(3.5)


func _add(place: Vector2, speed: Vector2, color: Color, life: float, weight: float) -> void:
	if _places.size() >= MOST:
		return
	_places.append(place)
	_speeds.append(speed)
	_colors.append(color)
	_left.append(life)
	_lives.append(life)
	_weights.append(weight)


## На место погасшей искры ставим последнюю: так быстрее, чем сдвигать все.
func _forget(n: int) -> void:
	var last: int = _places.size() - 1
	_places[n] = _places[last]
	_speeds[n] = _speeds[last]
	_colors[n] = _colors[last]
	_left[n] = _left[last]
	_lives[n] = _lives[last]
	_weights[n] = _weights[last]
	_places.resize(last)
	_speeds.resize(last)
	_colors.resize(last)
	_left.resize(last)
	_lives.resize(last)
	_weights.resize(last)


func _is_stone(place: Vector2) -> bool:
	var cell: Vector2i = Vector2i(place / CellWorld.CELL)
	return _session.world.is_solid(cell.x, cell.y)


func _away(speed: float) -> Vector2:
	return Vector2.from_angle(_random.randf_range(-PI, PI)) * _random.randf() * speed


func _middle_of(i: int) -> Vector2:
	return (Vector2(i % _session.world.width, i / _session.world.width) + Vector2.ONE * 0.5) \
		* CellWorld.CELL
