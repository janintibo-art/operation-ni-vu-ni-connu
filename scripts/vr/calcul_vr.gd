class_name CalculVR
extends RefCounted
## Calculs du joueur VR, sans casque : testables avec GUT.

const ZONE_MORTE := 0.2


## Applique une zone morte radiale et remet l'échelle à 0..1.
static func zone_morte(v: Vector2, seuil: float = ZONE_MORTE) -> Vector2:
	var l := v.length()
	if l <= seuil:
		return Vector2.ZERO
	var echelle := minf((l - seuil) / (1.0 - seuil), 1.0)
	return v / l * echelle


## Direction de marche dans le monde depuis le stick OpenXR
## (y positif = vers l'avant) et le lacet de la tête.
static func direction_depuis_stick(stick: Vector2, lacet_tete: float) -> Vector3:
	var s := zone_morte(stick)
	return CalculJoueur.direction_monde(Vector2(s.x, -s.y), lacet_tete)


## Lacet (rotation autour de Y) d'une base, sans tenir compte du tangage.
static func lacet_de(base: Basis) -> float:
	var avant := -base.z
	avant.y = 0.0
	if avant.length() < 0.001:
		return 0.0
	return atan2(-avant.x, -avant.z)
