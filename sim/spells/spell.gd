extends Resource
## Заклинание: руны по порядку. Последняя, изменение, необязательна.

const Rune: GDScript = preload("res://sim/spells/rune.gd")
const ORDER: Array[Rune.Kind] = [
	Rune.Kind.SOURCE, Rune.Kind.ESSENCE, Rune.Kind.FORM, Rune.Kind.CHANGE]
const REQUIRED: int = 3
const KIND_TITLES: Dictionary[Rune.Kind, String] = {
	Rune.Kind.SOURCE: "источник", Rune.Kind.ESSENCE: "сущность",
	Rune.Kind.FORM: "форма", Rune.Kind.CHANGE: "изменение",
}

@export var runes: Array[Rune]


## Пустая строка, если заклинание составлено верно, иначе объяснение для игрока.
func find_mistake() -> String:
	if runes.size() > ORDER.size():
		return "Слишком много рун"
	for i: int in maxi(REQUIRED, runes.size()):
		if i >= runes.size() or runes[i] == null:
			return "Не хватает руны: %s" % KIND_TITLES[ORDER[i]]
		if runes[i].kind != ORDER[i]:
			return "На месте %d нужна руна: %s" % [i + 1, KIND_TITLES[ORDER[i]]]
	return ""


## Отдельная копия: руны в ней можно менять, не трогая исходное заклинание.
func copy() -> Resource:
	var twin: Resource = new()
	twin.runes = runes.duplicate()
	return twin


func source() -> Rune:
	return runes[0]


func essence() -> Rune.Essence:
	return runes[1].essence


func form() -> Rune:
	return runes[2]


## Руна изменения или null.
func change() -> Rune:
	return runes[REQUIRED] if runes.size() > REQUIRED else null


func bounces() -> int:
	return runes[3].bounces if runes.size() > REQUIRED else 0


## Ставит руну на её место в предложении.
func set_rune(rune: Rune) -> void:
	var place: int = ORDER.find(rune.kind)
	if place < runes.size():
		runes[place] = rune
	else:
		runes.append(rune)


func remove_change() -> void:
	runes.resize(mini(runes.size(), REQUIRED))


## «Вода рядом → тепло → снаряд»
func sentence() -> String:
	var titles: PackedStringArray = []
	for rune: Rune in runes:
		titles.append(rune.title if titles.is_empty() else rune.title.to_lower())
	return " → ".join(titles)
