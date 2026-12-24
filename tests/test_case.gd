extends RefCounted
## Основа для файла с тестами. Каждая функция test_* запускается отдельно,
## на новом экземпляре. Функция должна сделать хотя бы одну проверку.

## Дерево сцен: нужно, чтобы добавлять узлы и ждать кадры.
var tree: SceneTree
var checks: int = 0
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


## Тип тоже должен совпадать: 1 и 1.0 считаются разными.
func check_equal(actual: Variant, expected: Variant, message: String) -> void:
	var same: bool = typeof(actual) == typeof(expected) and actual == expected
	check(same, "%s: ждали %s, получили %s" % [message, var_to_str(expected), var_to_str(actual)])


## Для дробных чисел: они редко совпадают точно.
func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	var near: bool = absf(actual - expected) <= tolerance
	check(near, "%s: ждали %s ± %s, получили %s" % [message, expected, tolerance, actual])
