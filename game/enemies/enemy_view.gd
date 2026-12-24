extends Node2D
## Рисует врагов и предупреждает об их нападении. На правила не влияет.
## Бегун приседает и дрожит перед броском, у стрелка разгорается глаз и видна линия выстрела.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const EnemyType: GDScript = preload("res://sim/enemies/enemy_type.gd")
const WorldView: GDScript = preload("res://game/rooms/world_view.gd")
const GlowView: GDScript = preload("res://game/glow_view.gd")
const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const DOT: float = 2.0
## Смотрят вправо. Ноги рисуются отдельно.
const DRAWINGS: Dictionary[StringName, String] = {
	&"runner": "
.hh........hh...
.hhh......hhh...
..hhoooooohhh...
...oVVVVVVVVo...
..oVVVVVVVVVVo..
.oVVVVVeeVVeevo.
.oVVVVVeeVVeevo.
oVVVVVVVVVVVVvo.
oVVVVVommmmmmvo.
oVVVVVtmtmtmtvo.
.oVVVVVVVVVVvo..
..oVVVVVVVvvo...
...ooooooooo....",
	&"shooter": "
....oooo....
...oPPPPo...
..oPPPPPPo..
.oPPooooPPo.
.oPoeeeeoPo.
.oPoeeeeoPo.
.oPPooooPPo.
..oPPPPPPo..
...oPPPPo...
....obbo....
..oPPPPPPo..
.oPPPppPPPo.
.oPPPppPPPo.
.oPPpppppPo.
.oPPpppppPo.
oPPppppppPPo
oPPppppppPPo
oooooooooooo",
}
const COLORS: Dictionary[String, Color] = {
	"o": Color(0.16, 0.06, 0.17), "V": Color(0.72, 0.31, 0.56), "v": Color(0.48, 0.19, 0.44),
	"h": Color(0.95, 0.87, 0.72), "e": Color(1.0, 0.93, 0.45), "m": Color(0.13, 0.03, 0.1),
	"t": Color(0.97, 0.93, 0.85), "P": Color(0.58, 0.37, 0.74), "p": Color(0.38, 0.23, 0.55),
	"b": Color(0.95, 0.75, 0.35),
}
const LEG: Color = Color(0.36, 0.15, 0.35)
const EYE: Color = Color(1.0, 0.5, 0.2)
const RIFT: Color = Color(0.95, 0.4, 0.85)
const COLD_TINT: Color = Color(0.45, 0.72, 1.0)
const STUNNED_TINT: Color = Color(0.55, 0.55, 0.62)
const STUN_MARK: Color = Color(0.55, 1.0, 0.62)
const ICE: Color = Color(0.75, 0.94, 1.0)
const DANGER: Color = Color(1.0, 0.36, 0.28)
const FLASH_TIME: float = 0.13
const LEG_HEIGHT: float = 4.0
## От удара враг сжимается, а в полёте кувыркается.
const PUNCH_TIME: float = 0.22
const TUMBLE: float = 0.0016
const STRIDE_LENGTH: float = 46.0

var _session: Session
var _textures: Dictionary[StringName, ImageTexture] = {}
var _white: Dictionary[StringName, ImageTexture] = {}
## Где враг был шаг назад и где сейчас: между шагами рисуем плавный переход.
var _before: Dictionary[Enemy, Vector2] = {}
var _now: Dictionary[Enemy, Vector2] = {}
var _flash: Dictionary[Enemy, float] = {}
var _punch: Dictionary[Enemy, float] = {}
var _stride: Dictionary[Enemy, float] = {}
var _time: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var white: Dictionary[String, Color] = {}
	for letter: String in COLORS:
		white[letter] = Color.WHITE
	for id: StringName in DRAWINGS:
		_textures[id] = RuneIcons.draw_letters(DRAWINGS[id], COLORS)
		_white[id] = RuneIcons.draw_letters(DRAWINGS[id], white)


func setup(session: Session) -> void:
	_session = session
	_before.clear()
	_now.clear()
	_flash.clear()
	_punch.clear()
	_stride.clear()


## Вызывается после каждого шага игры.
func after_step() -> void:
	for enemy: Enemy in _session.fallen:
		for memory: Dictionary in [_before, _now, _flash, _punch, _stride]:
			memory.erase(enemy)
	for enemy: Enemy in _session.enemies:
		var feet: Vector2 = _feet_of(enemy)
		_before[enemy] = _now.get(enemy, feet)
		_now[enemy] = feet
		_stride[enemy] = _stride.get(enemy, 0.0) + absf(feet.x - _before[enemy].x) / STRIDE_LENGTH
		if enemy.vitals.just_hurt:
			_flash[enemy] = FLASH_TIME
			_punch[enemy] = PUNCH_TIME


