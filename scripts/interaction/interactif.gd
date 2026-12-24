class_name Interactif
extends Area3D
## Objet qu'on peut viser et utiliser (PC : regard + E / bouton A ;
## VR : rayon de la main droite + gâchette).
## Placé sur la couche de collision 2, sans surveiller les autres corps.

const COUCHE := 2

## Identifiant stable de l'entité (ex. "notice_assignment").
@export var id_entite := ""
## Action envoyée au service (ex. "examiner").
@export var id_action := "examiner"
## Texte affiché quand on vise l'objet.
@export var libelle := "Examiner"
## Indice noté au carnet, ou vide.
@export var id_indice := ""

## Faux : l'objet ne se vise plus (ex. une place de l'inspection déjà occupée, un objet rangé).
var actif := true:
	set(v):
		actif = v
		collision_layer = COUCHE if v else 0


func _ready() -> void:
	collision_layer = COUCHE if actif else 0
	collision_mask = 0
	monitoring = false
	monitorable = true
