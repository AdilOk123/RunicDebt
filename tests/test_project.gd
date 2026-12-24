extends "res://tests/test_case.gd"
## Проверяет, что проект целый: всё загружается, главная сцена работает.

const CHECKED_DIRS: PackedStringArray = ["res://game", "res://sim"]
const CHECKED_TYPES: PackedStringArray = ["gd", "tscn", "tres"]


func test_all_game_files_load() -> void:
	var paths: PackedStringArray = []
	for dir: String in CHECKED_DIRS:
		if DirAccess.dir_exists_absolute(dir):
			_collect(dir, paths)
	check(not paths.is_empty(), "файлы игры не найдены")
	for path: String in paths:
		var resource: Resource = load(path)
		check(resource != null, "не загрузился " + path)
		if resource is GDScript:
			check((resource as GDScript).can_instantiate(), "ошибка в скрипте " + path)


func test_main_scene_runs() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(path) as PackedScene
	check(packed != null, "главная сцена не загрузилась: " + path)
	if packed == null:
		return
	var scene: Node = packed.instantiate()
	var script: GDScript = scene.get_script() as GDScript
	check(script != null and script.can_instantiate(), "скрипт главной сцены сломан")
	tree.root.add_child(scene)
	for frame: int in 5:
		await tree.process_frame
	check(scene.is_inside_tree(), "главная сцена пропала после запуска")
	scene.queue_free()
	await tree.process_frame


## Без переносов строк Windows командный файл с русскими буквами рассыпается.
func test_command_files_have_windows_line_ends() -> void:
	for file: String in DirAccess.get_files_at("res://tools"):
		if file.get_extension() == "cmd":
			var text: String = FileAccess.get_file_as_bytes("res://tools/" + file).get_string_from_utf8()
			check_equal(text.count("\r\n"), text.count("\n"), "концы строк в " + file)


func _collect(dir: String, into: PackedStringArray) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() in CHECKED_TYPES:
			into.append(dir.path_join(file))
	for sub_dir: String in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub_dir), into)
