class_name FormulaireP01
extends RefCounted
## Présentation du puzzle P01 sous forme de questions à choix, comme un dialogue :
## même affichage et mêmes commandes sur PC (souris, clavier, manette) et en VR.
## La logique de validation reste dans PuzzleP01Affectation.
## Après une erreur, seules les cartes « à vérifier » sont redemandées ;
## les bonnes réponses restent en place et la solution n'est jamais révélée
## sans demande explicite (aide de niveau 3).

signal termine(resolu: bool)

const LOCUTEUR := "Formulaire de correction"
const VALEURS := ["6-2", "K-12", "P-3"]
const CARTES := {
	PuzzleP01Affectation.CARD_BED: "Lit",
	PuzzleP01Affectation.CARD_LOCKER: "Casier",
	PuzzleP01Affectation.CARD_PACK: "Paquetage",
}
const AIDE := "Demander de l'aide"

var puzzle := PuzzleP01Affectation.new()
var niveau_aide := 0
var _a_demander: Array[String] = []
var _ligne: Dictionary = {}
var _en_cours := false
## « question », « aide », « verdict »
var _etape := ""


func en_cours() -> bool:
	return _en_cours


func demarrer() -> void:
	_en_cours = true
	_a_demander.clear()
	for c in CARTES:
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
		if _a_demander.is_empty():
			_verdict()
		else:
			_question()
	return true


func choisir(i: int) -> bool:
	if not a_des_choix() or i < 0 or i >= _ligne.choix.size():
		return false
	var texte: String = _ligne.choix[i]
	if texte == AIDE:
		niveau_aide = mini(niveau_aide + 1, 3)
		_etape = "aide"
		_ligne = {"locuteur": "Aide", "texte": QueteM01.aide_p01(niveau_aide), "choix": []}
		return true
	match _etape:
		"question":
			puzzle.place(_a_demander.pop_front(), texte)
			if _a_demander.is_empty():
				_verdict()
			else:
				_question()
		"verdict":
			if texte == "Fermer le formulaire":
				_finir(false)
			else:
				_a_demander = puzzle.validate()
				_question()
	return true


func interrompre() -> void:
	if _en_cours:
		_finir(false)


func _question() -> void:
	_etape = "question"
	var carte: String = _a_demander[0]
	var choix: Array[String] = []
	choix.assign(VALEURS)
	choix.append(AIDE)
	_ligne = {"locuteur": LOCUTEUR, "texte": "%s attribué à J. Varenne :" % CARTES[carte], "choix": choix}


func _verdict() -> void:
	var a_verifier := puzzle.validate()
	if a_verifier.is_empty():
		_finir(true)
		return
	var noms: Array[String] = []
	for c in a_verifier:
		noms.append(String(CARTES[c]).to_lower())
	_etape = "verdict"
	_ligne = {"locuteur": LOCUTEUR, "son": "refus", "texte": "Refusé. À vérifier : %s." % ", ".join(noms),
		"choix": ["Corriger les cases à vérifier", AIDE, "Fermer le formulaire"]}


func _finir(resolu: bool) -> void:
	_en_cours = false
	_ligne = {}
	termine.emit(resolu)
