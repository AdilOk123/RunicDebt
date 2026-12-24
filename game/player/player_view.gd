extends Node2D
## Рисует мага: плащ с капюшоном, горящие глаза, шарф и огонёк в руке.
## Точка (0, 0) этого узла находится у ног героя, посередине.
## Рисунок чуть шире тела: столкновения считает sim/player_body.gd.

const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
## Одна точка рисунка на экране, как у мира.
const DOT: float = 2.0
## Смотрит вправо. Ноги рисуются отдельно, потому что шагают.
const DRAWING: String = "
....oooo....
...oCCCCo...
..oCCCCCCo..
.oCCCCcddfo.
.oCCCcffffo.
oCCCcfffffo.
oCCCcfffffo.
oCCCcfffffo.
.oCCccffffo.
.orrrrrrrro.
..oRRRRRRo..
..oCCCccdo..
.oCCCCccddo.
.oCCCCccddo.
.obbbbbyybo.
.oCCCCccddo.
.oCCCCccddo.
oCCCCCccdddo
oCCCCcccdddo
oooooooooooo"
const COLORS: Dictionary[String, Color] = {
	"o": Color(0.11, 0.09, 0.15), "C": Color(0.95, 0.9, 0.8), "c": Color(0.78, 0.7, 0.66),
	"d": Color(0.58, 0.5, 0.55), "f": Color(0.09, 0.07, 0.13), "R": Color(0.85, 0.22, 0.27),
	"r": Color(0.62, 0.13, 0.24), "b": Color(0.36, 0.22, 0.2), "y": Color(1.0, 0.8, 0.35),
}
const BOOT: Color = Color(0.3, 0.19, 0.2)
const SCARF: Color = Color(0.85, 0.22, 0.27)
const EYE_WARM: Color = Color(1.0, 0.75, 0.3)
const EYE_COLD: Color = Color(0.5, 0.88, 1.0)
const COLD_TINT: Color = Color(0.5, 0.74, 1.0)
const STUNNED_TINT: Color = Color(0.6, 0.6, 0.72)
const HURT_TINT: Color = Color(1.0, 0.4, 0.4, 0.45)
const STUN_MARK: Color = Color(0.55, 1.0, 0.62)
const JUMP_STRETCH: Vector2 = Vector2(0.78, 1.22)
const LANDING_SQUASH: Vector2 = Vector2(1.35, 0.68)
## Удар о землю, при котором сжатие и пыль наибольшие.
const HARD_LANDING_SPEED: float = 700.0
const SHAPE_RECOVERY: float = 14.0
const STEP_RECOVERY: float = 22.0
const RUN_LEAN: float = 0.09
const STRIDES_PER_SECOND: float = 3.2
const LEG_HEIGHT: float = 3.0
const SCARF_POINTS: int = 7
const SCARF_PART: float = 5.0
const HAND_REACH: float = 24.0

@onready var _dust: CPUParticles2D = $Dust

## Только что ранен: мигает, пока его нельзя ранить снова.
var blinking: bool = false

var _texture: ImageTexture
var _shape: Vector2 = Vector2.ONE
var _step_offset: float = 0.0
var _facing: float = 1.0
var _lean: float = 0.0
## Сколько тепла осталось: замерзая, герой синеет.
var _warmth: float = 1.0
## Оцепенел: глаза закрыты, над головой кружат точки.
var _stunned: bool = false
var _on_floor: bool = true
var _run: float = 0.0
var _time: float = 0.0
var _stride: float = 0.0
## Хвост шарфа: точки в координатах комнаты, тянутся друг за другом.
var _scarf: PackedVector2Array = []
var _hand: Vector2 = Vector2.ZERO
var _hand_color: Color = Color.WHITE
var _aiming: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_texture = RuneIcons.draw_letters(DRAWING, COLORS)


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
	_scarf.clear()


## run_share: скорость бега от -1 до 1, warmth: доля тепла мага.
func animate(delta: float, run_share: float, warmth: float, stunned: bool, on_floor: bool) -> void:
	_warmth = warmth
	_stunned = stunned
	_on_floor = on_floor
	_run = run_share
	_time += delta
	if absf(run_share) > 0.05:
		_stride += delta * STRIDES_PER_SECOND * absf(run_share)
		if not _aiming:
			_facing = signf(run_share)
	_shape = _shape.lerp(Vector2.ONE, 1.0 - exp(-SHAPE_RECOVERY * delta))
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-STEP_RECOVERY * delta))
	_lean = lerpf(_lean, clampf(run_share, -1.5, 1.5) * RUN_LEAN, 1.0 - exp(-SHAPE_RECOVERY * delta))
	_move_scarf(delta)
	queue_redraw()


