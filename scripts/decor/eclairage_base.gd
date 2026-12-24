class_name EclairageBase
extends Node3D
## La Taupinière, sous le baraquement 6. Ses lampes n'éclairent que la couche COUCHE : tout ce qui
## est sous ce nœud y est mis (et seulement là, pour que le soleil, dont le masque l'exclut, ne
## traverse pas le sol), ainsi que le joueur tant qu'il est dans la zone de la base.
## Sans cela, les lampes de la cave éclaireraient la cour à travers la terre.

const COUCHE := 2

## Zone (Area3D) où le joueur reçoit aussi la lumière des lampes de la base.
@export var zone: NodePath


func _ready() -> void:
	for v in find_children("*", "GeometryInstance3D", true, false):
		v.layers = COUCHE
	var a := get_node_or_null(zone) as Area3D
	if a:
		a.body_entered.connect(_marquer.bind(true))
		a.body_exited.connect(_marquer.bind(false))


func _marquer(corps: Node, dedans: bool) -> void:
	if not corps is CharacterBody3D:
		return
	for v in corps.find_children("*", "GeometryInstance3D", true, false):
		v.layers = (v.layers | COUCHE) if dedans else (v.layers & ~COUCHE)
