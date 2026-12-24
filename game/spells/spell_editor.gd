extends CanvasLayer
## Экран сборки заклинаний. Пока он открыт, игра стоит на паузе.
## В каждом столбце выбирается одна руна, поэтому составить бессмыслицу нельзя.
## Столбцы строятся из книги рун: новая руна появится здесь сама.

signal opened
signal slot_chosen(slot: int)
signal spells_changed

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const QUESTIONS: Dictionary[Rune.Kind, String] = {
	Rune.Kind.SOURCE: "Откуда берём?", Rune.Kind.ESSENCE: "Что берём?",
	Rune.Kind.FORM: "Как бьём?", Rune.Kind.CHANGE: "Что особенного?",
}
const NO_CHANGE_TITLE: String = "Ничего"
const NO_CHANGE_DESCRIPTION: String = "Обычное заклинание."
const CARD_SIZE: Vector2 = Vector2(275.0, 128.0)
const SLOT_SIZE: Vector2 = Vector2(374.0, 50.0)
const TEXT: Color = Color(0.93, 0.94, 0.97)
const FAINT: Color = Color(0.68, 0.71, 0.79)
const PANEL: Color = Color(0.13, 0.145, 0.19)
const PANEL_HOVER: Color = Color(0.18, 0.2, 0.26)
const CHOSEN: Color = Color(0.27, 0.23, 0.14)
const ACCENT: Color = Color(1.0, 0.8, 0.35)

var _spells: Array[Spell] = []
var _settings: PlayerSettings
var _slot: int = 0
var _slot_buttons: Array[Button] = []
## Руна каждой кнопки. У кнопки «Ничего» руны нет.
var _rune_buttons: Dictionary[Button, Rune] = {}
var _sentence: Label
var _price: Label


func setup(spells: Array[Spell], book: RuneBook, settings: PlayerSettings) -> void:
	_spells = spells
	_settings = settings
	_build(book)
	hide()


func open(slot: int) -> void:
	_slot = slot
	show()
	get_tree().paused = true
	opened.emit()
	_refresh()
	# С геймпада и клавиатуры сразу есть откуда двигаться.
	_slot_buttons[_slot].grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false


## Кнопку открытия слушаем здесь же: иначе одно нажатие закрыло бы экран и тут же открыло снова.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("spell_editor"):
		if visible:
			close()
		else:
			open(_slot)
	elif not visible:
		return
	elif event.is_action_pressed("ui_cancel"):
		close()
	elif event.is_action_pressed("spell_previous"):
		_choose_slot(posmod(_slot - 1, _spells.size()))
	elif event.is_action_pressed("spell_next"):
		_choose_slot((_slot + 1) % _spells.size())
	else:
		var slot: int = slot_of(event, _spells.size())
		if slot < 0:
			return
		_choose_slot(slot)
	get_viewport().set_input_as_handled()


## Номер заклинания, если нажата его цифра, иначе -1.
static func slot_of(event: InputEvent, count: int) -> int:
	for n: int in count:
		if event.is_action_pressed("spell_%d" % (n + 1)):
			return n
	return -1


## Игра сообщает, какое заклинание сейчас в руке.
func remember_slot(slot: int) -> void:
	_slot = slot


func _choose_slot(slot: int) -> void:
	_slot = slot
	slot_chosen.emit(slot)
	_refresh()


func _choose_rune(rune: Rune) -> void:
	if rune == null:
		_spells[_slot].remove_change()
	else:
		_spells[_slot].set_rune(rune)
	spells_changed.emit()
	_refresh()


func _refresh() -> void:
	var spell: Spell = _spells[_slot]
	for n: int in _slot_buttons.size():
		_slot_buttons[n].text = "%d.  %s" % [n + 1, _spells[n].sentence()]
		_slot_buttons[n].set_pressed_no_signal(n == _slot)
	for button: Button in _rune_buttons:
		var rune: Rune = _rune_buttons[button]
		button.set_pressed_no_signal(
			spell.change() == null if rune == null else rune in spell.runes)
	_sentence.text = spell.sentence()
	_price.text = _describe_price(spell)