## Глаза и разломы освещают комнату вокруг.
func light_up(world_view: WorldView, glow: GlowView) -> void:
	for enemy: Enemy in _session.enemies:
		var middle: Vector2 = _place_of(enemy) + Vector2.UP * enemy.type.body.body_height * 0.5
		if enemy.state == Enemy.State.APPEARING:
			world_view.add_light(middle, 170.0, RIFT, 1.5 * enemy.progress())
			glow.add(middle, 60.0 * enemy.progress(), Color(RIFT, 0.5))
			continue
		world_view.add_light(middle, 95.0, RIFT.lerp(Color.WHITE, 0.4), 0.7)
		if enemy.type.attack == EnemyType.Attack.SHOT and not enemy.vitals.stunned:
			var charge: float = enemy.progress() if enemy.state == Enemy.State.PREPARING else 0.0
			glow.add(_eye_of(enemy), lerpf(13.0, 40.0, charge), Color(EYE, lerpf(0.5, 1.0, charge)))
			world_view.add_light(_eye_of(enemy), 90.0 + 90.0 * charge, EYE, 0.6 + 1.2 * charge)


func _process(delta: float) -> void:
	_time += delta
	for enemy: Enemy in _flash:
		_flash[enemy] -= delta
	for enemy: Enemy in _punch:
		_punch[enemy] = maxf(0.0, _punch[enemy] - delta)
	queue_redraw()


func _draw() -> void:
	if _session == null:
		return
	for enemy: Enemy in _session.enemies:
		if not _now.has(enemy):
			continue
		if enemy.state == Enemy.State.APPEARING:
			_draw_rift(enemy)
			continue
		if enemy.state == Enemy.State.PREPARING:
			_draw_warning(enemy)
		_draw_body(enemy)
		_draw_health(enemy)
		if enemy.vitals.stunned:
			for n: int in 3:
				var angle: float = _time * 4.0 + n * TAU / 3.0
				_draw_dot(_top_of(enemy) + Vector2(cos(angle) * 16.0, sin(angle) * 4.0 - 4.0), 2.0, STUN_MARK)


func _draw_body(enemy: Enemy) -> void:
	var share: float = enemy.vitals.share()
	var color: Color = COLD_TINT.lerp(Color.WHITE, smoothstep(0.1, 0.6, share))
	if enemy.vitals.stunned:
		color = color.lerp(STUNNED_TINT, 0.8)
	var shape: Vector2 = Vector2.ONE
	var place: Vector2 = _place_of(enemy)
	match enemy.state:
		Enemy.State.PREPARING:
			var wound: float = enemy.progress()
			if enemy.type.attack == EnemyType.Attack.LUNGE:
				shape = Vector2(1.0 + 0.2 * wound, 1.0 - 0.28 * wound)
				place.x += sin(_time * 70.0) * 1.5 * wound
		Enemy.State.ATTACKING:
			shape = Vector2(1.25, 0.82)
	if enemy.thrown:
		shape = Vector2(0.88, 1.12)
	var punch: float = _punch.get(enemy, 0.0) / PUNCH_TIME
	shape *= Vector2(1.0 + 0.45 * punch, 1.0 - 0.35 * punch)
	# Замёрзший мелко дрожит.
	if share < 0.35 and not enemy.trapped:
		place.x += sin(_time * 50.0)
	var tilt: float = clampf(enemy.body.speed_x * TUMBLE, -0.6, 0.6) if enemy.thrown else 0.0
	draw_set_transform_matrix(Transform2D(tilt, place) * Transform2D(
		Vector2(shape.x * enemy.facing, 0.0), Vector2(0.0, shape.y), Vector2.ZERO))
	var stride: float = _stride.get(enemy, 0.0) * TAU
	for side: float in [-1.0, 1.0]:
		var forward: float = roundf(sin(stride) * side * 2.0) * DOT if enemy.body.on_floor else side * 2.0
		draw_rect(Rect2(side * enemy.type.body.body_width * 0.24 - 3.0 + forward, -LEG_HEIGHT, 6.0,
			LEG_HEIGHT), LEG * color)
	var flashing: bool = _flash.get(enemy, 0.0) > 0.0
	var texture: ImageTexture = (_white if flashing else _textures)[enemy.type.id]
	var size: Vector2 = texture.get_size() * DOT
	draw_texture_rect(texture, Rect2(Vector2(-size.x * 0.5, -size.y - LEG_HEIGHT + DOT), size),
		false, Color.WHITE if flashing else color)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if enemy.trapped:
		var ice: Rect2 = Rect2(_place_of(enemy) - Vector2(size.x * 0.5, size.y), size).grow(3.0)
		draw_rect(ice, Color(ICE, 0.35))
		draw_rect(ice, Color(ICE, 0.9), false, 2.0)


