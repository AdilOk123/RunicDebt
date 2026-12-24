extends "res://tests/test_case.gd"
## Проверяет сам запускатель: нарочно сломанные тесты обязаны провалиться.
## Они лежат в tests/fixtures, в обычный прогон не попадают.


func test_broken_tests_fail() -> void:
	var output: String = _run_expecting_failure("res://tests/fixtures/broken", 30)
	for title: String in [
		"test_logic.gd: test_wrong_value", "test_logic.gd: test_script_error",
		"test_logic.gd: test_script_error_after_wait", "test_logic.gd: test_engine_error",
		"test_logic.gd: test_checks_nothing", "test_syntax.gd", "test_no_functions.gd",
	]:
		check(output.contains("ОШИБКА  " + title + "\n"), "не пойман сломанный тест " + title)
	check(output.contains("ок      test_logic.gd: test_good"), "исправный тест не прошёл")
	check(output.contains("ошибок 7, успешно 1"), "неверный итог")


func test_hanging_test_is_stopped() -> void:
	var output: String = _run_expecting_failure("res://tests/fixtures/hang", 2)
	check(output.contains("завис"), "зависший тест не остановлен")


func test_empty_folder_fails() -> void:
	var output: String = _run_expecting_failure("res://tests/fixtures/empty", 30)
	check(output.contains("нет ни одного теста"), "пустая папка принята за успех")


func _run_expecting_failure(dir: String, timeout_sec: int) -> String:
	# Читаем журнал из файла: OS.execute на Windows портит русские буквы.
	var log_path: String = OS.get_temp_dir().path_join("runicdebt_runner_%d.log" % OS.get_process_id())
	var code: int = OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path,
		"-s", "res://tests/run_tests.gd", "--", "--dir=" + dir, "--timeout=%d" % timeout_sec,
	])
	var text: String = FileAccess.get_file_as_string(log_path).replace("\r\n", "\n")
	DirAccess.remove_absolute(log_path)
	check(code != 0, "прогон со сломанными тестами вернул успех: " + dir)
	check(text.contains("ТЕСТЫ НЕ ПРОЙДЕНЫ"), "нет итога о провале: " + dir)
	return text
