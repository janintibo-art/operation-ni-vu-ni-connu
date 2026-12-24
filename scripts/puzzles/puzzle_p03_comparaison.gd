class_name PuzzleP03Comparaison
extends RefCounted
## P03 « La circulaire à l'encre noire » (C01, M03, séquence S13) : parmi les trois avis du tableau,
## trouver celui qui correspond à la circulaire (Administration, Étoile), puis sa ligne au registre
## public (HN-01). On compare des identifiants de preuve (l'indice de l'avis, le code du registre),
## jamais un texte affiché : traduire les libellés ne change pas la solution.
## Logique pure, sans scène : partagée entre PC et VR, testée par GUT.

const CASE_AVIS := "avis"
const CASE_REGISTRE := "registre"

const SOLUTION := {
	CASE_AVIS: "CL_NOTICE_ADMIN",
	CASE_REGISTRE: "HN-01",
}

## Valeurs possibles de chaque case, dans l'ordre où le formulaire les propose : les trois avis du
## tableau, de gauche à droite ; les lignes du registre, page de gauche puis page de droite. HN-00,
## barrée, est l'ancienne ligne de l'administration : même Étoile, mais pas le code de la circulaire.
const VALEURS := {
	CASE_AVIS: ["CL_NOTICE_WORKSHOP", "CL_NOTICE_KITCHEN", "CL_NOTICE_ADMIN"],
	CASE_REGISTRE: ["HN-00", "LN-07", "SL-03", "HN-01"],
}

var _placements: Dictionary = {}
var _solved := false


func place(case_id: String, valeur: String) -> bool:
	if _solved or not VALEURS.has(case_id) or not VALEURS[case_id].has(valeur):
		return false
	_placements[case_id] = valeur
	return true


func get_placement(case_id: String) -> String:
	return _placements.get(case_id, "")


func is_complete() -> bool:
	return _placements.size() == SOLUTION.size()


func is_solved() -> bool:
	return _solved


## Valide la fiche. Renvoie les cases « à vérifier » (vides ou fausses) ; liste vide = P03 résolu.
## Les bonnes réponses restent en place après une erreur, et la solution n'est jamais révélée.
func validate() -> Array[String]:
	var a_verifier: Array[String] = []
	for case_id in SOLUTION:
		if get_placement(case_id) != SOLUTION[case_id]:
			a_verifier.append(case_id)
	if a_verifier.is_empty():
		_solved = true
	return a_verifier
