class_name Missions
extends RefCounted
## Aiguillage des missions du chapitre 1 : quelle mission parle, quel objectif afficher.
## M02 ne démarre qu'après M01_done (cahier C01) ; un PNJ sans réplique de M02 garde celles de M01.


static func active(etat: EtatJeu) -> String:
	if not etat.a_drapeau("M01_done"):
		return "M01"
	if not etat.a_drapeau("M02_done"):
		return "M02"
	return ""


static func objectif(etat: EtatJeu) -> String:
	match active(etat):
		"M01":
			return QueteM01.objectif(etat)
		"M02":
			return QueteM02.objectif(etat)
	return "Explorer librement le camp."


static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	var d := QueteM02.dialogue_pour(id_pnj, etat)
	if d != "":
		return d
	return QueteM01.dialogue_pour(id_pnj, etat)
