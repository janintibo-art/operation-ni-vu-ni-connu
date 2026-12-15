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
