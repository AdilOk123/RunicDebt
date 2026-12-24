extends Logger
## Журнал для плейтеста: сколько было забегов, докуда дошёл игрок и отчего погиб.
## Пишется текстом рядом с игрой, никуда не отправляется, имён и личных данных в нём нет.
## Сюда же попадают ошибки игры.

const CellWorld: GDScript = preload("res://sim/cell_world.gd")
const Session: GDScript = preload("res://sim/session.gd")
const Spell: GDScript = preload("res://sim/spells/spell.gd")
const FILE_NAME: String = "journal.txt"
const VERSION_FILE: String = "res://version.txt"
## Кадр дольше этого заметен глазу, в секундах.
const SLOW_FRAME: float = 0.034
## Одна и та же ошибка каждый кадр не должна забить диск.
const MOST_ERRORS: int = 30
const REASONS: Dictionary[StringName, String] = {
	&"cold": "замёрз от своей магии", &"fire": "сгорел",
	&"runner": "сбил бегун", &"shooter": "подстрелил стрелок",
}

## Как игрок посмотрел заставку. Заполняет начальный экран.
static var _story: String = "не показывалась, её уже видели"

var _path: String
var _mutex: Mutex = Mutex.new()
var _runs: int = 0
var _errors: int = 0
var _casts: Dictionary[String, int] = {}
var _hearts_lost: int = 0
var _is_open: bool = false
var _frames: int = 0
var _slow_frames: int = 0
var _longest_frame: float = 0.0
var _seconds: float = 0.0


## Номер сборки. В редакторе его нет.
static func version() -> String:
	return FileAccess.get_file_as_string(VERSION_FILE).strip_edges() \
		if FileAccess.file_exists(VERSION_FILE) else "из редактора"


static func note_story(how: String) -> void:
	_story = how


## folder: где лежит игра. Если туда писать нельзя, пишет в папку сохранений.
func start(folder: String) -> void:
	_path = folder.path_join(FILE_NAME)
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ_WRITE
		if FileAccess.file_exists(_path) else FileAccess.WRITE)
	if file == null:
		_path = "user://" + FILE_NAME
	else:
		file.close()
	_write("")
	_write("=== Игру запустили %s, сборка %s ===" % [
		Time.get_datetime_string_from_system(false, true), version()])
	_write("Компьютер: %s, %s" % [OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	_write("Заставка: " + _story)


func path() -> String:
	return _path


func start_run() -> void:
	_runs += 1
	_casts.clear()
	_hearts_lost = 0
	_frames = 0
	_slow_frames = 0
	_longest_frame = 0.0
	_seconds = 0.0
	_is_open = true


## Вызывается каждый кадр: по журналу видно, тормозила ли игра у друга.
func after_frame(real_delta: float) -> void:
	_frames += 1
	_seconds += real_delta
	_longest_frame = maxf(_longest_frame, real_delta)
	_slow_frames += 1 if real_delta > SLOW_FRAME else 0


## Вызывается после каждого шага игры.
func after_step(session: Session) -> void:
	if session.cast_plan != null:
		var sentence: String = session.spell.sentence()
		_casts[sentence] = _casts.get(sentence, 0) + 1
	if session.mage.just_hurt:
		_hearts_lost += 1
	if session.mage.dead:
		finish_run(session, REASONS.get(session.mage.killed_by, "погиб"))
	elif session.won:
		finish_run(session, "ПОБЕДА")


## Записывает забег один раз, сколько бы ни вызывали.
func finish_run(session: Session, result: String) -> void:
	if not _is_open:
		return
	_is_open = false
	var seconds: int = session.world.tick / CellWorld.STEPS_PER_SECOND
	_write("Забег %d: %s. Волна %d из %d, время %d:%02d, ранений %d" % [
		_runs, result, session.wave_number(), session.wave_count,
		seconds / 60, seconds % 60, _hearts_lost])
	_write("    кадров в секунду %d, медленных кадров %d, самый долгий %d мс" % [
		roundi(_frames / maxf(0.01, _seconds)), _slow_frames, roundi(_longest_frame * 1000.0)])
	for sentence: String in _casts:
		_write("    %d раз: %s" % [_casts[sentence], sentence])


func _log_error(
	_function: String, file: String, line: int, code: String, rationale: String,
	_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type == ERROR_TYPE_WARNING or _errors >= MOST_ERRORS:
		return
	_errors += 1
	_write("ОШИБКА: %s (%s:%d)" % [code if rationale.is_empty() else rationale, file, line])


## Сразу на диск: если игра упадёт, запись останется.
func _write(text: String) -> void:
	_mutex.lock()
	var file: FileAccess = FileAccess.open(_path, FileAccess.READ_WRITE
		if FileAccess.file_exists(_path) else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_string(text + "\r\n")
	_mutex.unlock()
