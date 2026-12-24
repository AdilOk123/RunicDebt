extends Node2D
## Главная сцена: читает кнопки, двигает героя, показывает комнату.

const SolidMap: GDScript = preload("res://sim/solid_map.gd")
const PlayerBody: GDScript = preload("res://sim/player_body.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const RoomData: GDScript = preload("res://game/rooms/room_data.gd")
const RoomView: GDScript = preload("res://game/rooms/room_view.gd")
const PlayerView: GDScript = preload("res://game/player/player_view.gd")

@export var room: RoomData
@export var player_settings: PlayerSettings

@onready var _room_view: RoomView = $Room
@onready var _player_view: PlayerView = $Player

var _map: SolidMap
var _body: PlayerBody
## Где герой был шаг назад: между шагами рисуем плавный переход.
var _previous_feet: Vector2


func _ready() -> void:
	_map = room.build_solid_map()
	_room_view.show_map(_map)
	_player_view.setup(Vector2(player_settings.body_width, player_settings.body_height))
	_respawn()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("restart"):
		_respawn()
		return
	_previous_feet = _feet()
	_body.step(
		Input.get_axis("move_left", "move_right"),
		Input.is_action_just_pressed("jump"), Input.is_action_pressed("jump"))
	if _body.just_jumped:
		_player_view.on_jumped()
	if _body.landing_speed > 0.0:
		_player_view.on_landed(_body.landing_speed)
	if _body.step_shift != 0.0:
		# Плавность подъёма целиком на рисунке, поэтому прошлую точку тоже сдвигаем.
		_previous_feet.y += _body.step_shift
		_player_view.on_stepped(_body.step_shift)


func _process(delta: float) -> void:
	_player_view.position = _previous_feet.lerp(_feet(), Engine.get_physics_interpolation_fraction())
	_player_view.animate(delta, _body.speed_x / player_settings.run_speed)


func _respawn() -> void:
	var start: Vector2 = room.start_point()
	_body = PlayerBody.new(_map, player_settings, start.x, start.y - player_settings.body_height)
	_previous_feet = _feet()
	_player_view.on_respawned()


func _feet() -> Vector2:
	return Vector2(
		_body.x + player_settings.body_width * 0.5, _body.y + player_settings.body_height)
