extends RefCounted
## Вся игра без картинки: мир, герой, враги и летящие заклинания.
## Один step() равен 1/60 секунды. Одинаковый ввод даёт одинаковый результат.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const PlayerBody: GDScript = preload("res://sim/player_body.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const Vitals: GDScript = preload("res://sim/vitals.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
## Маг у самого взрыва получает полный толчок, дальше слабее, за краем ничего.
const PUSH_REACH_SCALE: float = 1.7
const LONGEST_FLIGHT: float = 4000.0
## Передышка перед каждой волной врагов, в шагах.
const BREAK_TICKS: int = 130
const HEAL_AFTER_WAVE: int = 2
## Враг появляется не ближе этого к магу, в точках экрана.
const DOOR_DISTANCE: float = 230.0
## Тепло погибшего врага расходится по кругу такого радиуса, в клетках.
const REMAINS_CELLS: float = 6.0
const CROWD_PUSH: float = 30.0
## На столько точек враг шире для снаряда мага: почти попал значит попал.
const HIT_HELP: float = 6.0

var world: CellWorld
var body: PlayerBody
var mage: Vitals
## Враги в комнате и те, кто ещё придёт. Их запасы учтены в законе долга с самого начала.
var enemies: Array[Enemy] = []
var coming: Array[Array] = []
var wave_count: int = 0
## Все волны отбиты.
var won: bool = false
var spell: Spell
var projectiles: Array[Projectile] = []
## План выстрела, пока игрок целится, иначе null.
var plan: SpellPlan
## Что случилось за последний шаг, для картинки и звука.
var cast_plan: SpellPlan
var cast_aim: Vector2 = Vector2.RIGHT
var bursts: Array[Projectile] = []
var waves: Array[Wave] = []
var shots: Array[Projectile] = []
var fallen: Array[Enemy] = []
var newcomers: Array[Enemy] = []
## На этом шаге пал последний враг волны.
var wave_cleared: bool = false

var _settings: PlayerSettings
## Места, где появляются враги.
var _doors: PackedVector2Array = []
var _next_door: int = 0
var _break_left: int = BREAK_TICKS
## Сколько шагов ещё нельзя колдовать. Выстрел, заказанный раньше, подождёт.
var _cast_pause: int = 0
var _waiting_aim: Vector2 = Vector2.ZERO


## feet: левый нижний угол места появления.
## enemy_waves: список волн, каждая волна это список EnemyType.
func _init(
	cell_world: CellWorld, settings: PlayerSettings, first_spell: Spell, feet: Vector2,
	enemy_waves: Array[Array] = [], doors: PackedVector2Array = []
) -> void:
	world = cell_world
	spell = first_spell
	_settings = settings
	body = PlayerBody.new(world, settings, feet.x, feet.y - settings.body_height)
	mage = Vitals.new(settings)
	_doors = doors
	wave_count = enemy_waves.size()
	for types: Array in enemy_waves:
		var wave: Array = []
		for type: EnemyType in types:
			wave.append(Enemy.new(type))
		coming.append(wave)


func step(
	move: float, jump_pressed: bool, jump_held: bool, aiming: bool, cast: bool, aim: Vector2
) -> void:
	cast_plan = null
	bursts.clear()
	waves.clear()
	shots.clear()
	fallen.clear()
	newcomers.clear()
	wave_cleared = false
	mage.recover()
	world.keep_open = CellWorld.cells_under(
		body.x, body.y, _settings.body_width, _settings.body_height)
	world.step()
	if mage.dead:
		body.step(0.0, false, false)
	else:
		body.step(move, jump_pressed, jump_held)
	_step_enemies()
	_fly_projectiles()
	_burn_everyone()
	_cast_pause = maxi(0, _cast_pause - 1)
	if cast:
		_waiting_aim = aim
	plan = null
	if mage.dead or not spell.find_mistake().is_empty():
		_waiting_aim = Vector2.ZERO
	elif _waiting_aim != Vector2.ZERO and _cast_pause == 0:
		_cast(_waiting_aim)
	elif aiming:
		plan = _make_plan()
	_bury_enemies()
	_bring_next_wave()


## Какая волна идёт сейчас, начиная с 1. Пока не началась первая, 0.
func wave_number() -> int:
	return wave_count - coming.size()


func box() -> Rect2:
	return Rect2(body.x, body.y, _settings.body_width, _settings.body_height)


## Меняет заклинание в руке. Если игрок целится, план сразу пересчитывается.
func choose(new_spell: Spell) -> void:
	spell = new_spell
	if plan != null:
		plan = _make_plan()


func center() -> Vector2:
	return Vector2(body.x + _settings.body_width * 0.5, body.y + _settings.body_height * 0.5)


## Как полетит снаряд, если ничего не сдвинется: position и turns.
func predict_flight(aim: Vector2) -> Projectile:
	var probe: Projectile = _make_projectile(aim, 0)
	probe.fly(world, LONGEST_FLIGHT, _targets_of(probe))
	return probe


## Кого заденет волна. С отскоком их две: вперёд и назад.
func predict_waves(aim: Vector2) -> Array[Wave]:
	return _make_waves(aim, SpellPlan.to_units(spell.form().cost(spell.essence()), spell.essence()))


