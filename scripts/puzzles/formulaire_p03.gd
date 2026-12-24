class_name FormulaireP03
extends RefCounted
## Présentation du puzzle P03 (la fiche de comparaison, sur le registre public de Pappel) sous forme de
## questions à choix, comme un dialogue : même affichage et mêmes commandes sur PC et en VR.
## La logique de validation reste dans PuzzleP03Comparaison : chaque réponse est l'identifiant de
## preuve de son rang (indice d'un avis, code du registre), le texte affiché ne sert pas à valider.
## Après une erreur, Pappel refuse la fiche et renvoie au tableau des avis ; seules les cases fausses
## sont redemandées. Aides (cahier C01) : A1 rappelle l'indice, A2 montre les lignes du carnet,
## A3 explique la solution et propose de remplir la fiche ainsi (validation explicite).

signal termine(resolu: bool)

const LOCUTEUR := "Fiche de comparaison"
const PAPPEL := "Cpl Pappel"
const AIDE := "Demander de l'aide"
const CORRIGER := "Corriger la fiche"
const RENDRE := "Rendre la fiche"
const REMPLIR := "Remplir la fiche ainsi"
const CONTINUER := "Continuer sans"

const QUESTIONS := {
	PuzzleP03Comparaison.CASE_AVIS: "Avis de service qui correspond à la circulaire :",
	PuzzleP03Comparaison.CASE_REGISTRE: "Ligne du registre public qui correspond à la circulaire :",
}
## Libellés des réponses, au rang des valeurs de PuzzleP03Comparaison.VALEURS.
const LIBELLES := {
	PuzzleP03Comparaison.CASE_AVIS: ["Avis de l'atelier", "Avis de la cuisine", "Avis de l'administration"],
	PuzzleP03Comparaison.CASE_REGISTRE: ["HN-00", "LN-07", "SL-03", "HN-01"],
}

var puzzle := PuzzleP03Comparaison.new()
## Aide la plus forte demandée (0 à 3), pour le bilan du chapitre.
var niveau_aide := 0
var _a_demander: Array[String] = []
var _ligne: Dictionary = {}
var _en_cours := false
## « question », « aide », « aide3 » (la solution, à valider ou non), « verdict »
var _etape := ""


func en_cours() -> bool:
	return _en_cours


func demarrer() -> void:
	_en_cours = true
	_a_demander.clear()
	for c in QUESTIONS:
		if puzzle.get_placement(c) == "":
			_a_demander.append(c)
	if _a_demander.is_empty():
		_a_demander.append_array(puzzle.validate())
	if _a_demander.is_empty():
		_finir(true)
		return
	_question()


func ligne() -> Dictionary:
	return _ligne if _en_cours else {}


func a_des_choix() -> bool:
	return _en_cours and not _ligne.get("choix", []).is_empty()


func avancer() -> bool:
	if not _en_cours or a_des_choix():
		return false
	if _etape == "aide":
		_reprendre()
	return true


func choisir(i: int) -> bool:
	if not a_des_choix() or i < 0 or i >= _ligne.choix.size():
		return false
	var texte: String = _ligne.choix[i]
	if texte == AIDE:
		niveau_aide = mini(niveau_aide + 1, 3)
		if niveau_aide < 3:
			_etape = "aide"
			_ligne = {"locuteur": "Aide", "texte": QueteM03.aide_p03(niveau_aide), "choix": []}
		else:
			_etape = "aide3"
			_ligne = {"locuteur": "Aide", "texte": QueteM03.aide_p03(3), "choix": [REMPLIR, CONTINUER]}
		return true
	match _etape:
		"question":
			var c: String = _a_demander.pop_front()
			puzzle.place(c, PuzzleP03Comparaison.VALEURS[c][i])
			if _a_demander.is_empty():
				_verdict()
			else:
				_question()
		"aide3":
			if texte == REMPLIR:
				for c in PuzzleP03Comparaison.SOLUTION:
					puzzle.place(c, PuzzleP03Comparaison.SOLUTION[c])
				_a_demander.clear()
				_verdict()
			else:
				_reprendre()
		"verdict":
			if texte == RENDRE:
				_finir(false)
			else:
				_a_demander = puzzle.validate()
				_question()
	return true


func interrompre() -> void:
	if _en_cours:
		_finir(false)


## Après une aide : la question en attente, ou le verdict si la fiche est remplie.
func _reprendre() -> void:
	if _a_demander.is_empty():
		_verdict()
	else:
		_question()


func _question() -> void:
	_etape = "question"
	var c: String = _a_demander[0]
	var choix: Array[String] = []
	choix.assign(LIBELLES[c])
	choix.append(AIDE)
	_ligne = {"locuteur": LOCUTEUR, "texte": QUESTIONS[c], "choix": choix}


func _verdict() -> void:
	var a_verifier := puzzle.validate()
	if a_verifier.is_empty():
		_finir(true)
		return
	_etape = "verdict"
	_ligne = {"locuteur": PAPPEL, "son": "refus", "texte": refus(a_verifier), "choix": [CORRIGER, AIDE, RENDRE]}


## Pappel refuse la fiche et renvoie au tableau des avis (ou au code de la circulaire).
static func refus(a_verifier: Array[String]) -> String:
	if a_verifier.size() > 1:
		return "Refusé ! Ni l'avis ni la ligne du registre ne concordent avec la circulaire. Le tableau des avis est juste là : allez donc le relire."
	if a_verifier[0] == PuzzleP03Comparaison.CASE_AVIS:
		return "Refusé ! L'avis ne concorde pas avec la circulaire. Le tableau des avis est juste là : allez donc le relire."
	return "Refusé ! La ligne du registre ne concorde pas. Regardez bien le code, en haut de la circulaire."


func _finir(resolu: bool) -> void:
	_en_cours = false
	_ligne = {}
	termine.emit(resolu)
