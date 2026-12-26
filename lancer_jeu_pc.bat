@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
echo Import des ressources (nouveaux modeles, scripts)...
call "%~dp0_importer.bat"
start "" "%GODOT%" --path "%PROJET%." -- --pc
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
