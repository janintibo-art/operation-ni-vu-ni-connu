class_name SurchargeMateriau
extends Node3D
## Pose un matériau sur tous les maillages d'un modèle importé (relief, flaques du lot 6).
## Fait au lancement : un outil qui génère une scène ne peut pas enregistrer de réglage à
## l'intérieur d'un glTF instancié (voir CONTEXTE.md).

@export var materiau: Material
@export var ombre := true


func _ready() -> void:
	appliquer(self, materiau, ombre)


static func appliquer(n: Node, mat: Material, avec_ombre: bool) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat
		if not avec_ombre:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
