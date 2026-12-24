extends RefCounted
## Сцены заставки: сколько длятся, что написано и что происходит.
## Меняется здесь, код трогать не нужно.
##
## Числа в квадратных скобках: было, стало. Ещё два, если есть: с какой и по какую
## долю сцены меняется. Чего в сцене нет, то остаётся как в ORDINARY.
## camera_x, camera_y, zoom: куда смотрим. life: сколько жизни в солнце.
## drain: потоки тепла к башням. cut: сцена начинается из темноты.

const ORDINARY: Dictionary[StringName, float] = {
	&"camera_x": 320.0, &"camera_y": 180.0, &"zoom": 1.0,
	&"life": 1.0, &"sun_down": 0.0, &"drain": 0.0, &"frost": 0.0, &"snow": 0.0,
	&"mage_x": -40.0, &"lamp": 0.0, &"eyes": 0.0,
}
const SHOTS: Array[Dictionary] = [
	{
		"seconds": 6.5, "cut": true,
		"text": "Когда-то солнце грело всех.",
		"camera_x": [275.0, 345.0], "camera_y": [172.0, 180.0], "zoom": [1.22, 1.08],
		"sun_down": [105.0, 0.0, 0.0, 0.85],
	},
	{
		"seconds": 7.5, "cut": true,
		"text": "Маги научились забирать его тепло. Башни сияли днём и ночью.",
		"camera_x": [385.0, 372.0], "camera_y": [160.0, 168.0], "zoom": [1.75, 1.35],
		"life": [1.0, 0.8], "drain": [0.0, 1.0, 0.1, 0.6], "sound": &"heat_cast",
	},
	{
		"seconds": 6.5, "cut": true,
		"text": "Но магия ничего не создаёт. Она только переносит.",
		"camera_x": [505.0, 530.0], "camera_y": [122.0, 114.0], "zoom": [2.0, 2.5],
		"life": [0.8, 0.22], "drain": [1.0, 1.0],
	},
	{
		"seconds": 8.0, "cut": true,
		"text": "Солнце остыло. Вслед за ним остыл мир.",
		"camera_x": [340.0, 320.0], "zoom": [1.12, 1.0],
		"life": [0.22, 0.0, 0.0, 0.3], "drain": [1.0, 0.0, 0.0, 0.25],
		"frost": [0.0, 1.0, 0.3, 0.85], "snow": [0.0, 0.8, 0.6, 1.0], "sound": &"sun_dies",
	},
	{
		"seconds": 6.0, "cut": true,
		"text": "Из темноты вышли те, кто ищет последнее тепло.",
		"camera_x": [170.0, 200.0], "camera_y": [236.0, 236.0], "zoom": [2.2, 2.4],
		"life": [0.0, 0.0], "frost": [1.0, 1.0], "snow": [0.8, 0.8],
		"eyes": [0.0, 1.0, 0.1, 0.75], "sound": &"growl",
	},
	{
		"seconds": 6.5, "cut": true,
		"text": "Остался один ученик. И один огонёк.",
		"life": [0.0, 0.0], "frost": [1.0, 1.0], "snow": [1.0, 0.9],
		"mage_x": [30.0, 325.0], "lamp": [0.8, 0.8],
	},
	{
		"seconds": 5.5, "cut": false,
		"text": "Долг придётся вернуть.",
		"life": [0.0, 0.0], "frost": [1.0, 1.0], "snow": [0.9, 0.55],
		"mage_x": [325.0, 372.0, 0.0, 0.3], "lamp": [0.8, 1.3, 0.3, 0.8],
	},
]
## Начальный экран: последняя сцена, которая уже не меняется.
const TITLE: Dictionary = {
	"seconds": 1.0, "cut": false, "text": "",
	"life": [0.0, 0.0], "frost": [1.0, 1.0], "snow": [0.55, 0.55],
	"mage_x": [372.0, 372.0], "lamp": [1.1, 1.1],
}
## Глаза в лесу, в точках пейзажа.
const EYES: Array[Vector2] = [
	Vector2(118.0, 252.0), Vector2(203.0, 255.0), Vector2(156.0, 247.0),
	Vector2(243.0, 250.0), Vector2(180.0, 257.0), Vector2(98.0, 256.0), Vector2(225.0, 257.0),
]


## Значение title в сцене shot, когда прошла доля share.
static func value(shot: Dictionary, title: StringName, share: float) -> float:
	if not shot.has(title):
		return ORDINARY[title]
	var change: Array = shot[title]
	var from: float = change[2] if change.size() > 2 else 0.0
	var to: float = change[3] if change.size() > 3 else 1.0
	return lerpf(change[0], change[1], smoothstep(from, to, share))


static func full_length() -> float:
	var seconds: float = 0.0
	for shot: Dictionary in SHOTS:
		seconds += shot["seconds"]
	return seconds
