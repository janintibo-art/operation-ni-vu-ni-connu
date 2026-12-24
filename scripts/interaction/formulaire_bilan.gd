class_name FormulaireBilan
extends RefCounted
## Le bilan du chapitre 1 (S15), interactif et non bloquant, présenté comme une conversation (même
## panneau sur PC, même bulle en VR) : un sommaire, quatre rubriques (preuves, choix de dialogue,
## objectifs, aides utilisées) qui reviennent au sommaire, et « Fermer le bilan ». On le quitte quand on
## veut, aussi par Échap comme toute conversation : il n'y a rien à réussir. Textes : BilanC01.

## ferme : vrai si le joueur a choisi « Fermer le bilan », faux si le bilan a été interrompu.
signal termine(ferme: bool)

const LOCUTEUR := "Bilan du chapitre 1"
const FERMER := "Fermer le bilan"

var _etat: EtatJeu
var _donnees: DonneesJeu
var _dialogues: ServiceDialogue
var _ligne: Dictionary = {}
var _en_cours := false


func en_cours() -> bool:
	return _en_cours


func demarrer(etat: EtatJeu, donnees: DonneesJeu, dialogues: ServiceDialogue) -> void:
	_etat = etat
	_donnees = donnees
	_dialogues = dialogues
	_en_cours = true
	_sommaire()


func ligne() -> Dictionary:
	return _ligne if _en_cours else {}


func a_des_choix() -> bool:
	return _en_cours and not _ligne.get("choix", []).is_empty()


## Une rubrique lue : retour au sommaire.
func avancer() -> bool:
	if not _en_cours or a_des_choix():
		return false
	_sommaire()
	return true


func choisir(i: int) -> bool:
	if not a_des_choix() or i < 0 or i >= _ligne.choix.size():
		return false
	if _ligne.choix[i] == FERMER:
		_finir(true)
		return true
	var nom: String = BilanC01.RUBRIQUES[i]
	_ligne = {"locuteur": "%s · %s" % [LOCUTEUR, nom], "texte": BilanC01.rubrique(nom, _etat, _donnees, _dialogues),
		"choix": []}
	return true


func interrompre() -> void:
	if _en_cours:
		_finir(false)


func _sommaire() -> void:
	var choix: Array[String] = []
	choix.assign(BilanC01.RUBRIQUES)
	choix.append(FERMER)
	_ligne = {"locuteur": BilanC01.TITRE, "texte": BilanC01.accueil(_etat, _donnees), "choix": choix}


func _finir(ferme: bool) -> void:
	_en_cours = false
	_ligne = {}
	termine.emit(ferme)
