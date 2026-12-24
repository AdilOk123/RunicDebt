extends Resource
## Описание врага: размер, запасы и повадки. Расстояния в клетках, время в секундах.

const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")

enum Attack { LUNGE, SHOT }

@export var id: StringName
@export var title: String
## Чем враг обозначен в списке волн комнаты.
@export var letter: String
## Тело и запасы устроены так же, как у мага.
@export var body: PlayerSettings
@export var attack: Attack
## С какого расстояния нападает.
@export var attack_cells: float = 10.0
## Замах: игрок видит его и успевает уйти.
@export var prepare_time: float = 0.4
@export var rest_time: float = 0.7
## Ослаб сильнее этого (доля тепла или бодрости), нападать не может.
@export var weak_below: float = 0.3

@export_group("Бросок")
@export var lunge_speed: float = 430.0
@export var lunge_time: float = 0.35
@export var lunge_damage: int = 1
## Как сильно отбрасывает мага.
@export var lunge_push: float = 280.0

@export_group("Выстрел")
## Форма снаряда. Тепло на выстрел враг берёт у себя.
@export var shot: Rune
## Подпустив мага ближе, отходит.
@export var keep_away_cells: float = 0.0
