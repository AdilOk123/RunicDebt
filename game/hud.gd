extends CanvasLayer
## Полоска тепла мага и сообщение о смерти.

const Session: GDScript = preload("res://sim/session.gd")
const WARM: Color = Color(1.0, 0.62, 0.2)
const FROZEN: Color = Color(0.5, 0.85, 1.0)

@onready var _fill: ColorRect = $Warmth/Fill
@onready var _debt: ColorRect = $Warmth/Debt
@onready var _warmth: ColorRect = $Warmth
@onready var _death: Label = $Death

var _time: float = 0.0


func show_session(session: Session, delta: float) -> void:
	_time += delta
	var full: float = _warmth.size.x
	var share: float = maxf(0.0, session.mage.share())
	_fill.size.x = full * share
	_fill.color = FROZEN.lerp(WARM, smoothstep(0.1, 0.5, share))
	# Красным мигает та часть, которую маг сейчас потеряет.
	_debt.visible = session.plan != null and session.plan.from_mage > 0
	if _debt.visible:
		var loss: float = minf(share, float(session.plan.from_mage) / session.mage.max_warmth)
		_debt.position.x = full * (share - loss)
		_debt.size.x = full * loss
		_debt.modulate.a = 0.6 + 0.4 * sin(_time * 9.0)
	_death.visible = session.mage.dead
