extends Control
## Название игры, высеченное точками. Верх горячий, низ ледяной:
## сколько тепла пришло в одно место, столько ушло из другого.

const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const DOT: float = 6.0
const GAP: int = 2
const SPACE: int = 7
## Верхние три строки заняты только у «Й», две нижние только у «Д».
const ROWS: int = 16
const HOT_TOP: Color = Color(1.0, 0.95, 0.72)
const HOT: Color = Color(1.0, 0.62, 0.2)
const COLD: Color = Color(0.4, 0.74, 1.0)
const COLD_LOW: Color = Color(0.86, 0.96, 1.0)
const SHADOW: Color = Color(0.02, 0.02, 0.05)
const TITLE: String = "РУННЫЙ ДОЛГ"
const LETTER_DELAY: float = 0.09
const LETTER_TIME: float = 0.55
const LETTERS: Dictionary[String, String] = {
	"Р": "
........
........
........
######..
.##..##.
.##...##
.##...##
.##..##.
.#####..
.##.....
.##.....
.##.....
.##.....
####....
........
........",
	"У": "
........
........
........
###..###
.##...#.
.##...#.
..##.##.
..##.#..
...###..
...##...
...##...
..##....
#.##....
###.....
........
........",
	"Н": "
........
........
........
###..###
.##..##.
.##..##.
.##..##.
.######.
.######.
.##..##.
.##..##.
.##..##.
.##..##.
###..###
........
........",
	"Ы": "
............
............
............
####....####
.##......##.
.##......##.
.##......##.
.#####...##.
.##..##..##.
.##...##.##.
.##...##.##.
.##...##.##.
.##..##..##.
######..####
............
............",
	"Й": "
..#..#..
...##...
........
###..###
.##..##.
.##..##.
.##.###.
.##.###.
.######.
.###.##.
.###.##.
.##..##.
.##..##.
###..###
........
........",
	"Д": "
..........
..........
..........
..#######.
...##.##..
...##.##..
...##.##..
...##.##..
...##.##..
...##.##..
...#..##..
..##..##..
..##..##..
##########
##......##
#........#",
	"О": "
........
........
........
..####..
.##..##.
##....##
##....##
##....##
##....##
##....##
##....##
##....##
.##..##.
..####..
........
........",
	"Л": "
.........
.........
.........
..#######
...##.##.
...##.##.
...##.##.
...##.##.
...##.##.
...##.##.
...#..##.
#.##..##.
####..##.
.##..####
.........
.........",
	"Г": "
.......
.......
.......
#######
.##..##
.##...#
.##....
.##....
.##....
.##....
.##....
.##....
.##....
####...
.......
.......",
}

var _time: float = 0.0
var _places: Array[Vector2] = []
var _pictures: Array[ImageTexture] = []
var _shadows: Array[ImageTexture] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x: int = 0
	var white: Dictionary[String, Color] = {"#": Color.WHITE}
	for letter: String in TITLE:
		if letter == " ":
			x += SPACE
			continue
		var plain: ImageTexture = RuneIcons.draw_letters(LETTERS[letter], white)
		_pictures.append(_paint(plain.get_image()))
		_shadows.append(plain)
		_places.append(Vector2(x, 0.0) * DOT)
		x += plain.get_width() + GAP
	custom_minimum_size = Vector2(x - GAP, ROWS) * DOT


## Буквы загораются заново, слева направо.
func start() -> void:
	_time = 0.0


func skip_to_end() -> void:
	_time = 100.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	for n: int in _pictures.size():
		var share: float = clampf((_time - n * LETTER_DELAY) / LETTER_TIME, 0.0, 1.0)
		if share <= 0.0:
			continue
		var ease_out: float = 1.0 - pow(1.0 - share, 3.0)
		var area: Rect2 = Rect2(_places[n] + Vector2(0.0, (1.0 - ease_out) * -18.0).round(),
			_pictures[n].get_size() * DOT)
		for side: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(0, 2)]:
			draw_texture_rect(_shadows[n], Rect2(area.position + side * DOT * 0.6, area.size), false,
				Color(SHADOW, ease_out * 0.9))
		draw_texture_rect(_pictures[n], area, false, Color(1.0, 1.0, 1.0, ease_out))
		# Пока буква остывает, она белая от жара. Потом по названию изредка пробегает отблеск.
		var shine: float = 1.0 - ease_out
		var wave: float = fmod(_time, 7.0) - 3.0 - n * 0.07
		shine = maxf(shine, 0.4 * maxf(0.0, 1.0 - absf(wave) * 5.0))
		if shine > 0.01:
			draw_texture_rect(_shadows[n], area, false, Color(1.0, 0.96, 0.85, shine))


func _paint(picture: Image) -> ImageTexture:
	for y: int in picture.get_height():
		var share: float = clampf((y - 3.0) / 10.0, 0.0, 1.0)
		var color: Color = HOT_TOP.lerp(HOT, share / 0.5) if share <= 0.5 \
			else COLD.lerp(COLD_LOW, (share - 0.5) / 0.5)
		if y < 3:
			color = HOT_TOP
		for x: int in picture.get_width():
			if picture.get_pixel(x, y).a > 0.0:
				# Правая кромка темнее: буква кажется выпуклой.
				var last: bool = x + 1 >= picture.get_width() or picture.get_pixel(x + 1, y).a == 0.0
				picture.set_pixel(x, y, color.darkened(0.28) if last else color)
	return ImageTexture.create_from_image(picture)
