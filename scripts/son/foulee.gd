class_name Foulee
extends RefCounted
## Cadence des pas : compte la distance parcourue au sol et dit quand un pas tombe. Sert au joueur
## (PC et stick de la VR : le corps qui se déplace, pas la tête qui bouge dans la pièce) et aux PNJ.

## Distance entre deux pas (m). Joueur : 3 m/s au PC, d'où une grande foulée ; PNJ : pas de marche.
var longueur := 1.1
## Au-delà, ce n'est pas un pas mais un déplacement imposé (passage, point sûr) : on repart de zéro.
var saut_max := 1.5
var _parcouru := 0.0
var _derniere := Vector3.INF


func _init(longueur_pas := 1.1) -> void:
	longueur = longueur_pas
	_parcouru = longueur * 0.6


## Nouvelle position du corps ; vrai si un pas tombe maintenant. En l'air, rien ne compte.
func avancer(position: Vector3, au_sol: bool) -> bool:
	if _derniere == Vector3.INF:
		_derniere = position
		return false
	var d := Vector2(position.x - _derniere.x, position.z - _derniere.z).length()
	_derniere = position
	if d > saut_max:
		_parcouru = longueur * 0.6
		return false
	if not au_sol:
		return false
	if d < 0.0005:
		# Arrêté : le prochain départ fait entendre son premier pas assez vite.
		_parcouru = maxf(_parcouru, longueur * 0.6)
		return false
	_parcouru += d
	if _parcouru >= longueur:
		_parcouru = fmod(_parcouru, longueur)
		return true
	return false
