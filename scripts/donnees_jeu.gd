class_name DonneesJeu
extends RefCounted
## Textes et données de jeu lus depuis data/ (pas de textes critiques dans le code).

const FICHIER_INDICES := "res://data/c01/indices.json"

var indices: Dictionary = {}
var erreurs: Array[String] = []


static func charger(fichier_indices: String = FICHIER_INDICES) -> DonneesJeu:
	var d := DonneesJeu.new()
	var texte := FileAccess.get_file_as_string(fichier_indices)
	var json := JSON.new()
	if texte == "" or json.parse(texte) != OK or not json.data is Dictionary:
		d.erreurs.append("indices illisibles : " + fichier_indices)
		return d
	d.indices = json.data
	d.erreurs.append_array(d.valider())
	return d


func a_indice(id: String) -> bool:
	return indices.has(id)


func titre_indice(id: String) -> String:
	return indices.get(id, {}).get("titre", id)


func texte_indice(id: String) -> String:
	return indices.get(id, {}).get("texte", "")


## Mission à laquelle l'indice appartient (« M01 », « M02 »…), « » si elle n'est pas dite.
func mission_indice(id: String) -> String:
	return String(indices.get(id, {}).get("mission", ""))


## Une note (« type » : « note ») décrit un lieu ou un objet : elle va au carnet comme un indice,
## mais n'aide à résoudre aucune énigme (ex. le tableau des missions de la Taupinière).
func est_note(id: String) -> bool:
	return String(indices.get(id, {}).get("type", "")) == "note"


## Une preuve (« type » : « preuve ») est la conclusion d'une énigme (ex. HN01, gagnée avec P03) :
## c'est elle qu'on classe ensuite sur la table des preuves de la Taupinière.
func est_preuve(id: String) -> bool:
	return String(indices.get(id, {}).get("type", "")) == "preuve"


## Vérifie que chaque indice a un titre et un texte non vides.
func valider() -> Array[String]:
	var e: Array[String] = []
	for id in indices.keys():
		var fiche: Variant = indices[id]
		if not fiche is Dictionary:
			e.append(id + " : fiche invalide")
			continue
		for champ in ["titre", "texte"]:
			if str(fiche.get(champ, "")).strip_edges() == "":
				e.append(id + " : " + champ + " manquant")
	return e
