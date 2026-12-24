class_name Missions
extends RefCounted
## Aiguillage des missions du chapitre 1 : quelle mission parle, quel objectif afficher.
## M02 ne démarre qu'après M01_done, M03 qu'après M02 (cahier C01) ; un PNJ sans réplique de la mission
## en cours garde celles de la précédente.
## M02_done tombe à la fin de l'inspection (M02.40) ; M02 reste active pendant son épilogue (S10 :
## retour à la base, Ada, le tableau d'Olek), puis M03 prend la suite (Ada et sa nouvelle affaire).
## Après M03 (C01_done), plus aucune mission : le chapitre 1 est fini, le joueur explore librement.

const OBJECTIF_LIBRE := "Chapitre 1 terminé : explorer librement le camp et la Taupinière."


static func active(etat: EtatJeu) -> String:
	if not etat.a_drapeau("M01_done"):
		return "M01"
	if not QueteM02.terminee(etat):
		return "M02"
	if not QueteM03.terminee(etat):
		return "M03"
	return ""


static func objectif(etat: EtatJeu) -> String:
	match active(etat):
		"M01":
			return QueteM01.objectif(etat)
		"M02":
			return QueteM02.objectif(etat)
		"M03":
			return QueteM03.objectif(etat)
	return OBJECTIF_LIBRE


static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	for d in [QueteM03.dialogue_pour(id_pnj, etat), QueteM02.dialogue_pour(id_pnj, etat)]:
		if d != "":
			return d
	return QueteM01.dialogue_pour(id_pnj, etat)
