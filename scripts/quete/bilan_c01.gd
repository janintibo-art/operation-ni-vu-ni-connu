class_name BilanC01
extends RefCounted
## Bilan du chapitre 1 (S15) : le texte de chaque rubrique, tiré de l'état de la partie. Rien n'y est
## noté ni classé (cahier C01 : « sans note punitive ») : ce qui a été trouvé, choisi, réglé et demandé,
## sans jugement. Le bilan rappelle que les aides et les choix ne changent rien à l'histoire.
## Affichage interactif : FormulaireBilan.

const TITRE := "Bilan du chapitre 1 : Le lit qui grince"
const RUBRIQUES := ["Preuves", "Choix de dialogue", "Objectifs", "Aides utilisées"]

## Les trois missions du chapitre : drapeau de fin, ce qui l'a réglée.
const MISSIONS := [
	["M01_done", "M01, « Bienvenue au règlement » : affectation corrigée, lit 6-2."],
	["M02_done", "M02, « Une cave qui n'est pas une cave » : inspection passée."],
	["M03_done", "M03, « La circulaire à l'encre noire » : preuve HN-01 au tableau."],
]
## Voies choisies (valeur de l'état -> phrase), dans l'ordre du chapitre.
const VOIES := [
	["voie_P01", {"A": "La fiche d'affectation : corrigée discrètement, avec Kranz.",
		"B": "La fiche d'affectation : corrigée devant Pappel, qui a tout confirmé."}],
	["voie_M03", {"A": "La circulaire : le bon de consultation d'Enzo.",
		"B": "La circulaire : le créneau public, après une attente sur le banc."}],
]
## Énigmes : valeur d'aide de l'état, nom affiché, aide de qui (« » : les aides du formulaire, 1 à 3).
const ENIGMES := [["aide_P01", "Affectation (P01)", ""], ["aide_P02", "Cadrans de l'étagère (P02)", "Olek"],
	["aide_P03", "Fiche de comparaison (P03)", ""]]
const FIN_CHOIX := "Aucune mauvaise réponse : juste une façon de mener l'affaire."
const FIN_AIDES := "Les aides ne changent rien à l'histoire : elles sont là pour servir."


## Sommaire : missions, carnet, temps de jeu.
static func accueil(etat: EtatJeu, donnees: DonneesJeu) -> String:
	var n := _compter(etat, donnees)
	var reglees := 0
	for m in MISSIONS:
		if etat.a_drapeau(m[0]):
			reglees += 1
	var missions: String = ["Aucune mission réglée", "Une mission réglée", "Deux missions réglées", "Trois missions réglées"][reglees]
	var carnet := _nombre(n.total, "page", "pages") + " au carnet"
	if n.preuves > 0:
		carnet += ", dont " + _nombre(n.preuves, "preuve", "preuves")
	return "%s, %s.\nTemps de jeu : %s. Que revoir ?" % [missions, carnet, duree(etat.temps_de_jeu)]


static func rubrique(nom: String, etat: EtatJeu, donnees: DonneesJeu, dialogues: ServiceDialogue) -> String:
	match nom:
		"Preuves":
			return preuves(etat, donnees)
		"Choix de dialogue":
			return choix(etat, dialogues)
		"Objectifs":
			return objectifs(etat)
		"Aides utilisées":
			return aides(etat)
	return ""


## Les preuves du carnet (titre et contenu), puis le compte des pages.
static func preuves(etat: EtatJeu, donnees: DonneesJeu) -> String:
	var lignes: Array[String] = []
	for id in etat.indices:
		if donnees.est_preuve(id):
			var ou := " Épinglée sous ORIGINE, au tableau des preuves." if id == QueteM03.PREUVE and QueteM03.epinglee(etat) else ""
			lignes.append("• %s. %s%s" % [donnees.titre_indice(id), donnees.texte_indice(id), ou])
	if lignes.is_empty():
		lignes.append("Aucune preuve au carnet.")
	var n := _compter(etat, donnees)
	lignes.append("Au carnet : %s, %s et %s." % [_nombre(n.indices, "indice", "indices"), _nombre(n.notes, "note", "notes"),
		_nombre(n.preuves, "preuve", "preuves")])
	return "\n".join(lignes)


