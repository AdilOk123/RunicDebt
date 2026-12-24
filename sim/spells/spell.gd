extends Resource
## Заклинание: руны по порядку.

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const ORDER: Array[Rune.Kind] = [Rune.Kind.SOURCE, Rune.Kind.ESSENCE, Rune.Kind.FORM]
const KIND_TITLES: Dictionary[Rune.Kind, String] = {
	Rune.Kind.SOURCE: "источник", Rune.Kind.ESSENCE: "сущность", Rune.Kind.FORM: "форма",
}

@export var runes: Array[Rune]


## Пустая строка, если заклинание составлено верно, иначе объяснение для игрока.
func find_mistake() -> String:
	for i: int in ORDER.size():
		if i >= runes.size() or runes[i] == null:
			return "Не хватает руны: %s" % KIND_TITLES[ORDER[i]]
		if runes[i].kind != ORDER[i]:
			return "На месте %d нужна руна: %s" % [i + 1, KIND_TITLES[ORDER[i]]]
	if runes.size() > ORDER.size():
		return "Слишком много рун"
	return ""


func source() -> Rune:
	return runes[0]


func form() -> Rune:
	return runes[2]
