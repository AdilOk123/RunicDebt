@echo off
rem Запускает все автотесты. Код возврата 0 означает, что всё хорошо.
rem Проверяем "neq 0", а не "errorlevel 1": при падении программы код отрицательный.
setlocal
chcp 65001 >nul
set "GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
	echo Godot не найден: %GODOT%
	exit /b 1
)
"%GODOT%" --headless --path "%~dp0.." --import --quiet
if %errorlevel% neq 0 (
	echo Godot не смог подготовить проект, ошибка выше.
	exit /b 1
)
"%GODOT%" --headless --path "%~dp0.." -s res://tests/run_tests.gd -- --parallel
exit /b %errorlevel%
