@echo off
setlocal
cd /d "%~dp0"
call "%~dp0_config.bat"
if not exist "%GODOT%" goto manque
echo Import des ressources (nouveaux modeles, scripts) : plusieurs minutes apres une grosse mise a jour...
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
echo Mesure des performances en mode PC : 3 parcours de 5 minutes (cour, base, passage),
echo environ 17 minutes en tout. Ne touchez a rien : le joueur avance tout seul par petits sauts.
echo Le jeu se ferme tout seul a la fin et ouvre le dossier des resultats :
echo joindre le fichier rapport.txt du dernier dossier parcours_(date).
echo Le jeu passe en plein ecran pendant la mesure (garder la fenetre : mesurer_pc --fenetre).
echo Un seul parcours : mesurer_pc --parcours=cour     Ancienne mesure par zones : mesurer_pc --mesure=30
"%GODOT%" --path "%PROJET%." -- --pc --parcours %*
start "" "%APPDATA%\Godot\app_userdata\Operation ni vu ni connu\diagnostic"
exit /b 0

:manque
echo Godot n'est pas installe. Lancez d'abord installer.bat
pause
exit /b 1
