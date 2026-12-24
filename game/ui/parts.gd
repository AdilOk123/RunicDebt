extends RefCounted
## Надписи, рамки и кнопки в стиле игры: общие для всех экранов.

const TEXT: Color = Color(0.95, 0.93, 0.9)
const FAINT: Color = Color(0.72, 0.7, 0.79)
const PANEL: Color = Color(0.095, 0.09, 0.15, 0.94)
const PANEL_HOVER: Color = Color(0.18, 0.16, 0.26, 0.97)
const FRAME: Color = Color(0.36, 0.34, 0.49)
const CHOSEN: Color = Color(0.29, 0.19, 0.11, 0.97)
const ACCENT: Color = Color(1.0, 0.8, 0.38)
## Шрифты с засечками, которые есть в Windows. Не найдётся ни один, будет обычный.
const TITLE_FONTS: PackedStringArray = ["Palatino Linotype", "Constantia", "Georgia", "Cambria"]
## Рамка рисуется точками 2×2, как всё в игре. Края такой ширины не растягиваются.
const DOT: int = 2
const PICTURE: int = 24
const MARGIN: int = 8

static var _title_font: SystemFont
static var _boxes: Dictionary[String, StyleBoxTexture] = {}


static func title_font() -> Font:
	if _title_font == null:
		_title_font = SystemFont.new()
		_title_font.font_names = TITLE_FONTS
		_title_font.font_weight = 700
	return _title_font


static func make_label(text: String, size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func make_title(text: String, size: int, color: Color) -> Label:
	var label: Label = make_label(text, size, color)
	label.add_theme_font_override("font", title_font())
	return label


## Выбранная кнопка отличается и цветом, и рамкой с ромбами по углам.
static func make_button(size: Vector2) -> Button:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = size
	button.add_theme_stylebox_override("normal", make_box(PANEL, FRAME))
	button.add_theme_stylebox_override("hover", make_box(PANEL_HOVER, FAINT))
	button.add_theme_stylebox_override("pressed", make_box(CHOSEN, ACCENT, true))
	button.add_theme_stylebox_override("hover_pressed", make_box(CHOSEN.lightened(0.06), ACCENT, true))
	var focus: StyleBoxTexture = make_box(Color.TRANSPARENT, ACCENT, true).duplicate()
	focus.set_expand_margin_all(4.0)
	button.add_theme_stylebox_override("focus", focus)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, TEXT)
	return button


## Рамка со срезанными углами: сверху на неё падает свет, внутри тень.
static func make_box(color: Color, frame: Color, jewels: bool = false) -> StyleBoxTexture:
	var key: String = "%s %s %s" % [color, frame, jewels]
	if _boxes.has(key):
		return _boxes[key]
	var picture: Image = Image.create_empty(PICTURE, PICTURE, false, Image.FORMAT_RGBA8)
	var last: int = PICTURE - 1
	for y: int in PICTURE:
		for x: int in PICTURE:
			var side: int = mini(mini(x, last - x), mini(y, last - y))
			var corner: int = mini(x, last - x) + mini(y, last - y)
			var light: float = 1.0 - float(y) / last
			var dot: Color = Color.TRANSPARENT
			if corner < 3:
				pass
			elif side == 0 or corner == 3:
				dot = Color(0.02, 0.018, 0.04, 0.9 if color.a > 0.0 else 0.0)
			elif side == 1 or corner == 4:
				dot = frame.lightened(0.22 * light).darkened(0.3 * (1.0 - light))
			elif color.a > 0.0:
				dot = color.lightened(0.07 * light).darkened(0.3 * (1.0 - light))
				if side == 2 or corner == 5:
					dot = dot.darkened(0.35)
			if jewels and corner >= 5 and corner <= 7 and absi(mini(x, last - x) - mini(y, last - y)) <= 1:
				dot = frame.lightened(0.35)
			picture.set_pixel(x, y, dot)
	picture.resize(PICTURE * DOT, PICTURE * DOT, Image.INTERPOLATE_NEAREST)
	var box: StyleBoxTexture = StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(picture)
	box.set_texture_margin_all(MARGIN * DOT)
	box.set_content_margin_all(10.0)
	_boxes[key] = box
	return box
