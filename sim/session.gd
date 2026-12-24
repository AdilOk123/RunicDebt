extends RefCounted
## Вся игра без картинки: мир, герой, его тепло и летящие заклинания.
## Один step() равен 1/60 секунды. Одинаковый ввод даёт одинаковый результат.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const PlayerBody: GDScript = preload("res://sim/player_body.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const Mage: GDScript = preload("res://sim/mage.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const SpellPlan: GDScript = preload("res://sim/spells/spell_plan.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
## Маг у самого взрыва получает полный толчок, дальше слабее, за краем ничего.
const PUSH_REACH_SCALE: float = 1.7
const LONGEST_FLIGHT: float = 4000.0

var world: CellWorld
var body: PlayerBody
var mage: Mage
var spell: Spell
var projectiles: Array[Projectile] = []
## План выстрела, пока игрок целится, иначе null.
var plan: SpellPlan
## Что случилось за последний шаг, для картинки и звука.
var cast_plan: SpellPlan
var bursts: Array[Projectile] = []
var waves: Array[Wave] = []

var _settings: PlayerSettings


## feet: левый нижний угол места появления.
func _init(cell_world: CellWorld, settings: PlayerSettings, first_spell: Spell, feet: Vector2) -> void:
	world = cell_world
	spell = first_spell
	_settings = settings
	body = PlayerBody.new(world, settings, feet.x, feet.y - settings.body_height)
	mage = Mage.new(settings)


func step(
	move: float, jump_pressed: bool, jump_held: bool, aiming: bool, cast: bool, aim: Vector2
) -> void:
	cast_plan = null
	bursts.clear()
	waves.clear()
	world.keep_open = CellWorld.cells_under(
		body.x, body.y, _settings.body_width, _settings.body_height)
	world.step()
	mage.warm_up(world, center())
	mage.rest(world, body.on_floor)
	body.run_scale = mage.run_scale()
	if mage.dead or mage.stunned:
		body.step(0.0, false, false)
	else:
		body.step(move, jump_pressed, jump_held)
	_fly_projectiles()
	plan = null
	if (aiming or cast) and not mage.dead and not mage.stunned and spell.find_mistake().is_empty():
		plan = SpellPlan.make(world, mage, center(), spell)
		if cast and aim != Vector2.ZERO:
			_cast(aim)


## Меняет заклинание в руке. Если игрок целится, план сразу пересчитывается.
func choose(new_spell: Spell) -> void:
	spell = new_spell
	if plan != null:
		plan = SpellPlan.make(world, mage, center(), spell)


func center() -> Vector2:
	return Vector2(body.x + _settings.body_width * 0.5, body.y + _settings.body_height * 0.5)


## Как полетит снаряд, если ничего не сдвинется: position и turns.
func predict_flight(aim: Vector2) -> Projectile:
	var probe: Projectile = _make_projectile(aim, 0)
	probe.fly(world, LONGEST_FLIGHT)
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


func push_from_projectile(projectile: Projectile) -> Vector2:
	if projectile.essence != Rune.Essence.MOTION:
		return Vector2.ZERO
	var offset: Vector2 = center() - projectile.position
	var reach: float = projectile.blast_cells * CellWorld.CELL * PUSH_REACH_SCALE
	var strength: float = 1.0 - offset.length() / reach
	return offset.normalized() * projectile.push_speed * sqrt(maxf(0.0, strength))


## Закон долга: эта сумма не меняется, что бы игрок ни делал.
func total_energy() -> int:
	var total: int = world.total_energy() + mage.warmth
	for projectile: Projectile in projectiles:
		total += projectile.energy if projectile.essence == Rune.Essence.HEAT else 0
	return total


func total_motion() -> int:
	var total: int = world.total_motion() + mage.vigor
	for projectile: Projectile in projectiles:
		total += projectile.energy if projectile.essence == Rune.Essence.MOTION else 0
	return total


func _cast(aim: Vector2) -> void:
	cast_plan = plan
	plan = null
	cast_plan.execute(world, mage)
	if spell.form().delivery == Rune.Delivery.PROJECTILE:
		projectiles.append(_make_projectile(aim, cast_plan.needed))
		return
	waves = _make_waves(aim, cast_plan.needed)
	for wave: Wave in waves:
		wave.execute(world)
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
		projectile.fly(world, projectile.speed / CellWorld.STEPS_PER_SECOND)
		if projectile.landed:
			projectile.burst(world)
			bursts.append(projectile)
			_push_mage(push_from_projectile(projectile))
		else:
			flying.append(projectile)
	projectiles = flying


func _push_mage(velocity: Vector2) -> void:
	if velocity != Vector2.ZERO:
		body.push(velocity)
