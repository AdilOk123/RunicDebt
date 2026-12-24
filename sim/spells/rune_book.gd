extends Resource
## Все руны, которые есть у игрока.

const Rune: GDScript = preload("res://sim/spells/rune.gd")

@export var runes: Array[Rune]


func of_kind(kind: Rune.Kind) -> Array[Rune]:
	return runes.filter(func(rune: Rune) -> bool: return rune.kind == kind)
