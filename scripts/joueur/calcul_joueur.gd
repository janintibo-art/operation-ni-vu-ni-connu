class_name CalculJoueur
extends RefCounted
## Calculs du joueur PC, sans scène : testables avec GUT.
## Pas de roulis de caméra (confort, doc 05).

const TANGAGE_MAX := deg_to_rad(85.0)


## Direction de marche dans le monde à partir de l'entrée 2D
## (x = droite, y = arrière, comme Input.get_vector) et du lacet du corps.
static func direction_monde(entree: Vector2, lacet: float) -> Vector3:
	if entree.length() > 1.0:
		entree = entree.normalized()
	var locale := Vector3(entree.x, 0.0, entree.y)
	return locale.rotated(Vector3.UP, lacet)


## Nouveau (lacet, tangage) après un mouvement de regard en radians.
## Le tangage est borné pour ne jamais passer la tête à l'envers.
static func appliquer_regard(lacet: float, tangage: float, delta_regard: Vector2) -> Vector2:
	var nouveau_lacet := wrapf(lacet - delta_regard.x, -PI, PI)
	var nouveau_tangage := clampf(tangage - delta_regard.y, -TANGAGE_MAX, TANGAGE_MAX)
	return Vector2(nouveau_lacet, nouveau_tangage)


## Vitesse horizontale amortie vers la cible.
static func vitesse_horizontale(actuelle: Vector3, cible: Vector3, acceleration: float, delta: float) -> Vector3:
	var h := Vector3(actuelle.x, 0.0, actuelle.z)
	return h.move_toward(Vector3(cible.x, 0.0, cible.z), acceleration * delta)
