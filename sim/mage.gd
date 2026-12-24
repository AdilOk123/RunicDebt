extends RefCounted
## Тепло мага. Им он платит, если источника не хватило.
## Греется, забирая тепло у клеток вокруг, поэтому и здесь ничего не берётся из воздуха.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const MaterialSet: GDScript = preload("res://sim/material_set.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const COMFORT_DEGREES: float = 20.0
const FASTEST_WARM_UP: float = 4.0

var warmth: int
var max_warmth: int
var dead: bool = false

var _settings: PlayerSettings


func _init(settings: PlayerSettings) -> void:
	_settings = settings
	max_warmth = MaterialSet.to_units(settings.max_warmth)
	warmth = max_warmth


func share() -> float:
	return float(warmth) / max_warmth


func pay(amount: int) -> void:
	warmth -= amount
	if warmth <= 0:
		dead = true


## Замёрзший маг бежит медленнее.
func run_scale() -> float:
	return lerpf(_settings.frozen_run_scale, 1.0,
		clampf(share() / _settings.frozen_below, 0.0, 1.0))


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
