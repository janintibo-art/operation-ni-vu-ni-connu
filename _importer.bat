@rem Import des ressources avant de lancer Godot (appele par les autres .bat, ne pas lancer directement).
@rem Deux passes : apres une grosse mise a jour, la premiere s'arrete parfois avant la fin (vu le 26/12 :
@rem une mesure avait tourne sans les nouveaux modeles). La seconde finit le travail, ou ne fait presque rien.
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
"%GODOT_CONSOLE%" --headless --path "%PROJET%." --import >nul 2>&1
