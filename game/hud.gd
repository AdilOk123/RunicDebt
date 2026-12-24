extends CanvasLayer
## Запасы мага, три заклинания под рукой, подсказки и сообщение о смерти.
## Подсказка исчезает, как только игрок сделал то, о чём она говорит.

const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const Enemy: GDScript = preload("res://sim/enemies/enemy.gd")
const RuneIcons: GDScript = preload("res://game/ui/rune_icons.gd")
const Parts: GDScript = preload("res://game/ui/parts.gd")
const WARM: Color = Color(1.0, 0.58, 0.18)
const FROZEN: Color = Color(0.45, 0.8, 1.0)
const LIVELY: Color = Color(0.4, 0.88, 0.5)
const TIRED: Color = Color(0.55, 0.58, 0.68)
const DEBT: Color = Color(1.0, 0.24, 0.26)
const GOLD: Color = Color(1.0, 0.8, 0.38)
const HOT_TITLE: Color = Color(1.0, 0.62, 0.5)
const TEXT: Color = Color(0.95, 0.93, 0.9)
const FAINT: Color = Color(0.7, 0.69, 0.78)
const BAR: Vector2 = Vector2(210.0, 16.0)
const SLOT: Vector2 = Vector2(140.0, 42.0)
const SLOT_GAP: float = 10.0
const RIGHT_EDGE: float = 1256.0
const HINT_TIME: float = 0.6
## Имя подсказки: кнопки и что они делают.
const HINTS: Dictionary[StringName, Array] = {
	&"run": ["A D", "бежать"],
	&"jump": ["Пробел", "прыгать"],
	&"cast": ["Левая кнопка", "держи: целься, отпусти: бей"],
	&"switch": ["1 2 3", "сменить заклинание"],
	&"editor": ["Tab", "собрать своё"],
}
## Причина смерти: крупно что случилось, мельче почему.
const DEATHS: Dictionary[StringName, Array] = {
	&"cold": ["Ты замёрз", "Магия забрала твоё тепло"],
	&"fire": ["Ты сгорел", "Огонь жжёт всех, даже того, кто его зажёг"],
	&"runner": ["Тебя сбил бегун", "Перед броском он приседает: отойди или перепрыгни"],
	&"shooter": ["Тебя подстрелил стрелок", "Когда линия стала сплошной, уходи с неё"],
}
const HEART: String = "
.##...##.
####.####
#########
#########
.#######.
..#####..
...###...
....#...."
const HEART_STEP: float = 25.0
## Над такими крупными надписями рисуется украшение.
const BIG_TITLE: int = 40
const BANNER_TIME: float = 1.8
const HURT_TIME: float = 0.45
## Игра проступает из темноты после начального экрана.
const CURTAIN_TIME: float = 0.9
const CANCEL_HINT: Array = ["Правая кнопка", "передумать"]

@onready var _board: Control = $Board

var _session: Session
var _spells: Array[Spell] = []
var _chosen: int = 0
var _time: float = 0.0
var _font: Font
## Полоски догоняют настоящее значение: видно, сколько только что потрачено.
var _late_warmth: float = 1.0
var _late_vigor: float = 1.0
## Насколько видна каждая подсказка. Сделанные гаснут.
var _hints: Dictionary[StringName, float] = {}
var _done: Dictionary[StringName, bool] = {}
var _death_time: float = 0.0
var _win_time: float = 0.0
var _heart: ImageTexture
var _wave: int = 0
var _banner_left: float = 0.0
var _hurt_left: float = 0.0
var _last_health: int = 0
var _curtain: float = 1.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var white: Dictionary[String, Color] = {"#": Color.WHITE}
	_heart = RuneIcons.draw_letters(HEART, white)
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_board.draw.connect(_draw_board)
	for hint: StringName in HINTS:
		_hints[hint] = 1.0


