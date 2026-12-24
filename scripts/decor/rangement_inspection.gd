class_name RangementInspection
extends Node3D
## Les trois objets de l'inspection de Kranz (M02.40, S09) au baraquement 6, et leurs places.
## Pour chaque id de QueteM02.OBJETS_INSPECTION, tools/construire_camp.gd pose deux enfants :
## - « <id> » : l'objet là où il traîne (modèle et Interactif « prendre ») ;
## - « place_<id> » : sa place réglementaire : étiquette écrite (toujours là), « Silhouette » (le même
##   objet en fantôme, pendant l'inspection), « Range » (l'objet rangé) et Interactif « poser »
##   (large volume d'accroche, pour viser facilement au PC comme au rayon de la VR).
## Ce script ne fait que montrer, cacher, activer ou couper, selon la partie et l'objet tenu en main.


func _ready() -> void:
	Jeu.en_main_change.connect(func(_id: String) -> void: maj())
	Jeu.objectif_change.connect(func(_t: String) -> void: maj())
	Jeu.etat_remplace.connect(maj)
	maj()


func maj() -> void:
	var etat := Jeu.etat
	var inspection := QueteM02.inspection_en_cours(etat)
	for id: String in QueteM02.OBJETS_INSPECTION:
		var range := QueteM02.est_range(etat, id)
		var tenu := Jeu.en_main == id
		var objet := get_node_or_null(id) as Node3D
		if objet:
			objet.visible = not range and not tenu
			_activer(objet, not range and not tenu)
		var place := get_node_or_null("place_" + id) as Node3D
		if place:
			_montrer(place, "Range", range)
			_montrer(place, "Silhouette", inspection and not range)
			_activer(place, inspection and not range)


static func _montrer(parent: Node, nom: String, oui: bool) -> void:
	var n := parent.get_node_or_null(nom) as Node3D
	if n:
		n.visible = oui


static func _activer(parent: Node, oui: bool) -> void:
	for c in parent.get_children():
		if c is Interactif:
			(c as Interactif).actif = oui
