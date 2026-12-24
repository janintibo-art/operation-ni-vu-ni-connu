class_name Carnet
extends RefCounted
## Contenu du carnet, calculé depuis l'état et les données (rien à sauvegarder
## en double : les indices sont déjà dans EtatJeu). Le texte montre d'abord les pages de la mission
## en cours (sa preuve en tête, s'il y en a une), puis les autres (« Autres pages »).


static func entrees(etat: EtatJeu, donnees: DonneesJeu) -> Array[Dictionary]:
	var liste: Array[Dictionary] = []
	for id in etat.indices:
		liste.append({"id": id, "titre": donnees.titre_indice(id), "texte": donnees.texte_indice(id)})
	return liste


## rappels : lignes « À ranger avant l'inspection » (QueteM02.rappels), sous l'objectif.
static func texte(etat: EtatJeu, donnees: DonneesJeu, objectif := "", rappels: Array[String] = []) -> String:
	var lignes: Array[String] = ["[b]Carnet[/b]", ""]
	if objectif != "":
		lignes.append_array(["[i]Objectif : " + objectif + "[/i]", ""])
	if not rappels.is_empty():
		lignes.append("[b]À ranger avant l'inspection[/b]")
		for r in rappels:
			lignes.append("- " + r)
		lignes.append("")
	var liste := entrees(etat, donnees)
	if liste.is_empty():
		lignes.append("Aucun indice pour l'instant.")
	# Les pages de la mission en cours d'abord (dans l'ordre de découverte), puis les autres.
	var mission := Missions.active(etat)
	var dabord := liste.filter(func(e: Dictionary) -> bool: return donnees.mission_indice(e.id) == mission)
	var ensuite := liste.filter(func(e: Dictionary) -> bool: return donnees.mission_indice(e.id) != mission)
	# Une preuve (la conclusion d'une énigme) passe avant les indices qui y ont mené.
	dabord = dabord.filter(func(e: Dictionary) -> bool: return donnees.est_preuve(e.id)) \
		+ dabord.filter(func(e: Dictionary) -> bool: return not donnees.est_preuve(e.id))
	for e in dabord:
		lignes.append_array(["[b]" + e.titre + "[/b]", e.texte, ""])
	if not dabord.is_empty() and not ensuite.is_empty():
		lignes.append_array(["[i]Autres pages[/i]", ""])
	for e in ensuite:
		lignes.append_array(["[b]" + e.titre + "[/b]", e.texte, ""])
	return "\n".join(lignes)
