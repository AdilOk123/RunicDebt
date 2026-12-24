extends SceneTree
## Запускает все файлы test_*.gd. Обычный запуск: tools\test.cmd
## Параметры после "--":
##   --dir=res://папка  --timeout=секунды на один тест
##   --parallel  каждый файл в отдельном процессе, одновременно
##   --file=res://файл  только один файл

const TestCase: GDScript = preload("res://tests/test_case.gd")
const ErrorCatcher: GDScript = preload("res://tests/error_catcher.gd")
const OWN_FILES: PackedStringArray = ["test_case.gd"]

var _dir: String = "res://tests"
var _timeout_sec: float = 60.0
var _file: String = ""
var _parallel: bool = false
var _passed: int = 0
var _failed: int = 0
var _catcher: ErrorCatcher = ErrorCatcher.new()

var _watchdog: Thread = Thread.new()
var _mutex: Mutex = Mutex.new()
var _running: String = ""
var _deadline_msec: int = 0
var _finished: bool = false


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dir="):
			_dir = argument.trim_prefix("--dir=")
		elif argument.begins_with("--timeout="):
			_timeout_sec = argument.trim_prefix("--timeout=").to_float()
		elif argument.begins_with("--file="):
			_file = argument.trim_prefix("--file=")
		elif argument == "--parallel":
			_parallel = true
	if _parallel:
		quit(_run_files_in_parallel())
		return
	OS.add_logger(_catcher)
	_set_running("подготовка")
	_watchdog.start(_watch)
	_run_all.call_deferred()


func _run_all() -> void:
	for path: String in ([_file] if _file else _find_test_files(_dir)):
		await _run_file(path)
	if _passed + _failed == 0:
		_report("поиск тестов", ["в папке %s нет ни одного теста" % _dir])

	_mutex.lock()
	_finished = true
	_mutex.unlock()
	_watchdog.wait_to_finish()
	OS.remove_logger(_catcher)

	print("")
	if _failed == 0:
		print("ТЕСТЫ ПРОЙДЕНЫ: %d (%.1f с)" % [_passed, Time.get_ticks_msec() / 1000.0])
	else:
		print("ТЕСТЫ НЕ ПРОЙДЕНЫ: ошибок %d, успешно %d" % [_failed, _passed])
	quit(0 if _failed == 0 else 1)


## Следит за зависаниями каждый процесс сам, поэтому здесь просто ждём всех.
func _run_files_in_parallel() -> int:
	var paths: PackedStringArray = _find_test_files(_dir)
	var codes: PackedInt32Array = []
	codes.resize(paths.size())
	var logs: PackedStringArray = []
	var threads: Array[Thread] = []
	for i: int in paths.size():
		logs.append(OS.get_temp_dir().path_join("runicdebt_%d_%d.log" % [OS.get_process_id(), i]))
		threads.append(Thread.new())
		threads[i].start(OS.execute.bind(OS.get_executable_path(), [
			"--headless", "--path", ProjectSettings.globalize_path("res://"),
			"--log-file", logs[i], "-s", "res://tests/run_tests.gd",
			"--", "--dir=" + _dir, "--file=" + paths[i], "--timeout=%s" % _timeout_sec,
		]))
	var failed_files: PackedStringArray = []
	for i: int in paths.size():
		codes[i] = threads[i].wait_to_finish()
		print(FileAccess.get_file_as_string(logs[i]).get_slice("godotengine.org", 1).strip_edges(), "\n")
		DirAccess.remove_absolute(logs[i])
		if codes[i] != 0:
			failed_files.append(paths[i].get_file())
	if paths.is_empty() or not failed_files.is_empty():
		print("ИТОГ: ЕСТЬ ОШИБКИ в файлах: ", ", ".join(failed_files))
		return 1
	print("ИТОГ: ВСЁ ХОРОШО, файлов с тестами: %d" % paths.size())
	return 0


func _run_file(path: String) -> void:
	var file_name: String = path.trim_prefix(_dir + "/")
	_set_running(file_name)
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_report(file_name, ["файл не загрузился"] + Array(_catcher.take()))
		return
	if script.get_base_script() != TestCase:
		_report(file_name, ["файл должен начинаться с extends \"res://tests/test_case.gd\""])
		return

	var found: int = 0
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_"):
			found += 1
			await _run_test(script, method_name, "%s: %s" % [file_name, method_name])
	if found == 0:
		_report(file_name, ["в файле нет функций test_*"])


func _run_test(script: GDScript, method_name: String, title: String) -> void:
	_set_running(title)
	_catcher.take()
	var test: TestCase = script.new()
	test.tree = self
	await test.call(method_name)
	var problems: Array = Array(test.failures) + Array(_catcher.take())
	if problems.is_empty() and test.checks == 0:
		problems.append("тест ничего не проверил")
	_report(title, problems)


func _report(title: String, problems: Array) -> void:
	if problems.is_empty():
		_passed += 1
		print("  ок      ", title)
		return
	_failed += 1
	print("  ОШИБКА  ", title)
	for problem: String in problems:
		print("            ", problem)


func _find_test_files(dir: String) -> PackedStringArray:
	var files: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with("test_") and file.ends_with(".gd") and file not in OWN_FILES:
			files.append(dir.path_join(file))
	for sub_dir: String in DirAccess.get_directories_at(dir):
		var path: String = dir.path_join(sub_dir)
		if not FileAccess.file_exists(path.path_join(".gdignore")):
			files.append_array(_find_test_files(path))
	files.sort()
	return files


func _set_running(title: String) -> void:
	_mutex.lock()
	_running = title
	_deadline_msec = Time.get_ticks_msec() + int(_timeout_sec * 1000.0)
	_mutex.unlock()


## Работает в отдельном потоке: зависший тест иначе остановить нечем.
func _watch() -> void:
	while true:
		OS.delay_msec(50)
		_mutex.lock()
		var finished: bool = _finished
		var late: bool = Time.get_ticks_msec() > _deadline_msec
		var title: String = _running
		_mutex.unlock()
		if finished:
			return
		if late:
			print("  ОШИБКА  ", title)
			print("            завис: не закончился за %s с" % _timeout_sec)
			print("\nТЕСТЫ НЕ ПРОЙДЕНЫ: прогон остановлен")
			_stop_with_error()
			return


## OS.kill не подходит: после него Windows сообщает код 0, то есть «успех».
func _stop_with_error() -> void:
	if OS.get_name() == "Windows":
		OS.execute("taskkill", ["/F", "/PID", str(OS.get_process_id())])
	OS.crash("Зависший тест остановлен")
