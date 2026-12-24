extends CanvasLayer
## Экран сборки заклинаний. Пока он открыт, игра стоит на паузе.
## В каждом столбце выбирается одна руна, поэтому составить бессмыслицу нельзя.
## Столбцы строятся из книги рун: новая руна появится здесь сама.

signal opened
signal slot_chosen(slot: int)
signal spells_changed
## Нужен звук: название и высота.
signal sounded(title: StringName, pitch: float)

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const RuneBook: GDScript = preload("res://sim/spells/rune_book.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const Parts: GDScript = preload("res://game/ui/parts.gd")
const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const PlayerSettings: GDScript = preload("res://sim/player_settings.gd")
const QUESTIONS: Dictionary[Rune.Kind, String] = {
	Rune.Kind.SOURCE: "Откуда берём?", Rune.Kind.ESSENCE: "Что берём?",
	Rune.Kind.FORM: "Как бьём?", Rune.Kind.CHANGE: "Что особенного?",
}
const PAYERS: Dictionary[Rune.Origin, String] = {
	Rune.Origin.SELF: "Платишь ты:",
	Rune.Origin.WATER: "Платит вода рядом. Если её не хватит, доплатишь ты: до",
	Rune.Origin.ENEMY: "Платит ближний враг. Если рядом никого, доплатишь ты: до",
}
const NO_CHANGE_TITLE: String = "Ничего"
const NO_CHANGE_DESCRIPTION: String = "Обычное заклинание."
const CARD_SIZE: Vector2 = Vector2(275.0, 112.0)
const SLOT_SIZE: Vector2 = Vector2(374.0, 58.0)
const TEXT: Color = Parts.TEXT
const FAINT: Color = Parts.FAINT
const ACCENT: Color = Parts.ACCENT
const SMALL_ICON: float = 22.0
const CARD_ICON: float = 44.0
const BIG_ICON: float = 55.0

var _spells: Array[Spell] = []
var _settings: PlayerSettings
var _slot: int = 0
var _slot_buttons: Array[Button] = []
## Руна каждой кнопки. У кнопки «Ничего» руны нет.
var _rune_buttons: Dictionary[Button, Rune] = {}
## Значки рун в кнопках заклинаний и большая фраза внизу.
var _slot_icons: Array[HBoxContainer] = []
var _phrase: HBoxContainer
var _sentence: Label
var _price: Label


func setup(spells: Array[Spell], book: RuneBook, settings: PlayerSettings) -> void:
	_spells = spells
	_settings = settings
	_build(book)
	hide()


func open(slot: int) -> void:
	_slot = slot
	sounded.emit(&"open", 1.0)
	show()
	get_tree().paused = true
	opened.emit()
	_refresh()
	# С геймпада и клавиатуры сразу есть откуда двигаться.
	_slot_buttons[_slot].grab_focus()


func close() -> void:
	sounded.emit(&"close", 1.0)
	hide()
	get_tree().paused = false


## Кнопку открытия слушаем здесь же: иначе одно нажатие закрыло бы экран и тут же открыло снова.
func _input(event: InputEvent) -> void:
	if get_tree().paused and not visible:
		# Сейчас открыто меню паузы.
		return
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
	sounded.emit(&"switch", 1.0 + slot * 0.12)
	slot_chosen.emit(slot)
	_refresh()


func _choose_rune(rune: Rune) -> void:
	if rune == null:
		_spells[_slot].remove_change()
	else:
		_spells[_slot].set_rune(rune)
	# Каждый столбец звучит чуть выше прошлого: собранная фраза похожа на мелодию.
	var place: int = Spell.REQUIRED if rune == null else Spell.ORDER.find(rune.kind)
	sounded.emit(&"pick", pow(2.0, [0, 4, 7, 12][place] / 12.0))
	spells_changed.emit()
	_refresh()


func _refresh() -> void:
	var spell: Spell = _spells[_slot]
	for n: int in _slot_buttons.size():
		_fill_icons(_slot_icons[n], _spells[n], SMALL_ICON)
		_slot_buttons[n].set_pressed_no_signal(n == _slot)
	for button: Button in _rune_buttons:
		var rune: Rune = _rune_buttons[button]
		button.set_pressed_no_signal(
			spell.change() == null if rune == null else rune in spell.runes)
	_fill_icons(_phrase, spell, BIG_ICON)
	_sentence.text = spell.sentence()
	_price.text = _describe_price(spell)


## Руны заклинания по порядку, между ними стрелки.
func _fill_icons(row: HBoxContainer, spell: Spell, size: float) -> void:
	for old: Node in row.get_children():
		row.remove_child(old)
		old.queue_free()
	for rune: Rune in spell.runes:
		if row.get_child_count() > 0:
			var arrow: Label = Parts.make_label("→", int(size * 0.62), FAINT)
			arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(arrow)
		row.add_child(_make_icon(rune, size))


func _describe_price(spell: Spell) -> String:
	var heat: bool = spell.essence() == Rune.Essence.HEAT
	var share: float = spell.form().cost(spell.essence()) \
		/ (_settings.max_warmth if heat else _settings.max_vigor)
	return "%s %d%% %s." % [
		PAYERS[spell.source().origin],
		ceili(share * 100.0), "своего тепла" if heat else "своей бодрости"]


# --- Постройка экрана ---

func _build(book: RuneBook) -> void:
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.035, 0.03, 0.06, 0.9)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 62 if side in ["left", "right"] else 22)
	add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	page.add_child(Parts.make_title("Собери заклинания", 32, TEXT))
	var slots: HBoxContainer = HBoxContainer.new()
	slots.add_theme_constant_override("separation", 16)
	page.add_child(slots)
	for n: int in _spells.size():
		var button: Button = Parts.make_button(SLOT_SIZE)
		button.pressed.connect(_choose_slot.bind(n))
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(line)
		line.add_child(Parts.make_label("%d " % (n + 1), 22, ACCENT))
		var icons: HBoxContainer = HBoxContainer.new()
		icons.add_theme_constant_override("separation", 7)
		icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(icons)
		_slot_icons.append(icons)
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
		column.add_child(Parts.make_title(QUESTIONS[kind], 21, ACCENT))
		if kind == Rune.Kind.CHANGE:
			column.add_child(_make_card(null, NO_CHANGE_TITLE, NO_CHANGE_DESCRIPTION))
		for rune: Rune in book.of_kind(kind):
			column.add_child(_make_card(rune, rune.title, rune.description))

	var result: HBoxContainer = HBoxContainer.new()
	result.add_theme_constant_override("separation", 34)
	page.add_child(result)
	_phrase = HBoxContainer.new()
	_phrase.custom_minimum_size = Vector2(0.0, BIG_ICON + 6.0)
	_phrase.add_theme_constant_override("separation", 14)
	result.add_child(_phrase)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	result.add_child(words)
	_sentence = Parts.make_title("", 23, TEXT)
	words.add_child(_sentence)
	_price = Parts.make_label("", 16, FAINT)
	words.add_child(_price)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	page.add_child(bottom)
	var done: Button = Parts.make_button(Vector2(220.0, 46.0))
	done.toggle_mode = false
	done.text = "В игру"
	done.add_theme_font_override("font", Parts.title_font())
	done.add_theme_font_size_override("font_size", 20)
	done.pressed.connect(close)
	bottom.add_child(done)
	bottom.add_child(Parts.make_label("Tab или Esc: в игру.   1, 2, 3: какое заклинание собираем.   M: звук", 16, FAINT))


func _make_card(rune: Rune, title: String, description: String) -> Button:
	var card: Button = Parts.make_button(CARD_SIZE)
	card.pressed.connect(_choose_rune.bind(rune))
	_rune_buttons[card] = rune
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	if rune != null:
		row.add_child(_make_icon(rune, CARD_ICON))
	var lines: VBoxContainer = VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	lines.add_child(Parts.make_title(title, 20, TEXT if rune == null else RuneIcons.color(rune)))
	var about: Label = Parts.make_label(description, 13, FAINT)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(about)
	return card


func _make_icon(rune: Rune, size: float) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = RuneIcons.icon(rune)
	icon.modulate = RuneIcons.color(rune)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon
