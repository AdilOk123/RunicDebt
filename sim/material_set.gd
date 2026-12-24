extends Resource
## Все материалы игры. Готовит из описаний быстрые таблицы для симуляции.
## Номер материала равен его месту в списке, 0 всегда воздух.

const MaterialType: GDScript = preload("res://sim/material_type.gd")
## Целых единиц тепла в одном градусе. Целые числа складываются без погрешности.
const DEGREE: int = 64
const NEVER_HOT: int = 1 << 30
const NEVER_COLD: int = -(1 << 30)
const MAX_CONDUCTIVITY: int = 48

@export var types: Array[MaterialType]
## Из этого материала сделаны края любой комнаты.
@export var wall: StringName = &"stone"

var solid: PackedByteArray = []
var motion: PackedByteArray = []
var density: PackedInt32Array = []
var conductivity: PackedInt32Array = []
var stored: PackedInt32Array = []
var hot_into: PackedByteArray = []
var hot_at: PackedInt32Array = []
var cold_into: PackedByteArray = []
var cold_at: PackedInt32Array = []
var fuel: PackedInt32Array = []
var burn_per_step: PackedInt32Array = []
var burned_into: PackedByteArray = []
var start_heat: PackedInt32Array = []
## 1, если с материалом вообще что-то может случиться. Остальные пропускаем.
var active: PackedByteArray = []


func prepare(reaction_steps_per_second: int) -> void:
	if not solid.is_empty():
		return
	for type: MaterialType in types:
		solid.append(1 if type.solid else 0)
		motion.append(type.motion)
		density.append(type.density)
		conductivity.append(type.conductivity)
		stored.append(to_units(type.stored_heat))
		hot_into.append(index_of(type.hot_into) if type.hot_into else 0)
		hot_at.append(to_units(type.hot_at) if type.hot_into else NEVER_HOT)
		cold_into.append(index_of(type.cold_into) if type.cold_into else 0)
		cold_at.append(to_units(type.cold_at) if type.cold_into else NEVER_COLD)
		fuel.append(to_units(type.fuel))
		burn_per_step.append(to_units(type.burn_per_second / reaction_steps_per_second))
		burned_into.append(index_of(type.burned_into) if type.burned_into else 0)
		start_heat.append(to_units(type.start_degrees))
		var changes: bool = type.hot_into or type.cold_into or type.burn_per_second > 0.0
		active.append(1 if changes or type.motion != MaterialType.Motion.STILL else 0)


func index_of(id: StringName) -> int:
	for i: int in types.size():
		if types[i].id == id:
			return i
	push_error("Нет материала «%s»" % id)
	return 0


func index_of_letter(letter: String) -> int:
	for i: int in types.size():
		if types[i].letter == letter:
			return i
	return -1


static func to_units(degrees: float) -> int:
	return roundi(degrees * DEGREE)
