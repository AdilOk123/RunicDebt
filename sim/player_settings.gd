extends Resource
## Числа тела и запасов. У мага свои, у каждого врага свои.
## Расстояния в точках экрана (клетка 8 точек), время в секундах.

@export_group("Размер")
@export var body_width: float = 20.0
@export var body_height: float = 44.0

@export_group("Бег")
@export var run_speed: float = 280.0
## За сколько набирает полную скорость и за сколько останавливается.
@export var ground_start_time: float = 0.08
@export var ground_stop_time: float = 0.06
@export var air_start_time: float = 0.13
@export var air_stop_time: float = 0.22
## На сколько клеток герой поднимается и спускается без прыжка.
@export var step_cells: int = 1

@export_group("Прыжок")
@export var jump_height: float = 100.0
@export var jump_rise_time: float = 0.36
## Во сколько раз падение быстрее подъёма.
@export var fall_gravity_scale: float = 1.55
@export var max_fall_speed: float = 720.0
## Если отпустить кнопку рано, скорость подъёма падает до этой доли.
@export var short_jump_scale: float = 0.4
## Ещё можно прыгнуть, хотя уже сошёл с края.
@export var late_jump_time: float = 0.1
## Нажал чуть раньше приземления, прыжок всё равно сработает.
@export var early_jump_time: float = 0.12
## Задел головой угол не глубже этого: герой сам обойдёт его.
@export var corner_slide: float = 8.0

@export_group("Вода")
## С какой доли тела в воде можно отталкиваться, как при плавании.
@export var swim_share: float = 0.3
## Во сколько раз в воде меняются бег, прыжок и притяжение.
@export var water_run_scale: float = 0.65
@export var water_jump_scale: float = 0.7
@export var water_gravity_scale: float = 0.45
@export var water_fall_speed: float = 140.0

@export_group("Здоровье")
@export var max_health: int = 5
## Сколько после раны нельзя ранить снова.
@export var immune_time: float = 1.0
## Воздух горячее этого обжигает, в градусах.
@export var burns_at: float = 130.0

@export_group("Тепло")
## 1 = нагреть одну клетку на градус. Заклинание «снаряд» стоит 4500.
@export var max_warmth: float = 5000.0
## Сколько тепла маг набирает в секунду при 20 градусах вокруг.
@export var warm_up_per_second: float = 200.0
## Из какого круга он его берёт, в клетках.
@export var warm_up_cells: float = 4.0
## Ниже этой доли тепла маг начинает замедляться, вплоть до frozen_run_scale.
@export var frozen_below: float = 0.4
@export var frozen_run_scale: float = 0.6

@export_group("Бодрость")
## 1 = всё движение одной клетки воды. Заклинания движения стоят 100.
@export var max_vigor: float = 130.0
## Сколько бодрости в секунду даёт земля под ногами.
@export var vigor_per_second: float = 20.0
## Ушедший в минус маг цепенеет, пока не наберёт эту долю.
@export var wakes_at: float = 0.2
