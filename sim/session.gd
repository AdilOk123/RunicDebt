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
var bursts: PackedVector2Array = []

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
	world.keep_open = CellWorld.cells_under(
		body.x, body.y, _settings.body_width, _settings.body_height)
	world.step()
	mage.warm_up(world, center())
	body.run_scale = mage.run_scale()
	if mage.dead:
		body.step(0.0, false, false)
	else:
		body.step(move, jump_pressed, jump_held)
	_fly_projectiles()
	plan = null
	if (aiming or cast) and not mage.dead and spell.find_mistake().is_empty():
		plan = SpellPlan.make(world, mage, center(), spell)
		if cast and aim != Vector2.ZERO:
			_cast(aim)


func center() -> Vector2:
	return Vector2(body.x + _settings.body_width * 0.5, body.y + _settings.body_height * 0.5)


## Куда попадёт выстрел, если ничего не сдвинется.
func predict_hit(aim: Vector2) -> Vector2:
	var probe: Projectile = _make_projectile(aim, 0)
	probe.fly(world, LONGEST_FLIGHT)
	return probe.position


## Закон долга: эта сумма не меняется, что бы игрок ни делал.
func total_energy() -> int:
	var total: int = world.total_energy() + mage.warmth
	for projectile: Projectile in projectiles:
		total += projectile.energy
	return total


func _cast(aim: Vector2) -> void:
	cast_plan = plan
	plan = null
	cast_plan.take_energy(world, mage)
	projectiles.append(_make_projectile(aim, cast_plan.needed))


func _make_projectile(aim: Vector2, energy: int) -> Projectile:
	return Projectile.new(
		center(), aim, spell.form().speed, energy, spell.form().blast_cells)


func _fly_projectiles() -> void:
	var flying: Array[Projectile] = []
	for projectile: Projectile in projectiles:
		projectile.fly(world, projectile.speed / CellWorld.STEPS_PER_SECOND)
		if projectile.landed:
			projectile.burst(world)
			bursts.append(projectile.position)
		else:
			flying.append(projectile)
	projectiles = flying
