class_name FormulairePreuves
extends RefCounted
## S14 : épingler une page du carnet sous la fiche ORIGINE ? du tableau des preuves de la Taupinière,
## présenté comme une conversation (mêmes commandes sur PC et en VR). Le tableau propose les pages de
## M03 relevées au carnet (QueteM03.PAGES_ORIGINE) ; seule la preuve HN-01 convient, reconnue par son
## identifiant, pas par son titre. Une autre page : Ada explique pourquoi, sans pénalité ; on en choisit
## une autre, ou on range le carnet (rien n'est perdu, le tableau se rouvre).

## epinglee : vrai si le joueur a choisi la preuve, faux s'il a rangé le carnet ou quitté.
signal termine(epinglee: bool)

const LOCUTEUR := "Tableau des preuves"
const ADA := "Ada"
const QUESTION := "La fiche ORIGINE demande d'où vient la circulaire. Quelle page du carnet épingler dessous ?"
const AUTRE := "Choisir une autre page"
const RANGER := "Ranger le carnet"

## Pages proposées (identifiants), au rang des réponses.
var pages: Array[String] = []
var _titres: Array[String] = []
var _ligne: Dictionary = {}
var _en_cours := false
## « question », puis « remarque » après une page qui ne convient pas.
var _etape := ""


func en_cours() -> bool:
	return _en_cours


func demarrer(etat: EtatJeu, donnees: DonneesJeu) -> void:
	pages.clear()
	_titres.clear()
	for p: String in QueteM03.PAGES_ORIGINE:
		if etat.a_indice(p):
			pages.append(p)
			_titres.append(donnees.titre_indice(p))
	_en_cours = true
	_question()


func ligne() -> Dictionary:
	return _ligne if _en_cours else {}


func a_des_choix() -> bool:
	return _en_cours and not _ligne.get("choix", []).is_empty()


## Toutes les lignes attendent une réponse.
func avancer() -> bool:
	return false


func choisir(i: int) -> bool:
	if not a_des_choix() or i < 0 or i >= _ligne.choix.size():
		return false
	var texte: String = _ligne.choix[i]
	if texte == RANGER:
		_finir(false)
	elif _etape == "remarque":
		_question()
	elif pages[i] == QueteM03.PREUVE:
		_finir(true)
	else:
		_etape = "remarque"
		_ligne = {"locuteur": ADA, "texte": QueteM03.remarque_page(pages[i]), "choix": [AUTRE, RANGER]}
	return true


func interrompre() -> void:
	if _en_cours:
		_finir(false)


func _question() -> void:
	_etape = "question"
	var choix: Array[String] = []
	choix.assign(_titres)
	choix.append(RANGER)
	_ligne = {"locuteur": LOCUTEUR, "texte": QUESTION, "choix": choix}


func _finir(epinglee: bool) -> void:
	_en_cours = false
	_ligne = {}
	termine.emit(epinglee)
