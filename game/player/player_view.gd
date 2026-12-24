extends Node2D
## Рисует героя: сжимается и вытягивается от прыжков, поднимает пыль.
## Точка (0, 0) этого узла находится у ног героя, посередине.

const BODY_COLOR: Color = Color(0.86, 0.88, 0.93)
const FROZEN_COLOR: Color = Color(0.4, 0.72, 0.95)
const EYE_COLOR: Color = Color(0.1, 0.11, 0.15)
const EYE_SIZE: Vector2 = Vector2(4.0, 8.0)
const JUMP_STRETCH: Vector2 = Vector2(0.78, 1.22)
const LANDING_SQUASH: Vector2 = Vector2(1.35, 0.68)
## Удар о землю, при котором сжатие и пыль наибольшие.
const HARD_LANDING_SPEED: float = 700.0
const SHAPE_RECOVERY: float = 14.0
const STEP_RECOVERY: float = 22.0
const RUN_LEAN: float = 0.09
const STUNNED_COLOR: Color = Color(0.5, 0.53, 0.62)
const STUN_MARK: Color = Color(0.55, 1.0, 0.62)

@onready var _dust: CPUParticles2D = $Dust

var _body_size: Vector2 = Vector2(20.0, 44.0)
var _shape: Vector2 = Vector2.ONE
var _step_offset: float = 0.0
var _facing: float = 1.0
var _lean: float = 0.0
## Сколько тепла осталось: замерзая, герой синеет.
var _warmth: float = 1.0
## Оцепенел: глаз закрыт, над головой кружат точки.
var _stunned: bool = false
var _time: float = 0.0


func setup(body_size: Vector2) -> void:
	_body_size = body_size
	queue_redraw()


func on_jumped() -> void:
	_shape = JUMP_STRETCH
	_puff(6)


func on_landed(speed: float) -> void:
	var strength: float = clampf(speed / HARD_LANDING_SPEED, 0.0, 1.0)
	_shape = Vector2.ONE.lerp(LANDING_SQUASH, strength)
	_puff(int(lerpf(2.0, 14.0, strength)))


## Герой зашёл на ступеньку: тело уже там, а рисунок плавно догоняет.
func on_stepped(shift: float) -> void:
	_step_offset -= shift


func on_respawned() -> void:
	_shape = Vector2.ONE
	_step_offset = 0.0


## run_share: скорость бега от -1 до 1, warmth: доля тепла мага.
func animate(delta: float, run_share: float, warmth: float, stunned: bool) -> void:
	_warmth = warmth
	_stunned = stunned
	_time += delta
	if absf(run_share) > 0.05:
		_facing = signf(run_share)
	_shape = _shape.lerp(Vector2.ONE, 1.0 - exp(-SHAPE_RECOVERY * delta))
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-STEP_RECOVERY * delta))
	_lean = lerpf(_lean, run_share * RUN_LEAN, 1.0 - exp(-SHAPE_RECOVERY * delta))
	queue_redraw()


func _draw() -> void:
	draw_set_transform_matrix(
		Transform2D(Vector2(_shape.x, 0.0), Vector2(-_lean, _shape.y), Vector2(0.0, _step_offset)))
	var color: Color = FROZEN_COLOR.lerp(BODY_COLOR, smoothstep(0.0, 0.6, _warmth))
	if _stunned:
		color = color.lerp(STUNNED_COLOR, 0.7)
	draw_rect(Rect2(Vector2(-_body_size.x * 0.5, -_body_size.y), _body_size), color)
	var eye: Vector2 = Vector2(_facing * _body_size.x * 0.22, -_body_size.y * 0.78)
	var eye_size: Vector2 = Vector2(8.0, 2.0) if _stunned else EYE_SIZE
	draw_rect(Rect2(eye - eye_size * 0.5, eye_size), EYE_COLOR)
	if _stunned:
		for n: int in 3:
			var angle: float = _time * 4.0 + n * TAU / 3.0
			draw_circle(Vector2(cos(angle) * 18.0, -_body_size.y - 12.0 + sin(angle) * 5.0),
				3.0, STUN_MARK)


func _puff(amount: int) -> void:
	_dust.amount = maxi(1, amount)
	_dust.restart()