func show_session(session: Session, delta: float) -> void:
	_session = session
	_time += delta
	_curtain = move_toward(_curtain, 0.0, minf(delta, 0.05) / CURTAIN_TIME)
	_late_warmth = _follow(_late_warmth, session.mage.share(), delta)
	_late_vigor = _follow(_late_vigor, session.mage.vigor_share(), delta)
	_death_time = _death_time + delta if session.mage.dead else 0.0
	_win_time = _win_time + delta if session.won else 0.0
	_banner_left = maxf(0.0, _banner_left - delta)
	_hurt_left = maxf(0.0, _hurt_left - delta)
	if session.wave_number() != _wave:
		_wave = session.wave_number()
		_banner_left = BANNER_TIME if _wave > 0 else 0.0
	if session.mage.health < _last_health:
		_hurt_left = HURT_TIME
	_last_health = session.mage.health
	for hint: StringName in _done:
		_hints[hint] = move_toward(_hints[hint], 0.0, delta / HINT_TIME)
	_board.queue_redraw()


func show_spells(spells: Array[Spell], chosen: int) -> void:
	_spells = spells
	_chosen = chosen
	_board.queue_redraw()


## Игрок сделал то, о чём говорит подсказка.
func learn(hint: StringName) -> void:
	_done[hint] = true


func _follow(late: float, real: float, delta: float) -> float:
	return maxf(real, late - delta * 0.7)


func _draw_board() -> void:
	if _session == null:
		return
	_draw_hurt()
	if _session.mage.dead:
		_draw_death()
	elif _session.won:
		_draw_victory()
	else:
		_draw_wave()
	var heat_loss: float = 0.0
	var motion_loss: float = 0.0
	if _session.plan != null:
		if _session.plan.essence == Rune.Essence.HEAT:
			heat_loss = float(_session.plan.from_mage) / _session.mage.max_warmth
		else:
			motion_loss = float(_session.plan.from_mage) / _session.mage.max_vigor
	_board.draw_style_box(Parts.make_box(Parts.PANEL, Parts.FRAME), Rect2(20.0, 18.0, 330.0, 100.0))
	_draw_hearts()
	_draw_bar(60.0, "Тепло", _session.mage.share(), _late_warmth, heat_loss, FROZEN, WARM)
	_draw_bar(86.0, "Бодрость", _session.mage.vigor_share(), _late_vigor, motion_loss, TIRED, LIVELY)
	if _session.mage.stunned and not _session.mage.dead:
		_write(Vector2(360.0, 100.0), "Ты оцепенел. Земля вернёт силы", 17, DEBT.lightened(0.3))
	_draw_slots()
	if not _session.mage.dead and not _session.won:
		_draw_hints()
	if _curtain > 0.0:
		_board.draw_rect(Rect2(-20.0, -20.0, 1320.0, 760.0), Color(0.0, 0.0, 0.0, smoothstep(0.0, 1.0, _curtain)))


func _draw_bar(
	y: float, title: String, share: float, late: float, loss: float, low: Color, high: Color
) -> void:
	_write(Vector2(36.0, y + 14.0), title, 15, FAINT)
	var corner: Vector2 = Vector2(122.0, y)
	share = clampf(share, 0.0, 1.0)
	loss = minf(share, loss)
	_board.draw_rect(Rect2(corner - Vector2.ONE * 2.0, BAR + Vector2.ONE * 4.0), Color(0, 0, 0, 0.9))
	_board.draw_rect(Rect2(corner, BAR), Color(0.17, 0.16, 0.22))
	_board.draw_rect(Rect2(corner, Vector2(BAR.x * clampf(late, 0.0, 1.0), BAR.y)),
		Color(1.0, 0.95, 0.85, 0.75))
	var color: Color = low.lerp(high, smoothstep(0.1, 0.5, share))
	_board.draw_rect(Rect2(corner, Vector2(BAR.x * share, BAR.y)), color)
	_board.draw_rect(Rect2(corner, Vector2(BAR.x * share, 4.0)), color.lightened(0.4))
	_board.draw_rect(Rect2(corner + Vector2(0.0, BAR.y - 4.0), Vector2(BAR.x * share, 4.0)),
		color.darkened(0.25))
	# Красным мигает та часть, которую маг сейчас потеряет.
	if loss > 0.0:
		_board.draw_rect(Rect2(corner + Vector2(BAR.x * (share - loss), 0.0),
			Vector2(BAR.x * loss, BAR.y)), Color(DEBT, 0.7 + 0.3 * sin(_time * 9.0)))
	for n: int in range(1, 10):
		_board.draw_rect(Rect2(corner + Vector2(BAR.x * n / 10.0 - 1.0, 0.0), Vector2(2.0, BAR.y)),
			Color(0, 0, 0, 0.28))


