class_name ZoneJeu
extends Area3D
## Zone qui prévient le jeu quand le joueur y entre (ex. « barracks_06 »).
## Surveille la couche 1 (corps des joueurs PC et VR).

@export var id_zone := ""


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_sur_entree)


func _sur_entree(corps: Node3D) -> void:
	if corps is JoueurPC or corps is JoueurVR:
		Jeu.entrer_zone(id_zone)
