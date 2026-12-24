extends "res://tests/test_case.gd"
## Сломано нарочно, см. tests/test_runner.gd


func test_good() -> void:
	check_equal(2 + 2, 4, "сумма")
	check_near(0.1 + 0.2, 0.3, 0.0001, "дробная сумма")


func test_wrong_value() -> void:
	check_equal(2 + 2, 5, "сумма")


func test_script_error() -> void:
	check(true, "до ошибки всё хорошо")
	var nothing: Node = null
	nothing.queue_free()


func test_script_error_after_wait() -> void:
	check(true, "до ошибки всё хорошо")
	await tree.process_frame
	var nothing: Node = null
	nothing.queue_free()


func test_engine_error() -> void:
	check(true, "до ошибки всё хорошо")
	push_error("нарочная ошибка")


func test_checks_nothing() -> void:
	pass
