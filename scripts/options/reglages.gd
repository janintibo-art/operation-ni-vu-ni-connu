class_name Reglages
extends RefCounted
## Réglages du joueur (menu Options), enregistrés dans user://options.cfg, à part des sauvegardes.
## Chaque réglage a une liste de valeurs possibles : les menus les font défiler (gauche/droite).

const FICHIER := "user://options.cfg"
const VALEURS := {
	"volume": [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
	"sensibilite": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
	"inverser_y": [false, true],
	"plein_ecran": [false, true],
	"noms_pnj": [true, false],
	"vr_rotation": [30, 45, 60, 0],
}
const DEFAUTS := {
	"volume": 80, "sensibilite": 5, "inverser_y": false, "plein_ecran": false, "noms_pnj": true, "vr_rotation": 30,
}
const LIBELLES := {
	"volume": "Volume", "sensibilite": "Sensibilité de la souris", "inverser_y": "Inverser l'axe vertical",
	"plein_ecran": "Plein écran", "noms_pnj": "Noms au-dessus des personnages", "vr_rotation": "VR : rotation",
}

var valeurs := DEFAUTS.duplicate()


static func charger(chemin := FICHIER) -> Reglages:
	var r := Reglages.new()
	var cfg := ConfigFile.new()
	if cfg.load(chemin) == OK:
		for k in DEFAUTS:
			r.definir(k, cfg.get_value("options", k, DEFAUTS[k]))
	return r


func sauver(chemin := FICHIER) -> Error:
	var cfg := ConfigFile.new()
	for k in valeurs:
		cfg.set_value("options", k, valeurs[k])
	return cfg.save(chemin)


## Pose une valeur si elle fait partie des valeurs permises (sinon garde l'ancienne).
func definir(cle: String, v: Variant) -> void:
	if not VALEURS.has(cle):
		return
	for permise in VALEURS[cle]:
		if typeof(permise) == typeof(v) and permise == v or (typeof(permise) == TYPE_INT and typeof(v) == TYPE_FLOAT and permise == int(v)):
			valeurs[cle] = permise
			return


## Passe à la valeur suivante (sens 1) ou précédente (sens -1), en boucle.
func faire_defiler(cle: String, sens: int) -> void:
	var liste: Array = VALEURS[cle]
	var i := liste.find(valeurs[cle])
	valeurs[cle] = liste[posmod(i + sens, liste.size())]


func texte(cle: String) -> String:
	var v: Variant = valeurs[cle]
	match cle:
		"volume":
			return "%s : %d %%" % [LIBELLES[cle], v]
		"vr_rotation":
			return "%s : %s" % [LIBELLES[cle], "continue" if v == 0 else "par crans de %d°" % v]
	if v is bool:
		return "%s : %s" % [LIBELLES[cle], "oui" if v else "non"]
	return "%s : %s" % [LIBELLES[cle], str(v)]


## Sensibilité de la souris en radians par pixel (5 = réglage d'origine, 0,0025).
func sensibilite_souris() -> float:
	return 0.0005 * float(valeurs.sensibilite)


## Fenêtre et son. Les joueurs et les PNJ lisent le reste eux-mêmes (signal Jeu.reglages_changes).
func appliquer_systeme() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(valeurs.volume) / 100.0, 0.0001)))
	if DisplayServer.get_name() != "headless" and not OS.has_feature("xr_mode"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if valeurs.plein_ecran else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
