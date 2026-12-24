extends RefCounted
## Значки рун, нарисованные знаками: # закрашенная точка.
## Белые, цвет задаёт тот, кто рисует. У руны без значка будет знак вопроса.

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const WATER: Color = Color(0.45, 0.8, 1.0)
const EARTH: Color = Color(0.86, 0.7, 0.5)
const ENEMY: Color = Color(0.95, 0.52, 0.85)
const HEAT: Color = Color(1.0, 0.62, 0.2)
const MOTION: Color = Color(0.45, 0.95, 0.55)
const FORM: Color = Color(0.8, 0.76, 1.0)
const CHANGE: Color = Color(1.0, 0.82, 0.4)

const DRAWINGS: Dictionary[StringName, String] = {
	&"nearby_water": "
.....#.....
....###....
....###....
...#####...
..#######..
.#########.
.#########.
.##.######.
.###.#####.
..#######..
....###....",
	&"earth": "
.....##....
....####...
...##.##...
...#..###..
..##.####.#
.##.######.
.#.######.#
...........
#####.#####
#####.#####
...........",
	&"enemy": "
##.......##
###.....###
.#########.
.#########.
.#..###..#.
.#..###..#.
.#########.
.#########.
.##.#.#.##.
..#.#.#.#..
...........",
	&"heat": "
.....#.....
....##.....
....###.#..
...####.##.
..########.
.####.####.
.###...###.
.###...###.
.####.####.
..#######..
....###....",
	&"motion": "
...........
.##...##...
..##...##..
...##...##.
....##...##
.....##...#
....##...##
...##...##.
..##...##..
.##...##...
...........",
	&"projectile": "
...........
......###..
##...#####.
....#######
.##.###.###
....###.###
.##.#######
....#######
##...#####.
......###..
...........",
	&"wave": "
.......#...
........##.
....#....#.
.....#...##
..#...#...#
##.#..#...#
..#...#...#
.....#...##
....#....#.
........##.
.......#...",
	&"bounce": "
......#####
.......####
#.......###
##.....##.#
.##...##...
..##.##....
...###.....
....#......
...........
###########
###########",
	&"unknown": "
...####....
..######...
..##..##...
......##...
.....##....
....##.....
....##.....
...........
....##.....
....##.....
...........",
}

static var _ready_icons: Dictionary[StringName, ImageTexture] = {}


static func icon(rune: Rune) -> ImageTexture:
	var id: StringName = rune.id if DRAWINGS.has(rune.id) else &"unknown"
	if not _ready_icons.has(id):
		_ready_icons[id] = draw_letters(DRAWINGS[id], {"#": Color.WHITE})
	return _ready_icons[id]


static func color(rune: Rune) -> Color:
	match rune.kind:
		Rune.Kind.SOURCE:
			return {Rune.Origin.WATER: WATER, Rune.Origin.ENEMY: ENEMY}.get(rune.origin, EARTH)
		Rune.Kind.ESSENCE:
			return HEAT if rune.essence == Rune.Essence.HEAT else MOTION
		Rune.Kind.FORM:
			return FORM
	return CHANGE


## Превращает рисунок из знаков в картинку. Знаки без цвета остаются прозрачными.
static func draw_letters(drawing: String, colors: Dictionary[String, Color]) -> ImageTexture:
	var rows: PackedStringArray = drawing.strip_edges().split("\n")
	var image: Image = Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y: int in rows.size():
		for x: int in rows[y].length():
			if colors.has(rows[y][x]):
				image.set_pixel(x, y, colors[rows[y][x]])
	return ImageTexture.create_from_image(image)
