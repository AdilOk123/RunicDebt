extends Resource
## Одна руна. Заклинание читается слева направо:
## откуда берём, что берём, как доставляем, что в нём особенного.

enum Kind { SOURCE, ESSENCE, FORM, CHANGE }
enum Origin { WATER, EARTH, ENEMY }
enum Essence { HEAT, MOTION }
enum Delivery { PROJECTILE, WAVE }

@export var id: StringName
@export var title: String
## Одна фраза для экрана сборки.
@export_multiline var description: String
@export var kind: Kind

@export_group("Источник")
@export var origin: Origin
## Как далеко от мага можно брать, в клетках.
@export var reach_cells: int = 0

@export_group("Сущность")
@export var essence: Essence

@export_group("Форма")
@export var delivery: Delivery
## Цена в тепле. 1 = нагреть одну клетку на градус.
@export var heat_cost: float = 0.0
## Цена в движении. 1 = всё движение одной клетки воды.
@export var motion_cost: float = 0.0
## Снаряд: скорость, точек экрана в секунду.
@export var speed: float = 0.0
## Радиус удара снаряда или длина волны, в клетках. Отдельно для тепла и движения.
@export var heat_cells: float = 0.0
@export var motion_cells: float = 0.0
## Волна: половина угла раствора, в градусах.
@export var half_angle: float = 0.0
## Сколько здоровья отнимает тепло. Движение само не ранит, ранит удар о стену.
@export var heat_damage: int = 0
## Как далеко от удара жар ещё ранит, в клетках. 0: не дальше самого удара.
@export var hurt_cells: float = 0.0
## С какой скоростью жар отбрасывает раненого врага, точек экрана в секунду.
@export var heat_push: float = 0.0
## Скорость, которую получает маг или враг от толчка, точек экрана в секунду.
@export var push_speed: float = 0.0
## Сколько секунд после выстрела нельзя колдовать снова.
@export var pause: float = 0.0

@export_group("Изменение")
@export var bounces: int = 0


func cost(what: Essence) -> float:
	return heat_cost if what == Essence.HEAT else motion_cost


func reach(what: Essence) -> float:
	return heat_cells if what == Essence.HEAT else motion_cells