## Les voies prises (fiche d'affectation, circulaire), puis les réponses retenues des dialogues marqués
## « bilan » dans dialogues.json (ServiceDialogue les note dans l'état : valeur choix_<dialogue>).
static func choix(etat: EtatJeu, dialogues: ServiceDialogue) -> String:
	var lignes: Array[String] = []
	for v in VOIES:
		var phrase := String(v[1].get(String(etat.valeur(v[0], "")), ""))
		if phrase != "":
			lignes.append("• " + phrase)
	for id in dialogues.dialogues:
		var d: Dictionary = dialogues.dialogues[id]
		var texte := String(etat.valeur("choix_" + String(id), ""))
		if d.has("bilan") and texte != "":
			lignes.append("• %s : « %s »" % [d.bilan, texte])
	if lignes.is_empty():
		return "Aucun choix noté pour cette partie."
	lignes.append(FIN_CHOIX)
	return "\n".join(lignes)


static func objectifs(etat: EtatJeu) -> String:
	var lignes: Array[String] = []
	for m in MISSIONS:
		if etat.a_drapeau(m[0]):
			lignes.append("• " + String(m[1]))
	if lignes.is_empty():
		return "Aucune mission réglée pour l'instant."
	lignes.push_front("Missions réglées :")
	return "\n".join(lignes)


static func aides(etat: EtatJeu) -> String:
	var lignes: Array[String] = []
	for e in ENIGMES:
		lignes.append("• %s : %s." % [e[1], aide(etat, e[0], e[2])])
	if etat.a_drapeau("aide_enzo_M01"):
		lignes.append("• À l'accueil, Enzo a indiqué où vérifier l'affectation.")
	lignes.append(FIN_AIDES)
	return "\n".join(lignes)


## Ce qui a été demandé pour une énigme. Aides du formulaire (P01, P03) : niveau le plus fort, 1 à 3 ;
## aides d'Olek (P02) : nombre d'indices donnés, le troisième étant la solution. Une valeur absente :
## pour P02, aucune aide demandée ; pour P01 (noté seulement depuis la v32), non noté.
static func aide(etat: EtatJeu, cle: String, qui: String) -> String:
	var v: Variant = etat.valeur(cle)
	if v == null:
		return "sans aide" if qui != "" else "non noté"
	var n := int(v)
	if qui != "":
		return ["sans aide", "un indice d'%s" % qui, "deux indices d'%s" % qui, "jusqu'à la solution d'%s" % qui][clampi(n, 0, 3)]
	return ["sans aide", "un rappel de l'indice", "jusqu'aux lignes du carnet", "jusqu'à la solution"][clampi(n, 0, 3)]


## « 12 min », « 1 h 05 », « moins d'une minute » (espaces insécables : pas de « min » seul à la ligne).
static func duree(secondes: float) -> String:
	var minutes := int(secondes / 60.0)
	if minutes < 1:
		return "moins d'une minute"
	if minutes < 60:
		return "%d\u00a0min" % minutes
	return "%d\u00a0h\u00a0%02d" % [floori(minutes / 60.0), minutes % 60]


static func _compter(etat: EtatJeu, donnees: DonneesJeu) -> Dictionary:
	var n := {"total": 0, "indices": 0, "notes": 0, "preuves": 0}
	for id in etat.indices:
		if not donnees.a_indice(id):
			continue
		n.total += 1
		if donnees.est_preuve(id):
			n.preuves += 1
		elif donnees.est_note(id):
			n.notes += 1
		else:
			n.indices += 1
	return n


static func _nombre(n: int, singulier: String, pluriel: String) -> String:
	if n == 0:
		return "aucune " + singulier if singulier in ["page", "note", "preuve"] else "aucun " + singulier
	return "%d %s" % [n, singulier if n == 1 else pluriel]