## Куда и как сильно движение толкнёт самого мага.
func push_from_waves(from: Array[Wave]) -> Vector2:
	var total: Vector2 = Vector2.ZERO
	for wave: Wave in from:
		if wave.essence == Rune.Essence.MOTION:
			# Отдача: сколько толкнул вперёд, столько получил назад.
			total -= wave.direction * spell.form().push_speed / from.size()
	return total


## Как удар снаряда толкнёт того, чья середина в точке place.
func push_from_projectile(projectile: Projectile, place: Vector2) -> Vector2:
	if projectile.essence != Rune.Essence.MOTION:
		return Vector2.ZERO
	var offset: Vector2 = place - projectile.position
	var reach: float = projectile.blast_cells * CellWorld.CELL * PUSH_REACH_SCALE
	var strength: float = 1.0 - offset.length() / reach
	return offset.normalized() * projectile.push_speed * sqrt(maxf(0.0, strength))


## Закон долга: эта сумма не меняется, что бы игрок ни делал.
func total_energy() -> int:
	var total: int = world.total_energy() + mage.warmth
	for enemy: Enemy in _all_enemies():
		total += enemy.vitals.warmth
	for projectile: Projectile in projectiles:
		total += projectile.energy if projectile.essence == Rune.Essence.HEAT else 0
	return total


func total_motion() -> int:
	var total: int = world.total_motion() + mage.vigor
	for enemy: Enemy in _all_enemies():
		total += enemy.vitals.vigor
	for projectile: Projectile in projectiles:
		total += projectile.energy if projectile.essence == Rune.Essence.MOTION else 0
	return total


func _make_plan() -> SpellPlan:
	return SpellPlan.make(world, center(), spell, enemies)


func _cast(aim: Vector2) -> void:
	cast_plan = _make_plan()
	cast_plan.execute(world)
	cast_aim = aim.normalized()
	_waiting_aim = Vector2.ZERO
	_cast_pause = roundi(spell.form().pause * CellWorld.STEPS_PER_SECOND)
	if spell.form().delivery == Rune.Delivery.PROJECTILE:
		projectiles.append(_make_projectile(aim, cast_plan.needed))
		return
	waves = _make_waves(aim, cast_plan.needed)
	for wave: Wave in waves:
		wave.execute(world)
		_hit_with_wave(wave)
	_push_mage(push_from_waves(waves))


func _make_projectile(aim: Vector2, energy: int) -> Projectile:
	return Projectile.new(
		center(), aim, spell.form(), spell.essence(), energy, spell.bounces())


func _make_waves(aim: Vector2, energy: int) -> Array[Wave]:
	var form: Rune = spell.form()
	if spell.bounces() == 0:
		return [Wave.new(world, center(), aim, form, spell.essence(), energy)]
	var half: int = energy / 2
	return [
		Wave.new(world, center(), aim, form, spell.essence(), energy - half),
		Wave.new(world, center(), -aim, form, spell.essence(), half),
	]


func _fly_projectiles() -> void:
	var flying: Array[Projectile] = []
	for projectile: Projectile in projectiles:
		projectile.fly(world, projectile.speed / CellWorld.STEPS_PER_SECOND, _targets_of(projectile))
		if projectile.landed:
			projectile.burst(world)
			bursts.append(projectile)
			_push_mage(push_from_projectile(projectile, center()))
			_hit_with_projectile(projectile)
		else:
			flying.append(projectile)
	projectiles = flying


func _push_mage(velocity: Vector2) -> void:
	if velocity != Vector2.ZERO:
		body.push(velocity)


# --- Враги ---

func _step_enemies() -> void:
	for enemy: Enemy in enemies:
		enemy.step(world, center(), not mage.dead)
		if enemy.just_shot:
			_shoot(enemy)
		if enemy.state == Enemy.State.ATTACKING and enemy.box().intersects(box()):
			if mage.hurt(enemy.type.lunge_damage, enemy.type.id):
				body.push(Vector2(enemy.facing * enemy.type.lunge_push, -160.0))
			enemy.finish_attack()
	_keep_apart()


## Стрелок платит за выстрел своим теплом, как и маг.
func _shoot(enemy: Enemy) -> void:
	var cost: int = MaterialSet.to_units(enemy.type.shot.heat_cost)
	enemy.vitals.pay_heat(cost)
	var shot: Projectile = Projectile.new(
		enemy.center(), enemy.aim, enemy.type.shot, Rune.Essence.HEAT, cost, 0)
	shot.owner = enemy
	projectiles.append(shot)
	shots.append(shot)


## Враги не слипаются в одного.
func _keep_apart() -> void:
	for n: int in enemies.size():
		for other: int in range(n + 1, enemies.size()):
			var first: Enemy = enemies[n]
			var second: Enemy = enemies[other]
			if first.is_here() and second.is_here() and first.box().intersects(second.box()):
				var side: float = 1.0 if first.center().x >= second.center().x else -1.0
				first.body.speed_x += side * CROWD_PUSH
				second.body.speed_x -= side * CROWD_PUSH


