extends RefCounted
## То, что игра помнит между запусками. Пока это только «заставку уже видели».
## У файла есть версия: когда он изменится, старый нужно будет перевести в новый вид.

const VERSION: int = 1

static var _path: String = "user://settings.cfg"


## Проверки пишут в свой файл, чтобы не трогать настоящий.
static func use_file(path: String) -> void:
	_path = path


static func has_seen_story() -> bool:
	return _read().get_value("story", "seen", false)


static func remember_story() -> void:
	var file: ConfigFile = _read()
	file.set_value("file", "version", VERSION)
	file.set_value("story", "seen", true)
	file.save(_path)


## Файла нет или он испорчен: начинаем с чистого.
static func _read() -> ConfigFile:
	var file: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(_path) and file.load(_path) != OK:
		file.clear()
	return file
