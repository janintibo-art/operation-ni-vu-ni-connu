class_name PuzzleP01Affectation
extends RefCounted
## P01 « Bienvenue au règlement » (C01, M01, séquence S03).
## Trois cartes (lit, casier, paquetage) à associer à trois valeurs.
## Logique pure, sans scène : partagée entre PC et VR, testée par GUT.

const CARD_BED := "bed"
const CARD_LOCKER := "locker"
const CARD_PACK := "pack"

const SOLUTION := {
	CARD_BED: "6-2",
	CARD_LOCKER: "K-12",
	CARD_PACK: "P-3",
}

var _placements: Dictionary = {}
var _solved := false


func place(card_id: String, value: String) -> bool:
	if _solved or not SOLUTION.has(card_id) or not SOLUTION.values().has(value):
		return false
	_placements[card_id] = value
	return true


func clear(card_id: String) -> void:
	if not _solved:
		_placements.erase(card_id)


func reset() -> void:
	if not _solved:
		_placements.clear()


func is_complete() -> bool:
	return _placements.size() == SOLUTION.size()


func is_solved() -> bool:
	return _solved


func get_placement(card_id: String) -> String:
	return _placements.get(card_id, "")


## Valide l'association. Renvoie la liste des cartes « à vérifier ».
## Liste vide = puzzle résolu. Les placements sont conservés après une erreur.
## La solution n'est jamais révélée par ce retour.
func validate() -> Array[String]:
	var to_check: Array[String] = []
	if not is_complete():
		for card_id in SOLUTION.keys():
			if not _placements.has(card_id):
				to_check.append(card_id)
		return to_check
	for card_id in SOLUTION.keys():
		if _placements[card_id] != SOLUTION[card_id]:
			to_check.append(card_id)
	if to_check.is_empty():
		_solved = true
	return to_check
