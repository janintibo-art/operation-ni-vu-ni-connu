class_name BanqueSons
extends RefCounted
## Catalogue des sons du jeu et petites règles de choix (quel son, à quel endroit, sur quel sol).
## Les fichiers sont dans assets/sons/ (Vorbis), tous fabriqués par synthèse : tools/sons/creer_sons.py
## (aucun enregistrement extérieur, aucune licence). Leurs niveaux sont réglés dans les fichiers : le jeu
## les joue à 0 dB, sur deux bus (default_bus_layout.tres) réglés au menu Options.
## Pas d'autoload ici : les scripts de construction (lancés avec -s) peuvent nommer cette classe.

const DOSSIER := "res://assets/sons/"
const BUS_AMBIANCE := &"Ambiance"
const BUS_EFFETS := &"Effets"

## Ambiances en boucle (importées avec loop=true), selon le lieu où se trouve le joueur.
const AMBIANCE_DU_LIEU := {"dehors": "amb_camp", "dedans": "amb_interieur", "base": "amb_base"}
## Sources d'ambiance placées dans le décor (boucles, AudioStreamPlayer3D posés par construire_camp.gd).
const SOURCES := ["amb_drapeau", "amb_atelier"]
## Pas : 6 variantes par sol, tirées au hasard (avec une petite variation de hauteur).
const VARIANTES_PAS := 6

const INTERFACE := ["ui_survol", "ui_valider", "ui_suite", "carnet_ouvrir", "carnet_fermer", "indice", "preuve",
	"tampon", "tampon_triple", "refus", "mission", "chapitre"]
const OBJETS := ["cadran", "meuble", "meuble_fin", "passage_service", "prendre", "poser", "punaise", "banc",
	"porte_fermee", "lit_grince", "casier", "papier", "tissu", "coffre", "bois", "cliquetis"]

## Bruit d'un objet du décor quand le joueur l'utilise ou l'examine : d'abord par entité, puis par action,
## puis par indice. Rien pour ce qu'on regarde seulement (photo, plan au mur, échelle).
const SON_ENTITE := {
	"bed_6_2": "lit_grince", "locker_K12": "casier", "chest_base": "coffre", "fan_decor": "bois",
	"cabinet_pivot": "bois", "counter_form": "papier", "registry_equipment": "papier",
	"notice_assignment": "papier", "poem_enzo": "papier",
}
const SON_ACTION := {"porte_fermee": "porte_fermee", "registre": "papier", "circulaire": "papier", "preuves": "papier"}
const SON_INDICE := {
	"CL_BOARD": "papier", "CL_MAP": "papier", "CL_EVIDENCE": "papier",
	"CL_NOTICE_WORKSHOP": "papier", "CL_NOTICE_KITCHEN": "papier", "CL_NOTICE_ADMIN": "papier",
	"CL_HN01_circular": "papier", "CL_HN01_registry": "papier",
}
## Fin de mission annoncée (Jeu.fin_annoncee) : petit air de fin, plus long pour le chapitre.
const JINGLE := {"M01": "mission", "M02": "mission", "M03": "mission", "C01": "chapitre"}

## Sous-titres des bruits (réglage « sous-titres des bruits » ; recette T36 : aides visuelles sans son).
## Seulement les bruits qui apprennent quelque chose : ni les pas, ni l'ambiance, ni l'interface, ni le
## papier qu'on lit (le texte est déjà à l'écran).
const SOUS_TITRES := {
	"tampon": "[Coup de tampon]",
	"tampon_triple": "[Trois coups de tampon]",
	"refus": "[Deux coups de tampon appuyés]",
	"cliquetis": "[Quelque chose cliquette, puis « ding »]",
	"punaise": "[Une punaise s'enfonce dans le liège]",
	"cadran": "[Clic du cadran]",
	"meuble": "[L'étagère pivote en grondant]",
	"meuble_fin": "[Choc sourd : l'étagère s'arrête]",
	"passage_service": "[Gond de la trappe, barreaux de l'échelle]",
	"banc": "[Tic-tac d'horloge : le temps passe]",
	"porte_fermee": "[La poignée cliquette : c'est fermé]",
	"lit_grince": "[Le lit grince]",
	"casier": "[Le casier métallique grince]",
	"coffre": "[Le couvercle du coffre grince et retombe]",
	"mission": "[Petit air de fin de mission]",
	"chapitre": "[Air de fin de chapitre]",
}
## Sources du décor (nœuds AudioStreamPlayer3D posés par construire_camp.gd) sous-titrées quand on
## s'en approche sous un toit : l'établi de Boulon s'entend depuis la chambrée du dessus.
const SOUS_TITRES_SOURCES := {"SonAtelier": "[Petits coups et cliquetis, sous le plancher]"}
## Groupe du nœud qui affiche les sous-titres (DirecteurSon) : les objets qui jouent leurs propres
## sons (meuble pivotant, cadrans) l'appellent par call_group, sans dépendre de lui.
const GROUPE_SOUS_TITRES := &"sous_titres"


static func chemin(id: String) -> String:
	return DOSSIER + id + ".ogg"


static func existe(id: String) -> bool:
	return id != "" and ResourceLoader.exists(chemin(id))


## Le flux d'un son (chargé une fois, puis gardé en cache par Godot), ou null s'il manque.
static func flux(id: String) -> AudioStream:
	if not existe(id):
		return null
	return load(chemin(id)) as AudioStream


## Tous les identifiants du catalogue (ambiances, sources, pas, interface, objets).
static func tous() -> Array[String]:
	var ids: Array[String] = []
	for a in AMBIANCE_DU_LIEU.values():
		ids.append(String(a))
	for s in SOURCES + INTERFACE + OBJETS:
		ids.append(String(s))
	for sol in ["gravier", "bois"]:
		for k in VARIANTES_PAS:
			ids.append(pas(sol, k))
	return ids


## Lieu d'écoute : la Taupinière, sous un toit (bâtiment), ou dehors.
static func lieu(dans_la_base: bool, sous_un_toit: bool) -> String:
	if dans_la_base:
		return "base"
	return "dedans" if sous_un_toit else "dehors"


## Sol sous les pieds : plancher dans les bâtiments et dans la base, terre et gravier dehors.
static func sol(lieu_ecoute: String) -> String:
	return "gravier" if lieu_ecoute == "dehors" else "bois"


static func pas(sol_pieds: String, variante: int) -> String:
	return "pas_%s_%d" % [sol_pieds, posmod(variante, VARIANTES_PAS) + 1]


static func son_objet(id_entite: String, id_action: String, id_indice: String) -> String:
	if SON_ENTITE.has(id_entite):
		return SON_ENTITE[id_entite]
	if SON_ACTION.has(id_action):
		return SON_ACTION[id_action]
	return SON_INDICE.get(id_indice, "")
