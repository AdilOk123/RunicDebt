extends "res://tests/test_case.gd"
## Сломано нарочно, см. tests/test_runner.gd


func test_never_runs() -> void:
	check(true, "этот файл не должен загрузиться"
