class_name RotationParCrans
extends RefCounted
## Rotation par crans (snap turn) : un cran par poussée du stick.
## Il faut relâcher le stick avant le cran suivant (confort VR).

var angle_cran_degres := 30.0
var seuil_declenchement := 0.6
var seuil_relache := 0.3

var _arme := true


## Renvoie l'angle à appliquer en radians (négatif = vers la droite), ou 0.
func mettre_a_jour(x: float) -> float:
	if absf(x) < seuil_relache:
		_arme = true
		return 0.0
	if _arme and absf(x) >= seuil_declenchement:
		_arme = false
		return -signf(x) * deg_to_rad(angle_cran_degres)
	return 0.0
