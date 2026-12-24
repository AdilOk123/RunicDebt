extends "res://tests/test_case.gd"
## Сломано нарочно, см. tests/test_runner.gd


func test_never_ends() -> void:
	check(true, "до зависания всё хорошо")
	while true:
		pass
