@echo off
rem Заново создаёт все звуки игры в папке game\sounds.
setlocal
chcp 65001 >nul
set "GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
"%GODOT%" --headless --path "%~dp0.." -s res://tools/sounds/make_sounds.gd
if %errorlevel% neq 0 (
	echo ЗВУКИ НЕ СОЗДАНЫ, ошибка выше.
	exit /b 1
)
"%GODOT%" --headless --path "%~dp0.." --import --quiet
exit /b %errorlevel%