func _describe_price(spell: Spell) -> String:
	var from_self: bool = spell.source().origin == Rune.Origin.SELF
	var heat: bool = spell.essence() == Rune.Essence.HEAT
	var share: float = spell.form().cost(spell.essence()) \
		/ (_settings.max_warmth if heat else _settings.max_vigor)
	return "%s %d%% %s." % [
		"Платишь ты:" if from_self else "Платит вода рядом. Если её не хватит, доплатишь ты: до",
		ceili(share * 100.0), "своего тепла" if heat else "своей бодрости"]


# --- Постройка экрана ---

func _build(book: RuneBook) -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.03, 0.035, 0.05, 0.97)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 62 if side in ["left", "right"] else 34)
	add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	margin.add_child(page)

	page.add_child(_make_label("Собери заклинания", 30, TEXT))
	var slots: HBoxContainer = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 16)
	page.add_child(slots)
	for n: int in _spells.size():
		var button: Button = _make_button(SLOT_SIZE)
		button.add_theme_font_size_override("font_size", 15)
		button.clip_text = true
		button.pressed.connect(_choose_slot.bind(n))
		slots.add_child(button)
		_slot_buttons.append(button)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 18)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(columns)
	for kind: Rune.Kind in Spell.ORDER:
		var column: VBoxContainer = VBoxContainer.new()
		column.add_theme_constant_override("separation", 12)
		columns.add_child(column)
		column.add_child(_make_label(QUESTIONS[kind], 20, ACCENT))
		if kind == Rune.Kind.CHANGE:
			column.add_child(_make_card(null, NO_CHANGE_TITLE, NO_CHANGE_DESCRIPTION))
		for rune: Rune in book.of_kind(kind):
			column.add_child(_make_card(rune, rune.title, rune.description))

	_sentence = _make_label("", 26, TEXT)
	page.add_child(_sentence)
	_price = _make_label("", 18, FAINT)
	page.add_child(_price)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	page.add_child(bottom)
	var done: Button = _make_button(Vector2(220.0, 46.0))
	done.toggle_mode = false
	done.text = "В игру"
	done.add_theme_font_size_override("font_size", 20)
	done.pressed.connect(close)
	bottom.add_child(done)
	bottom.add_child(_make_label("Tab или Esc: в игру.   1, 2, 3: какое заклинание собираем", 16, FAINT))


func _make_card(rune: Rune, title: String, description: String) -> Button:
	var card: Button = _make_button(CARD_SIZE)
	card.pressed.connect(_choose_rune.bind(rune))
	_rune_buttons[card] = rune
	var lines: VBoxContainer = VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lines)
	lines.add_child(_make_label(title, 20, TEXT))
	var about: Label = _make_label(description, 14, FAINT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(about)
	return card


func _make_label(text: String, size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Выбранная кнопка отличается и цветом, и толстой рамкой.
func _make_button(size: Vector2) -> Button:
	var button: Button = Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = size
	button.add_theme_stylebox_override("normal", _make_box(PANEL, 0, ACCENT))
	button.add_theme_stylebox_override("hover", _make_box(PANEL_HOVER, 0, ACCENT))
	button.add_theme_stylebox_override("pressed", _make_box(CHOSEN, 3, ACCENT))
	button.add_theme_stylebox_override("hover_pressed", _make_box(CHOSEN, 3, ACCENT))
	var focus: StyleBoxFlat = _make_box(Color.TRANSPARENT, 1, TEXT)
	focus.set_expand_margin_all(4.0)
	button.add_theme_stylebox_override("focus", focus)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, TEXT)
	return button


func _make_box(color: Color, border: int, border_color: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_border_width_all(border)
	box.border_color = border_color
	box.set_corner_radius_all(6)
	box.set_content_margin_all(10.0)
	return box
