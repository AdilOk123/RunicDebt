@echo off
rem Замер скорости симуляции: собирает отдельную программу, показывает окно и печатает таблицу.
setlocal
chcp 65001 >nul
set "GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
set "OUT=%~dp0..\build\bench"
set "EXE=%OUT%\Bench.exe"
set "LOG=%OUT%\bench.log"
if not exist "%OUT%" mkdir "%OUT%"
type nul > "%~dp0..\build\.gdignore"
if exist "%EXE%" del "%EXE%"
if exist "%LOG%" del "%LOG%"

"%GODOT%" --headless --path "%~dp0.." --import --quiet
if %errorlevel% neq 0 goto failed
"%GODOT%" --headless --path "%~dp0.." --export-release Bench "%EXE%" >nul
if %errorlevel% neq 0 goto failed
if not exist "%EXE%" goto failed

echo Идёт замер, около 30 секунд. Не сворачивай окно и не трогай компьютер.
start "" /wait "%EXE%" --log-file "%LOG%"
if %errorlevel% neq 0 goto failed
type "%LOG%"
findstr /c:"(done)" "%LOG%" >nul
if %errorlevel% neq 0 goto failed
exit /b 0

:failed
echo ЗАМЕР НЕ УДАЛСЯ.
exit /b 1