## Снаряд бьёт любого, кроме того, кто его выпустил.
func _targets_of(projectile: Projectile) -> Array[Rect2]:
	var targets: Array[Rect2] = []
	if projectile.owner != null and not mage.dead:
		targets.append(box())
	for enemy: Enemy in enemies:
		if enemy != projectile.owner and enemy.is_here():
			targets.append(enemy.box().grow(HIT_HELP if projectile.owner == null else 0.0))
	return targets


## Жар удара ранит всех, кто рядом, кроме стрелявшего. Движение разбрасывает.
func _hit_with_projectile(projectile: Projectile) -> void:
	if projectile.essence == Rune.Essence.HEAT and projectile.owner != null \
			and _distance_to(box(), projectile.position) <= projectile.hurt_reach:
		var shooter: Enemy = projectile.owner
		mage.hurt(projectile.damage, shooter.type.id)
	for enemy: Enemy in enemies:
		if not enemy.is_here():
			continue
		if projectile.essence == Rune.Essence.MOTION:
			enemy.throw(push_from_projectile(projectile, enemy.center()))
		elif enemy != projectile.owner \
				and _distance_to(enemy.box(), projectile.position) <= projectile.hurt_reach \
				and enemy.vitals.hurt(projectile.damage, &"fire"):
			enemy.throw(projectile.direction * projectile.heat_push)


func _hit_with_wave(wave: Wave) -> void:
	for enemy: Enemy in enemies:
		if not enemy.is_here() or not _is_in_fan(enemy, wave):
			continue
		if wave.essence == Rune.Essence.HEAT:
			if enemy.vitals.hurt(spell.form().heat_damage, &"fire"):
				enemy.throw(wave.direction * spell.form().heat_push)
		else:
			enemy.throw(wave.direction * spell.form().push_speed)


func _is_in_fan(enemy: Enemy, wave: Wave) -> bool:
	var area: Rect2 = enemy.box()
	var cells: Rect2i = CellWorld.cells_under(
		area.position.x, area.position.y, area.size.x, area.size.y)
	for i: int in wave.fan:
		if cells.has_point(Vector2i(i % world.width, i / world.width)):
			return true
	return false


static func _distance_to(area: Rect2, point: Vector2) -> float:
	return point.distance_to(point.clamp(area.position, area.end))


## Огонь и раскалённый воздух жгут всех одинаково.
func _burn_everyone() -> void:
	if not mage.dead and _is_burning(box(), _settings.burns_at):
		mage.hurt(1, &"fire")
	for enemy: Enemy in enemies:
		if enemy.is_here() and _is_burning(enemy.box(), enemy.type.body.burns_at):
			enemy.vitals.hurt(1, &"fire")


## Горячо, если касаешься огня или воздух вокруг тела в среднем слишком горячий.
func _is_burning(area: Rect2, burns_at: float) -> bool:
	var touching: Rect2 = area.grow(1.0)
	var cells: Rect2i = CellWorld.cells_under(
		touching.position.x, touching.position.y, touching.size.x, touching.size.y) \
		.intersection(Rect2i(0, 0, world.width, world.height))
	var fire: int = world.materials.index_of(&"fire")
	var total: int = 0
	var count: int = 0
	for y: int in range(cells.position.y, cells.end.y):
		for i: int in range(y * world.width + cells.position.x, y * world.width + cells.end.x):
			if world.material[i] == fire:
				return true
			if world.materials.solid[world.material[i]] == 0:
				total += world.heat[i]
				count += 1
	return count > 0 and float(total) / count > burns_at * MaterialSet.DEGREE


## Павшие возвращают миру всё, что у них оставалось.
func _bury_enemies() -> void:
	for enemy: Enemy in enemies:
		if enemy.vitals.dead:
			world.add_energy(Vector2i((enemy.center() / CellWorld.CELL).floor()),
				REMAINS_CELLS, enemy.vitals.warmth)
			world.ground_motion += enemy.vitals.vigor
			fallen.append(enemy)
	for enemy: Enemy in fallen:
		enemies.erase(enemy)


func _bring_next_wave() -> void:
	if wave_count == 0 or won or mage.dead or not enemies.is_empty():
		return
	if not fallen.is_empty():
		wave_cleared = true
		mage.heal(HEAL_AFTER_WAVE)
	if coming.is_empty():
		won = true
		return
	_break_left -= 1
	if _break_left > 0:
		return
	_break_left = BREAK_TICKS
	for enemy: Enemy in coming.pop_front():
		enemy.appear(world, _pick_door())
		enemies.append(enemy)
		newcomers.append(enemy)


## Двери по очереди, пропуская те, что слишком близко к магу.
func _pick_door() -> Vector2:
	for attempt: int in _doors.size():
		var door: Vector2 = _doors[_next_door % _doors.size()]
		_next_door += 1
		if door.distance_to(center()) >= DOOR_DISTANCE:
			return door
	return _doors[_next_door % _doors.size()]


func _all_enemies() -> Array[Enemy]:
	var all: Array[Enemy] = enemies.duplicate()
	for wave: Array in coming:
		all.append_array(wave)
	return all
