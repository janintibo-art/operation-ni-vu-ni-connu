class_name AnimationRepos
extends Node
## Joue en boucle l'animation « Idle » du modèle 3D du personnage parent,
## avec un décalage aléatoire pour que les personnages ne respirent pas ensemble.

const ANIMATION := "Idle"


func _ready() -> void:
	var lecteur := trouver_lecteur(get_parent())
	if lecteur == null or not lecteur.has_animation(ANIMATION):
		return
	lecteur.get_animation(ANIMATION).loop_mode = Animation.LOOP_LINEAR
	lecteur.play(ANIMATION)
	lecteur.seek(randf() * lecteur.current_animation_length, true)


static func trouver_lecteur(racine: Node) -> AnimationPlayer:
	if racine == null:
		return null
	return racine.find_child("AnimationPlayer", true, false) as AnimationPlayer
