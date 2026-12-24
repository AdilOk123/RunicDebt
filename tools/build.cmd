@echo off
rem Собирает игру для игроков: build\RunicDebt.exe и архив с датой и версией.
rem Сначала запускает автотесты: сломанную игру не собирает.
rem Проверяем "neq 0", а не "errorlevel 1": при падении программы код отрицательный.
setlocal
chcp 65001 >nul
set "GODOT=%USERPROFILE%\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
set "BUILD=%~dp0..\build"
set "EXE=%BUILD%\RunicDebt.exe"

call "%~dp0test.cmd"
if %errorlevel% neq 0 (
	echo СБОРКА ОТМЕНЕНА: сначала нужно починить тесты.
	exit /b 1
)

if not exist "%BUILD%" mkdir "%BUILD%"
rem Чтобы Godot не искал в готовых сборках файлы игры.
type nul > "%BUILD%\.gdignore"
if exist "%EXE%" del "%EXE%"
if exist "%EXE%" (
	echo СБОРКА НЕ УДАЛАСЬ: закрой запущенную игру и повтори.
	exit /b 1
)

echo.
echo Собираю игру...
"%GODOT%" --headless --path "%~dp0.." --export-release Windows "%EXE%"
if %errorlevel% neq 0 goto failed
if not exist "%EXE%" goto failed

echo Проверяю, что собранная игра запускается...
set "LOG=%BUILD%\check.log"
if exist "%LOG%" del "%LOG%"
start "" /wait "%EXE%" --headless --quit-after 3000 --log-file "%LOG%" -- --check
if %errorlevel% neq 0 goto failed
if not exist "%LOG%" goto failed
findstr /c:"ERROR" "%LOG%"
if %errorlevel% equ 0 goto failed

rem Версия в имени архива: дата и номер сохранения в Git. Плюс означает несохранённые правки.
set "VERSION=nogit"
for /f %%v in ('git -C "%~dp0.." rev-parse --short HEAD') do set "VERSION=%%v"
for /f %%c in ('git -C "%~dp0.." status --porcelain') do set "DIRTY=+"
for /f %%d in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd"') do set "TODAY=%%d"
set "ZIP=RunicDebt-%TODAY%-%VERSION%%DIRTY%.zip"
if exist "%BUILD%\%ZIP%" del "%BUILD%\%ZIP%"
"%SystemRoot%\System32\tar.exe" -a -c -f "%BUILD%\%ZIP%" -C "%BUILD%" RunicDebt.exe
if %errorlevel% neq 0 goto failed

echo.
echo СБОРКА ГОТОВА: build\RunicDebt.exe
echo Архив для друзей: build\%ZIP%
exit /b 0

:failed
rem Сломанную сборку не оставляем, чтобы её никому не отправили.
if exist "%EXE%" del "%EXE%"
echo СБОРКА НЕ УДАЛАСЬ, ошибка выше.
exit /b 1