func _draw_slots() -> void:
	var left: float = RIGHT_EDGE - _spells.size() * (SLOT.x + SLOT_GAP) + SLOT_GAP
	for n: int in _spells.size():
		var chosen: bool = n == _chosen
		var corner: Vector2 = Vector2(left + n * (SLOT.x + SLOT_GAP), 22.0)
		_board.draw_style_box(Parts.make_box(Parts.CHOSEN, GOLD, true) if chosen
			else Parts.make_box(Parts.PANEL, Parts.FRAME), Rect2(corner, SLOT))
		_write(corner + Vector2(9.0, 27.0), str(n + 1), 17, GOLD if chosen else FAINT)
		for place: int in _spells[n].runes.size():
			var rune: Rune = _spells[n].runes[place]
			_board.draw_texture_rect(RuneIcons.icon(rune),
				Rect2(corner + Vector2(26.0 + place * 27.0, 10.0), Vector2(22.0, 22.0)), false,
				Color(RuneIcons.color(rune), 1.0 if chosen else 0.5))
	if _chosen < _spells.size():
		var sentence: String = _spells[_chosen].sentence()
		_write(Vector2(RIGHT_EDGE - _width(sentence, 15), 84.0), sentence, 15, TEXT)


func _draw_hints() -> void:
	var shown: Array[Array] = []
	var strengths: PackedFloat32Array = []
	if _session.plan != null:
		shown.append(CANCEL_HINT)
		strengths.append(1.0)
	else:
		for hint: StringName in HINTS:
			if _hints[hint] > 0.0:
				shown.append(HINTS[hint])
				strengths.append(_hints[hint])
	var total: float = 0.0
	for hint: Array in shown:
		total += _width(hint[0], 14) + _width(hint[1], 14) + 44.0
	var x: float = 640.0 - total * 0.5
	for n: int in shown.size():
		var keys: String = shown[n][0]
		var what: String = shown[n][1]
		var key_width: float = _width(keys, 14) + 16.0
		_board.draw_rect(Rect2(x - 6.0, 682.0, key_width + _width(what, 14) + 22.0, 30.0),
			Color(0.04, 0.035, 0.07, 0.8 * strengths[n]))
		_board.draw_rect(Rect2(x, 686.0, key_width, 22.0), Color(0.86, 0.84, 0.9, strengths[n]))
		_board.draw_rect(Rect2(x, 705.0, key_width, 3.0), Color(0.55, 0.53, 0.62, strengths[n]))
		_board.draw_string(_font, Vector2(x + 8.0, 701.0), keys, HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			Color(0.1, 0.09, 0.14, strengths[n]))
		_write(Vector2(x + key_width + 8.0, 702.0), what, 14, Color(TEXT, strengths[n]))
		x += key_width + _width(what, 14) + 28.0


## Мир темнеет, надпись проступает следом.
func _draw_death() -> void:
	var cold: float = smoothstep(0.0, 1.2, _death_time)
	_board.draw_rect(Rect2(-20.0, -20.0, 1320.0, 760.0), Color(0.05, 0.12, 0.24, 0.72 * cold))
	var text: float = smoothstep(0.3, 1.0, _death_time)
	var frozen: bool = _session.mage.killed_by == &"cold"
	var reason: Array = DEATHS.get(_session.mage.killed_by, ["Ты погиб", ""])
	_write_page([[reason[0], 54, 330.0, Color(FROZEN.lightened(0.5) if frozen else HOT_TITLE, text)],
		[reason[1], 22, 372.0, Color(TEXT, text)],
		["Волна %d из %d" % [_session.wave_number(), _session.wave_count], 18, 408.0, Color(GOLD, text)],
		["R или прыжок: начать заново", 18, 446.0, Color(FAINT, text)]])


