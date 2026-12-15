class_name EtatJeu
extends RefCounted
## État persistant de la partie (doc 05 : GameState).
## Uniquement des identifiants stables : pas de coordonnées d'objets physiques.

const VERSION_FORMAT := 1
const POINT_SUR_DEFAUT := "spawn_arrival"

## Drapeaux de progression : "M01_done", "base_open", "assignment_valid"...
var drapeaux: Dictionary = {}
## Valeurs simples : "mission_active" -> "M01", "suspicion_camp" -> 10...
var valeurs: Dictionary = {}
## Indices relevés, dans l'ordre où ils ont été trouvés.
var indices: Array[String] = []
var dernier_checkpoint := ""
var point_sur := POINT_SUR_DEFAUT
var temps_de_jeu := 0.0


func definir_drapeau(id: String, actif: bool = true) -> void:
	if actif:
		drapeaux[id] = true
	else:
		drapeaux.erase(id)


func a_drapeau(id: String) -> bool:
	return drapeaux.get(id, false)


func definir_valeur(id: String, valeur: Variant) -> void:
	valeurs[id] = valeur


func valeur(id: String, defaut: Variant = null) -> Variant:
	return valeurs.get(id, defaut)


## Ajoute un indice. Renvoie false s'il était déjà connu (pas de doublon).
func ajouter_indice(id: String) -> bool:
	if indices.has(id):
		return false
	indices.append(id)
	return true


func a_indice(id: String) -> bool:
	return indices.has(id)


func checkpoint(id: String, point: String) -> void:
	dernier_checkpoint = id
	point_sur = point


func vers_dict() -> Dictionary:
	return {
		"version_format": VERSION_FORMAT,
		"drapeaux": drapeaux.keys(),
		"valeurs": valeurs.duplicate(true),
		"indices": indices.duplicate(),
		"dernier_checkpoint": dernier_checkpoint,
		"point_sur": point_sur,
		"temps_de_jeu": temps_de_jeu,
	}


## Reconstruit un état depuis un dictionnaire déjà migré au format actuel.
## Les champs absents prennent leur valeur par défaut.
static func depuis_dict(d: Dictionary) -> EtatJeu:
	var e := EtatJeu.new()
	for id in d.get("drapeaux", []):
		e.drapeaux[str(id)] = true
	var v: Variant = d.get("valeurs", {})
	if v is Dictionary:
		e.valeurs = v.duplicate(true)
	for id in d.get("indices", []):
		e.ajouter_indice(str(id))
	e.dernier_checkpoint = str(d.get("dernier_checkpoint", ""))
	e.point_sur = str(d.get("point_sur", POINT_SUR_DEFAUT))
	e.temps_de_jeu = float(d.get("temps_de_jeu", 0.0))
	return e
