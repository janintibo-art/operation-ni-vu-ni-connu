extends Node
## Autoload « Jeu » : état de la partie et services partagés par PC et VR.

signal indice_note(id_indice: String)

var etat := EtatJeu.new()
var donnees := DonneesJeu.charger()
var interactions := ServiceInteraction.new()


func _ready() -> void:
	for e in donnees.erreurs:
		push_warning("Données : " + e)
	interactions.indice_note.connect(func(id: String) -> void: indice_note.emit(id))


func interagir_avec(objet: Interactif) -> bool:
	return interactions.interagir_avec(objet, etat)
