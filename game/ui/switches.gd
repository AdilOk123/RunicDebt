extends RefCounted
## Звук и полный экран: общие для начального экрана и меню паузы.


static func sound_is_on() -> bool:
	return not AudioServer.is_bus_mute(0)


static func switch_sound() -> void:
	AudioServer.set_bus_mute(0, sound_is_on())


static func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


static func switch_screen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if is_fullscreen()
		else DisplayServer.WINDOW_MODE_FULLSCREEN)


static func sound_text() -> String:
	return "Звук: включён" if sound_is_on() else "Звук: выключен"


static func screen_text() -> String:
	return "Играть в окне" if is_fullscreen() else "Во весь экран"
