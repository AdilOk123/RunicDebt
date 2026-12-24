extends Logger
## Собирает ошибки движка и скриптов, чтобы тест с ошибкой не считался пройденным.

var _mutex: Mutex = Mutex.new()
var _errors: PackedStringArray = []


func _log_error(
	_function: String, file: String, line: int, code: String, rationale: String,
	_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if not rationale.is_empty() else code
	_mutex.lock()
	_errors.append("ошибка движка: %s (%s:%d)" % [text, file, line])
	_mutex.unlock()


## Отдаёт накопленные ошибки и очищает список.
func take() -> PackedStringArray:
	_mutex.lock()
	var taken: PackedStringArray = _errors.duplicate()
	_errors.clear()
	_mutex.unlock()
	return taken
