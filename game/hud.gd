extends CanvasLayer
## Запасы мага, три заклинания под рукой и сообщение о смерти.

const Session: GDScript = preload("res://sim/session.gd")
const Rune: GDScript = preload("res://sim/spells/rune.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const WARM: Color = Color(1.0, 0.62, 0.2)
const FROZEN: Color = Color(0.5, 0.85, 1.0)
const LIVELY: Color = Color(0.45, 0.95, 0.55)
const TIRED: Color = Color(0.55, 0.58, 0.68)
const CHOSEN: Color = Color(1.0, 0.95, 0.8)
const NOT_CHOSEN: Color = Color(0.6, 0.63, 0.7)

@onready var _warmth: ColorRect = $Warmth
@onready var _vigor: ColorRect = $Vigor
@onready var _stunned: Label = $Stunned
@onready var _spells: VBoxContainer = $Spells
@onready var _death: Label = $Death

var _time: float = 0.0


func show_session(session: Session, delta: float) -> void:
	_time += delta
	var heat_loss: float = 0.0
	var motion_loss: float = 0.0
	if session.plan != null:
		if session.plan.essence == Rune.Essence.HEAT:
			heat_loss = float(session.plan.from_mage) / session.mage.max_warmth
		else:
			motion_loss = float(session.plan.from_mage) / session.mage.max_vigor
	_show_bar(_warmth, session.mage.share(), heat_loss, FROZEN, WARM)
	_show_bar(_vigor, session.mage.vigor_share(), motion_loss, TIRED, LIVELY)
	_stunned.visible = session.mage.stunned and not session.mage.dead
	_death.visible = session.mage.dead


func show_spells(spells: Array[Spell], chosen: int) -> void:
	while _spells.get_child_count() < spells.size():
		var line: Label = Label.new()
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_theme_font_size_override("font_size", 17)
		line.add_theme_constant_override("outline_size", 6)
		line.add_theme_color_override("font_outline_color", Color(0.07, 0.08, 0.11))
		_spells.add_child(line)
	for n: int in spells.size():
		var line: Label = _spells.get_child(n)
		# Выбранное отличается не только цветом, но и скобками.
		line.text = ("%s   [ %d ]" if n == chosen else "%s     %d  ") % [spells[n].sentence(), n + 1]
		line.modulate = CHOSEN if n == chosen else NOT_CHOSEN


func _show_bar(bar: ColorRect, share: float, loss: float, low: Color, high: Color) -> void:
	var full: float = bar.size.x
	var fill: ColorRect = bar.get_node("Fill")
	var debt: ColorRect = bar.get_node("Debt")
	share = clampf(share, 0.0, 1.0)
	fill.size.x = full * share
	fill.color = low.lerp(high, smoothstep(0.1, 0.5, share))
	# Красным мигает та часть, которую маг сейчас потеряет.
	loss = minf(share, loss)
	debt.visible = loss > 0.0
	debt.position.x = full * (share - loss)
	debt.size.x = full * loss
	debt.modulate.a = 0.6 + 0.4 * sin(_time * 9.0)
