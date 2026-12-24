extends RefCounted
## Надписи и кнопки в стиле игры, общие для экрана сборки и меню паузы.

const TEXT: Color = Color(0.95, 0.93, 0.9)
const FAINT: Color = Color(0.72, 0.7, 0.79)
const PANEL: Color = Color(0.11, 0.1, 0.16)
const PANEL_HOVER: Color = Color(0.17, 0.155, 0.24)
const FRAME: Color = Color(0.27, 0.25, 0.37)
const CHOSEN: Color = Color(0.25, 0.19, 0.13)
const ACCENT: Color = Color(1.0, 0.8, 0.38)


static func make_label(text: String, size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Выбранная кнопка отличается и цветом, и толстой рамкой.
static func make_button(size: Vector2) -> Button:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = size
	button.add_theme_stylebox_override("normal", make_box(PANEL, 2, FRAME))
	button.add_theme_stylebox_override("hover", make_box(PANEL_HOVER, 2, FAINT))
	button.add_theme_stylebox_override("pressed", make_box(CHOSEN, 3, ACCENT))
	button.add_theme_stylebox_override("hover_pressed", make_box(CHOSEN, 3, ACCENT))
	var focus: StyleBoxFlat = make_box(Color.TRANSPARENT, 1, TEXT)
	focus.set_expand_margin_all(4.0)
	button.add_theme_stylebox_override("focus", focus)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, TEXT)
	return button


static func make_box(color: Color, border: int, border_color: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_border_width_all(border)
	box.border_color = border_color
	box.set_corner_radius_all(5)
	box.corner_detail = 1
	box.set_content_margin_all(10.0)
	return box
