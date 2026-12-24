extends Resource
## Описание одного материала. Температуры и запасы тепла в градусах.

enum Motion { STILL, FALLS, RISES }

@export var id: StringName
## Название для подсказок на экране.
@export var title: String
## Каким знаком материал обозначен на карте комнаты.
@export var letter: String
@export var color: Color = Color.WHITE
@export var start_degrees: float = 20.0

@export_group("Тело")
@export var solid: bool = false
@export var motion: Motion = Motion.STILL
## Тяжёлое тонет в лёгком, лёгкое всплывает.
@export var density: int = 0

@export_group("Тепло")
## Как быстро проводит тепло, от 0 до 48.
@export var conductivity: int = 8
## Тепло, спрятанное в самом состоянии: пар хранит больше воды, вода больше льда.
## При превращении разница берётся из клетки или возвращается ей.
@export var stored_heat: float = 0.0
## Во что превращается от жары и от холода. Пусто: ни во что.
@export var hot_into: StringName
@export var hot_at: float = 0.0
@export var cold_into: StringName
@export var cold_at: float = 0.0

@export_group("Горение")
## Сколько тепла спрятано в одной клетке.
@export var fuel: float = 0.0
## Сколько тепла в секунду отдаёт горящая клетка.
@export var burn_per_second: float = 0.0
@export var burned_into: StringName
