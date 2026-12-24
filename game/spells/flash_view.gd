extends Node2D
## Летящие сгустки магии, взрывы и звёзды попаданий. Сам рисунок считает flash.gdshader.
## Только картинка, на правила не влияет.

const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Projectile: GDScript = preload("res://sim/spells/projectile.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const Wave: GDScript = preload("res://sim/spells/wave.gd")
const WorldView: GDScript = preload("res://game/rooms/world_view.gd")
const GlowView: GDScript = preload("res://game/glow_view.gd")
const SHADER: Shader = preload("res://game/spells/flash.gdshader")
const DOT: float = 2.0

enum Shape { BLAST, STAR, COMET }
enum Look { FIRE, MOTION, FOE, ICE }

## Белый центр, яркий, основной, тёмный край, дым.
const PALETTE: Dictionary[Look, Array] = {
	Look.FIRE: [Color(1.0, 0.98, 0.82), Color(1.0, 0.8, 0.3), Color(0.99, 0.47, 0.13),
		Color(0.66, 0.16, 0.13), Color(0.2, 0.15, 0.2)],
	Look.MOTION: [Color(0.94, 1.0, 0.92), Color(0.62, 1.0, 0.68), Color(0.26, 0.84, 0.54),
		Color(0.09, 0.46, 0.43), Color(0.13, 0.24, 0.28)],
	Look.FOE: [Color(1.0, 0.94, 1.0), Color(1.0, 0.62, 0.86), Color(0.9, 0.27, 0.56),
		Color(0.48, 0.1, 0.42), Color(0.17, 0.09, 0.2)],
	Look.ICE: [Color(1.0, 1.0, 1.0), Color(0.82, 0.97, 1.0), Color(0.52, 0.84, 1.0),
		Color(0.27, 0.52, 0.87), Color(0.24, 0.32, 0.5)],
}
## Чем и как сильно вспышка освещает комнату.
const LIGHT: Dictionary[Look, Color] = {
	Look.FIRE: Color(1.0, 0.6, 0.15), Look.MOTION: Color(0.45, 0.95, 0.55),
	Look.FOE: Color(1.0, 0.4, 0.75), Look.ICE: Color(0.6, 0.9, 1.0),
}
const COMET_SIZE: float = 104.0
const FOE_COMET_SIZE: float = 80.0
## При замедлении времени взрыв всё равно идёт не медленнее этой доли обычного.
const SLOWEST: float = 0.5

## Сгусток летит плавно и между шагами игры, иначе при замедлении он скачет.
var _before: Dictionary[Projectile, Vector2] = {}
var _now: Dictionary[Projectile, Vector2] = {}
var _flashes: Array[Flash] = []
var _session: Session
var _white: ImageTexture
## Своё случайное число: картинка не должна влиять на повтор игры.
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


## Одна вспышка: где, какая, сколько живёт.
class Flash:
	var place: Vector2
	var shape: Shape
	var look: Look
	var size: float
	var life: float
	var angle: float = 0.0
	var age: float = 0.0
	var seed_share: float = 0.0


func _ready() -> void:
	var dot: Image = Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(dot)
	var colors: PackedColorArray = []
	for look: Look in PALETTE:
		for color: Color in PALETTE[look]:
			colors.append(color)
	var shader_material: ShaderMaterial = ShaderMaterial.new()
	shader_material.shader = SHADER
	shader_material.set_shader_parameter("palette", colors)
	material = shader_material


func setup(session: Session) -> void:
	_session = session
	_before.clear()
	_now.clear()
	_flashes.clear()


## Вызывается после каждого шага игры.
func after_step(aim: Vector2) -> void:
	_before = _now
	_now = {}
	for projectile: Projectile in _session.projectiles:
		_now[projectile] = projectile.position
	if _session.cast_plan != null:
		_flash(Shape.STAR, _look_of(_session.cast_plan.essence),
			_session.center() + aim * 34.0, 92.0, 0.16, aim)
	for projectile: Projectile in _session.bursts:
		var look: Look = _look_of(projectile.essence) if projectile.owner == null else Look.FOE
		_flash(Shape.BLAST, look, projectile.position, 176.0 if projectile.owner == null else 104.0, 0.55)
	for enemy: Enemy in _session.enemies:
		if enemy.vitals.just_hurt:
			_flash(Shape.STAR, Look.FIRE, enemy.center(), 120.0, 0.2, _way_of(enemy))
	for enemy: Enemy in _session.fallen:
		var frozen: bool = enemy.vitals.killed_by in [&"cold", &"ice"]
		_flash(Shape.BLAST, Look.ICE if frozen else Look.FOE, enemy.center(), 208.0, 0.7)
		_flash(Shape.STAR, Look.ICE if frozen else Look.FIRE, enemy.center(), 200.0, 0.24, _way_of(enemy))


## Снаряды и взрывы освещают комнату вокруг.
func light_up(world_view: WorldView, glow: GlowView) -> void:
	for projectile: Projectile in _session.projectiles:
		var place: Vector2 = _place_of(projectile)
		var color: Color = LIGHT[_look_of(projectile.essence) if projectile.owner == null else Look.FOE]
		world_view.add_light(place, 210.0, color, 1.6)
		glow.add(place, 52.0, Color(color, 0.7))
		glow.add(place - projectile.direction * 26.0, 34.0, Color(color, 0.35))
	for flash: Flash in _flashes:
		if flash.shape == Shape.BLAST:
			var fade: float = 1.0 - flash.age / flash.life
			world_view.add_light(flash.place, flash.size * 1.9, LIGHT[flash.look], 2.8 * fade * fade)
			glow.add(flash.place, flash.size * 0.62, Color(LIGHT[flash.look], 0.9 * fade * fade))


func _process(delta: float) -> void:
	delta = maxf(delta, delta / Engine.time_scale * SLOWEST)
	for flash: Flash in _flashes:
		flash.age += delta
	_flashes = _flashes.filter(func(flash: Flash) -> bool: return flash.age < flash.life)
	queue_redraw()


func _draw() -> void:
	if _session == null:
		return
	for projectile: Projectile in _session.projectiles:
		var own: bool = projectile.owner == null
		_draw_shape(Shape.COMET, _look_of(projectile.essence) if own else Look.FOE,
			_place_of(projectile) - projectile.direction * 20.0,
			COMET_SIZE if own else FOE_COMET_SIZE, 0.0, 0.5, projectile.direction.angle())
	for flash: Flash in _flashes:
		_draw_shape(flash.shape, flash.look, flash.place, flash.size,
			flash.age / flash.life, flash.seed_share, flash.angle)


## Всё о вспышке шейдер узнаёт из цвета прямоугольника: так их можно рисовать сколько угодно.
func _draw_shape(
	shape: Shape, look: Look, place: Vector2, size: float, age: float, seed_share: float, angle: float
) -> void:
	var half: float = roundf(size * 0.5 / DOT)
	var corner: Vector2 = (place / DOT).round() * DOT - Vector2.ONE * half * DOT
	draw_texture_rect_region(_white, Rect2(corner, Vector2.ONE * half * 2.0 * DOT),
		Rect2(-half, -half, half * 2.0, half * 2.0),
		Color(age, (shape + 0.05 + 0.9 * seed_share) / 4.0, (look + 0.5) / 4.0,
			0.1 + 0.9 * fposmod(angle, TAU) / TAU), false, false)


func _flash(
	shape: Shape, look: Look, place: Vector2, size: float, life: float, way: Vector2 = Vector2.RIGHT
) -> void:
	var flash: Flash = Flash.new()
	flash.shape = shape
	flash.look = look
	flash.place = place
	flash.size = size
	flash.life = life
	flash.angle = way.angle()
	flash.seed_share = _random.randf()
	_flashes.append(flash)


func _look_of(essence: Rune.Essence) -> Look:
	return Look.FIRE if essence == Rune.Essence.HEAT else Look.MOTION


## Вдоль удара, а если враг просто горит или замерзает, то наискось.
func _way_of(enemy: Enemy) -> Vector2:
	return enemy.last_blow if enemy.last_blow != Vector2.ZERO else Vector2(1.0, -1.0)


func _place_of(projectile: Projectile) -> Vector2:
	var now: Vector2 = _now.get(projectile, projectile.position)
	return _before.get(projectile, now).lerp(now, Engine.get_physics_interpolation_fraction())