func _draw_victory() -> void:
	var text: float = smoothstep(0.4, 1.4, _win_time)
	_board.draw_rect(Rect2(-20.0, 262.0, 1320.0, 206.0), Color(0.05, 0.04, 0.08, 0.72 * text))
	_write_page([["Комната твоя", 54, 330.0, Color(GOLD, text)],
		["Все волны отбиты", 22, 372.0, Color(TEXT, text)],
		["R: сыграть ещё раз", 18, 430.0, Color(FAINT, text)]])


## Строки по центру: текст, размер, высота, цвет.
func _write_page(lines: Array[Array]) -> void:
	for line: Array in lines:
		_write_title(line[2], line[0], line[1], line[3])
		if line[1] >= BIG_TITLE:
			_draw_ornament(line[2] - line[1] * 1.05, line[3])


## Счётчик сверху, а в начале волны ещё и крупная надпись.
func _draw_wave() -> void:
	if _session.wave_count == 0 or _wave == 0:
		return
	var text: String = "Волна %d из %d" % [_wave, _session.wave_count]
	_write(Vector2(640.0 - _width(text, 18) * 0.5, 44.0), text, 18, TEXT)
	var count: int = _session.enemies.size()
	for n: int in count:
		_board.draw_rect(Rect2(640.0 - count * 9.0 + n * 18.0 + 4.0, 54.0, 10.0, 10.0),
			RuneIcons.ENEMY)
	if _banner_left > 0.0:
		var strength: float = minf(1.0, _banner_left / 0.5) * minf(1.0, (BANNER_TIME - _banner_left) / 0.2)
		_write_title(190.0, "Волна %d" % _wave, 50, Color(GOLD, strength))
		_draw_ornament(212.0, Color(GOLD, strength))


func _draw_hearts() -> void:
	_write(Vector2(36.0, 48.0), "Здоровье", 15, FAINT)
	var health: int = _session.mage.health
	for n: int in _session.mage.max_health():
		var place: Vector2 = Vector2(122.0 + n * HEART_STEP, 33.0)
		# Последнее сердце бьётся.
		if health == 1 and n == 0:
			place.y -= 2.0 * absf(sin(_time * 6.0))
		_board.draw_texture_rect(_heart, Rect2(place + Vector2(0.0, 2.0), Vector2(18.0, 16.0)), false,
			Color(0, 0, 0, 0.8))
		_board.draw_texture_rect(_heart, Rect2(place, Vector2(18.0, 16.0)), false,
			DEBT if n < health else Color(0.24, 0.22, 0.3))


## Ранили: края экрана вспыхивают красным.
func _draw_hurt() -> void:
	if _hurt_left <= 0.0:
		return
	for n: int in 6:
		_board.draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0).grow(-n * 9.0),
			Color(DEBT, 0.5 * _hurt_left / HURT_TIME * (1.0 - n / 6.0)), false, 10.0)


## Крупная надпись по центру шрифтом с засечками.
func _write_title(y: float, text: String, size: int, color: Color) -> void:
	var font: Font = Parts.title_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var place: Vector2 = Vector2(roundf(640.0 - width * 0.5), y)
	_board.draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8,
		Color(0.03, 0.025, 0.06, color.a))
	_board.draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Две гаснущие к краям черты и ромб между ними.
func _draw_ornament(y: float, color: Color) -> void:
	for n: int in 5:
		var half: float = 4.0 - absf(n - 2.0) * 2.0
		_board.draw_rect(Rect2(640.0 - half - 1.0, y + (n - 2) * 2.0, half * 2.0 + 2.0, 2.0), color)
	for n: int in 14:
		for side: float in [-1.0, 1.0]:
			var x: float = 640.0 + side * (18.0 + n * 10.0)
			_board.draw_rect(Rect2(minf(x, x + side * 10.0), y, 10.0, 2.0),
				Color(color, color.a * (1.0 - n / 14.0)))


func _write(place: Vector2, text: String, size: int, color: Color) -> void:
	_board.draw_string_outline(_font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5,
		Color(0.04, 0.035, 0.07, color.a))
	_board.draw_string(_font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _width(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
