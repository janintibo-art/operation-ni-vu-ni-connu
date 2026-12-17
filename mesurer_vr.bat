@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
echo Import des ressources (nouveaux modeles, scripts)...
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
echo Mesure des performances en mode VR (casque branche, Link ou Air Link actif) : 6 zones de 35 s, environ 4 minutes.
echo Ne touchez a rien. Le jeu se ferme tout seul a la fin.
echo Pour comparer la foret en un seul bloc : mesurer_vr --foret=bloc
"%GODOT%" --path "%PROJET%." -- --mesure=30 %*
start "" "%APPDATA%\Godot\app_userdata\Operation ni vu ni connu\diagnostic"
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
