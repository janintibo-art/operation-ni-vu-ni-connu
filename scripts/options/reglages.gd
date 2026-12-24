class_name Reglages
extends RefCounted
## Réglages du joueur (menu Options), enregistrés dans user://options.cfg, à part des sauvegardes.
## Chaque réglage a une liste de valeurs possibles : les menus les font défiler (gauche/droite).

const FICHIER := "user://options.cfg"
const VALEURS := {
	"volume": [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
	"volume_ambiance": [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
	"volume_effets": [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100],
	"son_notifications": [true, false],
	"sensibilite": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
	"inverser_y": [false, true],
	"plein_ecran": [false, true],
	"noms_pnj": [true, false],
	"vr_rotation": [30, 45, 60, 0],
	"vr_deplacement": ["stick", "teleportation"],
	"vr_vitesse": [1.5, 2.0, 2.5, 3.0],
	"vr_vignette": ["legere", "forte", "non"],
	"vr_position": ["debout", "assis"],
	"vr_main": ["droite", "gauche"],
}
const DEFAUTS := {
	"volume": 80, "volume_ambiance": 70, "volume_effets": 80, "son_notifications": true, "sensibilite": 5, "inverser_y": false, "plein_ecran": false, "noms_pnj": true, "vr_rotation": 30,
	"vr_deplacement": "stick", "vr_vitesse": 2.5, "vr_vignette": "legere", "vr_position": "debout", "vr_main": "droite",
}
const LIBELLES := {
	"volume": "Volume général", "volume_ambiance": "Ambiance", "volume_effets": "Bruitages",
	"son_notifications": "Son des indices notés", "sensibilite": "Sensibilité de la souris", "inverser_y": "Inverser l'axe vertical",
	"plein_ecran": "Plein écran", "noms_pnj": "Noms au-dessus des personnages", "vr_rotation": "VR : rotation",
	"vr_deplacement": "VR : déplacement", "vr_vitesse": "VR : vitesse de marche", "vr_vignette": "VR : vignette en mouvement",
	"vr_position": "VR : mode de jeu", "vr_main": "VR : main dominante",
}
## Valeurs écrites autrement à l'écran.
const TEXTES := {
	"stick": "au stick", "teleportation": "téléportation", "legere": "légère", "forte": "forte", "non": "non",
	"debout": "debout", "assis": "assis", "droite": "droite", "gauche": "gauche",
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
		"volume", "volume_ambiance", "volume_effets":
			return "%s : %d %%" % [LIBELLES[cle], v]
		"vr_rotation":
			return "%s : %s" % [LIBELLES[cle], "continue" if v == 0 else "par crans de %d°" % v]
		"vr_vitesse":
			return "%s : %s m/s" % [LIBELLES[cle], ("%.1f" % v).replace(".", ",")]
	if v is bool:
		return "%s : %s" % [LIBELLES[cle], "oui" if v else "non"]
	return "%s : %s" % [LIBELLES[cle], TEXTES.get(v, str(v))]


## Sensibilité de la souris en radians par pixel (5 = réglage d'origine, 0,0025).
func sensibilite_souris() -> float:
	return 0.0005 * float(valeurs.sensibilite)


## Fenêtre et son. Les joueurs et les PNJ lisent le reste eux-mêmes (signal Jeu.reglages_changes).
## Son : volume général (bus Master), puis les bus de l'ambiance et des bruitages (default_bus_layout.tres).
func appliquer_systeme() -> void:
	AudioServer.set_bus_volume_db(0, Reglages.decibels(valeurs.volume))
	for bus_cle in [[BanqueSons.BUS_AMBIANCE, "volume_ambiance"], [BanqueSons.BUS_EFFETS, "volume_effets"]]:
		var i := AudioServer.get_bus_index(bus_cle[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, Reglages.decibels(valeurs[bus_cle[1]]))
	if DisplayServer.get_name() != "headless" and not OS.has_feature("xr_mode"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if valeurs.plein_ecran else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)


## Pourcentage du menu (0 à 100) en décibels ; 0 % = silence.
static func decibels(pourcent: Variant) -> float:
	return linear_to_db(maxf(float(pourcent) / 100.0, 0.0001))
