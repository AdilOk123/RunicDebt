extends RefCounted
## Здоровье и запасы живого существа, мага или врага: тепло и бодрость.
## Враг тратит их сам и теряет, когда маг берёт у него. Без тепла он умирает, без бодрости
## цепенеет. Запасы мага неприкосновенны: его магия берёт только у мира.
## Греется, забирая тепло у клеток вокруг, поэтому и здесь ничего не берётся из воздуха.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const COMFORT_DEGREES: float = 20.0
const FASTEST_WARM_UP: float = 4.0

var warmth: int
var max_warmth: int
var health: int
## Отчего погиб: cold, fire, ice, slam или имя врага.
var killed_by: StringName = &""
## Последний шаг принёс рану.
var just_hurt: bool = false
var dead: bool = false
## Бодрость: запас движения. Кончилась, и враг цепенеет.
var vigor: int
var max_vigor: int
var stunned: bool = false

var _settings: PlayerSettings
var _immune_ticks: int = 0


func _init(settings: PlayerSettings) -> void:
	_settings = settings
	max_warmth = MaterialSet.to_units(settings.max_warmth)
	warmth = max_warmth
	max_vigor = roundi(settings.max_vigor * CellWorld.FULL_MOTION)
	vigor = max_vigor
	health = settings.max_health


## Раз в шаг: проходит неуязвимость после раны.
func recover() -> void:
	just_hurt = false
	_immune_ticks = maxi(0, _immune_ticks - 1)


func is_immune() -> bool:
	return _immune_ticks > 0


## Возвращает false, если рана не засчитана.
func hurt(amount: int, cause: StringName) -> bool:
	if dead or _immune_ticks > 0 or amount <= 0:
		return false
	health = maxi(0, health - amount)
	just_hurt = true
	_immune_ticks = roundi(_settings.immune_time * CellWorld.STEPS_PER_SECOND)
	if health == 0:
		_die(cause)
	return true


func heal(amount: int) -> void:
	if not dead:
		health = mini(_settings.max_health, health + amount)


func max_health() -> int:
	return _settings.max_health


func share() -> float:
	return float(warmth) / max_warmth


func vigor_share() -> float:
	return float(vigor) / max_vigor


func pay_motion(amount: int) -> void:
	vigor -= amount
	if amount > 0 and vigor <= 0:
		stunned = true


## Бодрость приходит от земли, которая впитала чужие удары.
func rest(world: CellWorld, on_floor: bool) -> void:
	if on_floor and not dead:
		var gained: int = mini(max_vigor - vigor, roundi(
			_settings.vigor_per_second * CellWorld.FULL_MOTION / CellWorld.STEPS_PER_SECOND))
		gained = mini(gained, world.ground_motion)
		vigor += gained
		world.ground_motion -= gained
	if stunned and vigor_share() >= _settings.wakes_at:
		stunned = false


func pay_heat(amount: int) -> void:
	warmth -= amount
	if warmth <= 0:
		_die(&"cold")


## Замёрзший или уставший бежит медленнее.
func run_scale() -> float:
	return lerpf(_settings.frozen_run_scale, 1.0,
		clampf(minf(share(), vigor_share()) / _settings.frozen_below, 0.0, 1.0))


## Чем теплее вокруг, тем быстрее греется. У огня быстро, на морозе никак.
func warm_up(world: CellWorld, center: Vector2) -> void:
	if dead or warmth == max_warmth:
		return
	var cells: PackedInt32Array = world.cells_around(
		Vector2i((center / CellWorld.CELL).floor()), _settings.warm_up_cells)
	var total: int = 0
	for i: int in cells:
		total += maxi(0, world.heat[i])
	var degrees: float = float(total) / cells.size() / MaterialSet.DEGREE
	var speed: float = _settings.warm_up_per_second \
		* clampf(degrees / COMFORT_DEGREES, 0.0, FASTEST_WARM_UP)
	var wanted: int = mini(
		MaterialSet.to_units(speed / CellWorld.STEPS_PER_SECOND), max_warmth - warmth)
	var portion: int = ceili(float(wanted) / cells.size())
	for i: int in cells:
		var taken: int = clampi(world.heat[i], 0, mini(portion, max_warmth - warmth))
		world.heat[i] -= taken
		warmth += taken


func _die(cause: StringName) -> void:
	dead = true
	killed_by = cause
