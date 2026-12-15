class_name ServiceInteraction
extends RefCounted
## Normalise les interactions PC et VR (doc 05 : InteractionService).
## Une interaction met l'état à jour ; rejouée, elle ne duplique rien.

signal interagi(id_entite: String, id_action: String)
signal indice_note(id_indice: String)


## Applique l'interaction. Renvoie true si un nouvel indice a été noté.
func interagir(id_entite: String, id_action: String, id_indice: String, etat: EtatJeu) -> bool:
	interagi.emit(id_entite, id_action)
	if id_indice == "":
		return false
	if etat.ajouter_indice(id_indice):
		indice_note.emit(id_indice)
		return true
	return false


func interagir_avec(objet: Interactif, etat: EtatJeu) -> bool:
	return interagir(objet.id_entite, objet.id_action, objet.id_indice, etat)