func _draw_warning(enemy: Enemy) -> void:
	var share: float = enemy.progress()
	if enemy.type.attack == EnemyType.Attack.SHOT:
		var from: Vector2 = _eye_of(enemy)
		var to: Vector2 = _find_end(from, enemy.aim)
		# Перед самым выстрелом линия замирает и становится сплошной.
		if enemy.timer <= Enemy.AIM_LOCK_TICKS:
			draw_line(from, to, Color(DANGER, 0.85), 2.0)
		else:
			draw_dashed_line(from, to, Color(DANGER, 0.2 + 0.4 * share), 2.0, 8.0)
	var mark: Vector2 = _top_of(enemy) + Vector2(-2.0, -20.0)
	draw_rect(Rect2(mark - Vector2(2.0, 2.0), Vector2(8.0, 20.0)), Color(0.05, 0.02, 0.06, 0.8))
	draw_rect(Rect2(mark, Vector2(4.0, 10.0)), DANGER)
	draw_rect(Rect2(mark + Vector2(0.0, 12.0), Vector2(4.0, 4.0)), DANGER)


## Куда упрётся выстрел, если никто не помешает.
func _find_end(from: Vector2, way: Vector2) -> Vector2:
	var end: Vector2 = from
	for n: int in 170:
		end = from + way * n * CellWorld.CELL * 0.75
		var cell: Vector2i = Vector2i((end / CellWorld.CELL).floor())
		if n > 2 and _session.world.is_solid(cell.x, cell.y):
			break
	return end


## Раненому рисуем, сколько ещё осталось.
func _draw_health(enemy: Enemy) -> void:
	var most: int = enemy.vitals.max_health()
	if enemy.vitals.health == most:
		return
	var left: Vector2 = _top_of(enemy) + Vector2(-most * 4.0, -2.0)
	for n: int in most:
		draw_rect(Rect2(left + Vector2(n * 8.0 - 1.0, -1.0), Vector2(8.0, 6.0)), Color(0.05, 0.02, 0.06))
		draw_rect(Rect2(left + Vector2(n * 8.0, 0.0), Vector2(6.0, 4.0)),
			DANGER if n < enemy.vitals.health else Color(0.25, 0.2, 0.28))


## Разлом: точки стягиваются в кольцо, внутри проступает силуэт.
func _draw_rift(enemy: Enemy) -> void:
	var share: float = enemy.progress()
	var middle: Vector2 = _place_of(enemy) + Vector2.UP * enemy.type.body.body_height * 0.5
	for n: int in 22:
		var angle: float = n * TAU / 22.0 + _time * 3.0
		var reach: float = lerpf(64.0, 24.0, share) + 5.0 * sin(n * 2.4 + _time * 9.0)
		_draw_dot(middle + Vector2.from_angle(angle) * reach * Vector2(0.8, 1.0),
			2.0 if n % 3 == 0 else 1.0, Color(RIFT, 0.35 + 0.65 * share))
	var texture: ImageTexture = _white[enemy.type.id]
	var size: Vector2 = texture.get_size() * DOT
	draw_set_transform_matrix(Transform2D(
		Vector2(enemy.facing, 0.0), Vector2(0.0, share), _place_of(enemy)))
	draw_texture_rect(texture, Rect2(Vector2(-size.x * 0.5, -size.y), size), false,
		Color(RIFT, share * 0.8))
	draw_set_transform_matrix(Transform2D.IDENTITY)


func _draw_dot(place: Vector2, size: float, color: Color) -> void:
	draw_rect(Rect2((place / DOT).floor() * DOT, Vector2.ONE * DOT * size), color)


func _place_of(enemy: Enemy) -> Vector2:
	var now: Vector2 = _now.get(enemy, _feet_of(enemy))
	return _before.get(enemy, now).lerp(now, Engine.get_physics_interpolation_fraction())


func _feet_of(enemy: Enemy) -> Vector2:
	return Vector2(enemy.center().x, enemy.box().end.y)


func _top_of(enemy: Enemy) -> Vector2:
	return _place_of(enemy) + Vector2.UP * (enemy.type.body.body_height + 10.0)


func _eye_of(enemy: Enemy) -> Vector2:
	return _place_of(enemy) + Vector2(enemy.facing, -28.0)
