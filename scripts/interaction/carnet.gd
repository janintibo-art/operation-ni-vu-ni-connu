class_name Carnet
extends RefCounted
## Contenu du carnet, calculé depuis l'état et les données (rien à sauvegarder
## en double : les indices sont déjà dans EtatJeu).


static func entrees(etat: EtatJeu, donnees: DonneesJeu) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for id in etat.indices:
		liste.append({"id": id, "titre": donnees.titre_indice(id), "texte": donnees.texte_indice(id)})
	return liste


static func texte(etat: EtatJeu, donnees: DonneesJeu, objectif := "") -> String:
	var lignes: Array[String] = ["[b]Carnet[/b]", ""]
	if objectif != "":
		lignes.append_array(["[i]Objectif : " + objectif + "[/i]", ""])
	var liste := entrees(etat, donnees)
	if liste.is_empty():
		lignes.append("Aucun indice pour l'instant.")
	for e in liste:
		lignes.append("[b]" + e.titre + "[/b]")
		lignes.append(e.texte)
		lignes.append("")
	return "\n".join(lignes)
