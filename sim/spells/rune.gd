extends Resource
## Одна руна. Заклинание читается слева направо: откуда берём, что, как доставляем.

enum Kind { SOURCE, ESSENCE, FORM }

@export var id: StringName
@export var title: String
@export var kind: Kind

@export_group("Источник")
## Как далеко от мага можно брать, в клетках.
@export var reach_cells: int = 0

@export_group("Форма")
## Сколько тепла нужно на одно заклинание. 1 = нагреть одну клетку на градус.
@export var energy: float = 0.0
## Скорость полёта, точек экрана в секунду.
@export var speed: float = 0.0
## В каком радиусе от удара выходит тепло, в клетках.
@export var blast_cells: float = 0.0