## Огонёк заклинания. Пока маг целится, он вылетает вперёд и маг смотрит туда же.
func hold_spell(delta: float, aim: Vector2, aiming: bool, color: Color) -> void:
	_aiming = aiming
	_hand_color = _hand_color.lerp(color, 1.0 - exp(-12.0 * delta))
	if aiming and absf(aim.x) > 0.1:
		_facing = signf(aim.x)
	var wanted: Vector2 = Vector2(_facing * -13.0, -30.0 + 2.5 * sin(_time * 2.6))
	if aiming:
		wanted = Vector2(0.0, -22.0) + aim * HAND_REACH
	_hand = _hand.lerp(wanted, 1.0 - exp(-16.0 * delta))


## Где огонёк, в координатах комнаты.
func hand_place() -> Vector2:
	return position + _hand


func hand_color() -> Color:
	return _hand_color


func _draw() -> void:
	_draw_scarf()
	var color: Color = COLD_TINT.lerp(Color.WHITE, smoothstep(0.05, 0.6, _warmth))
	if _stunned:
		color = color.lerp(STUNNED_TINT, 0.8)
	if blinking and fmod(_time, 0.16) < 0.08:
		color = HURT_TINT
	var stretch: Transform2D = Transform2D(
		Vector2(_shape.x * _facing, 0.0), Vector2(-_lean, _shape.y), Vector2(0.0, _step_offset))
	draw_set_transform_matrix(stretch)
	_draw_legs(color)
	# На бегу тело покачивается, стоя маг дышит.
	var bob: float = 0.0
	if _on_floor:
		bob = -absf(sin(_stride * TAU)) * DOT if absf(_run) > 0.05 else \
			(DOT * 0.5 if sin(_time * 2.4) > 0.0 else 0.0)
	var size: Vector2 = _texture.get_size() * DOT
	var corner: Vector2 = Vector2(-size.x * 0.5, -size.y - LEG_HEIGHT * DOT + DOT + bob)
	draw_texture_rect(_texture, Rect2(corner, size), false, color)
	_draw_eyes(corner)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _stunned:
		for n: int in 3:
			var angle: float = _time * 4.0 + n * TAU / 3.0
			var place: Vector2 = Vector2(cos(angle) * 18.0, -56.0 + sin(angle) * 5.0)
			draw_rect(Rect2((place / DOT).round() * DOT, Vector2(4.0, 4.0)), STUN_MARK)


func _draw_legs(color: Color) -> void:
	var swing: float = sin(_stride * TAU) if absf(_run) > 0.05 else 0.0
	for side: float in [-1.0, 1.0]:
		var forward: float = roundf(swing * side * 2.0) * DOT
		var lift: float = maxf(0.0, cos(_stride * TAU) * side) * 3.0 if absf(_run) > 0.05 else 0.0
		if not _on_floor:
			forward = side * -DOT
			lift = 3.0 if side > 0.0 else 0.0
		draw_rect(Rect2(side * 5.0 - 3.0 + forward, -LEG_HEIGHT * DOT - lift, 6.0,
			LEG_HEIGHT * DOT), BOOT * color)


func _draw_eyes(corner: Vector2) -> void:
	var color: Color = EYE_COLD.lerp(EYE_WARM, smoothstep(0.1, 0.5, _warmth))
	# Моргает раз в несколько секунд.
	var closed: bool = _stunned or _warmth <= 0.0 or fmod(_time, 3.7) < 0.12
	for x: float in [6.0, 9.0]:
		draw_rect(Rect2(corner + Vector2(x, 6.0 if closed else 5.0) * DOT,
			Vector2(1.0, 1.0 if closed else 2.0) * DOT), color.darkened(0.5) if closed else color)


func _move_scarf(delta: float) -> void:
	var root: Vector2 = position + Vector2(-_facing * 7.0, -29.0 * _shape.y + _step_offset)
	if _scarf.is_empty():
		for n: int in SCARF_POINTS:
			_scarf.append(root + Vector2(-_facing * n * SCARF_PART * 0.5, n * 2.0))
	_scarf[0] = root
	for n: int in range(1, SCARF_POINTS):
		var flutter: float = sin(_time * 7.0 - n * 0.9) * (14.0 + 40.0 * minf(1.0, absf(_run)))
		_scarf[n] += Vector2(-_facing * 26.0, 62.0 + flutter) * delta
		var back: Vector2 = _scarf[n] - _scarf[n - 1]
		if back.length() > SCARF_PART:
			_scarf[n] = _scarf[n - 1] + back.normalized() * SCARF_PART


func _draw_scarf() -> void:
	for n: int in range(_scarf.size() - 1, 0, -1):
		var wide: float = 6.0 if n < SCARF_POINTS - 2 else 4.0
		var from: Vector2 = _scarf[n - 1] - position
		var to: Vector2 = _scarf[n] - position
		for part: int in 3:
			var place: Vector2 = (from.lerp(to, part / 3.0) / DOT).round() * DOT
			draw_rect(Rect2(place - Vector2.ONE * wide * 0.5, Vector2.ONE * wide),
				SCARF.darkened(0.06 * n))


func _puff(amount: int) -> void:
	_dust.amount = maxi(1, amount)
	_dust.restart()
