class_name Teleportation
extends RefCounted
## Téléportation VR (doc 05 et recette T03 : « téléportation sur surfaces valides », « aucune traversée
## de mur ni chute »). Un arc part de la main et retombe sur le décor. Le point touché n'est valide que
## si l'on pourrait y aller à pied : un sol presque plat, à portée, et un trajet en ligne droite où le sol
## ne monte ni ne descend jamais de plus d'une petite marche entre deux échantillons, sans rien heurter à
## hauteur de corps (mur, porte fermée, fenêtre, clôture, table, lit, banc, personnage). Donc pas de toit,
## pas de dessus de table, pas de pièce fermée vue par la fenêtre, pas de saut dans le vide.

## Vitesse de départ de l'arc (m/s) : avec la gravité, il porte à 5 m environ, main à hauteur de taille.
const VITESSE_ARC := 7.0
const GRAVITE := 9.8
## Temps entre deux points de l'arc (s) et nombre de points au plus.
const PAS_ARC := 0.025
const POINTS_ARC := 64
## Distance horizontale la plus longue d'un saut (m).
const PORTEE := 6.0
## Sol où l'on peut arriver ou passer : normale.y d'au moins 0,7 (45°, l'escalier de la base fait 41°).
const SOL_MIN := 0.7
## Différence de hauteur la plus grande entre deux échantillons du trajet : un seuil de porte, pas un banc.
const MARCHE := 0.25
## Écart entre deux échantillons du trajet (m), plus petit que le diamètre du corps vérifié.
const PAS_TRAJET := 0.2
## Corps vérifié à chaque échantillon : une capsule de MARCHE au-dessus du sol jusqu'à HAUT_CORPS.
const RAYON_CORPS := 0.28
const HAUT_CORPS := 1.65
## Couche des collisions du décor et des personnages.
const MASQUE := 1
## Un rayon qui tombe pile sur l'arête commune de deux boîtes peut ne toucher ni l'une ni l'autre :
## on réessaie à 2 cm autour avant de conclure qu'il n'y a pas de sol.
const DECALAGES := [Vector2.ZERO, Vector2(0.02, 0), Vector2(-0.02, 0), Vector2(0, 0.02), Vector2(0, -0.02)]

## L'arc, pour l'affichage (le dernier point est celui où il touche le décor, s'il le touche).
var points := PackedVector3Array()
var touche := false
var point := Vector3.ZERO
var normale := Vector3.UP
var valide := false
## Pourquoi le point n'est pas valide (tests, diagnostic) ; vide s'il l'est.
var raison := ""

var _corps := CapsuleShape3D.new()


func _init() -> void:
	_corps.radius = RAYON_CORPS
	_corps.height = HAUT_CORPS - MARCHE


## Tire l'arc depuis origine (la main) dans direction, puis vérifie l'arrivée pour un joueur dont les
## pieds sont en pieds. exclure : RID à ignorer (le corps du joueur). Renvoie valide.
func viser(espace: PhysicsDirectSpaceState3D, origine: Vector3, direction: Vector3, pieds: Vector3,
		exclure: Array[RID] = []) -> bool:
	points = PackedVector3Array([origine])
	touche = false
	valide = false
	raison = "l'arc ne touche rien"
	var vitesse := direction.normalized() * VITESSE_ARC
	var p := origine
	for i in POINTS_ARC:
		var suivant := p + vitesse * PAS_ARC
		vitesse.y -= GRAVITE * PAS_ARC
		var r := espace.intersect_ray(PhysicsRayQueryParameters3D.create(p, suivant, MASQUE, exclure))
		if not r.is_empty():
			touche = true
			point = r.position
			normale = r.normal
			points.append(point)
			break
		points.append(suivant)
		p = suivant
	if touche:
		raison = verifier(espace, pieds, point, normale, exclure)
		valide = raison.is_empty()
	return valide


## Vérifie une arrivée (point du sol et sa normale) depuis pieds : "" si elle est bonne, sinon la raison.
func verifier(espace: PhysicsDirectSpaceState3D, pieds: Vector3, arrivee: Vector3, n: Vector3,
		exclure: Array[RID] = []) -> String:
	if n.y < SOL_MIN:
		return "pas un sol"
	var trajet := Vector2(arrivee.x - pieds.x, arrivee.z - pieds.z)
	if trajet.length() > PORTEE:
		return "trop loin"
	var echantillons := maxi(1, ceili(trajet.length() / PAS_TRAJET))
	var sol := pieds.y
	var corps := PhysicsShapeQueryParameters3D.new()
	corps.shape = _corps
	corps.collision_mask = MASQUE
	corps.exclude = exclure
	for i in echantillons + 1:
		var xz := Vector2(pieds.x, pieds.z) + trajet * (float(i) / echantillons)
		var r := _sol_sous(espace, xz, sol, exclure)
		if r.is_empty():
			return "trou ou marche trop haute"
		if r.normal.y < SOL_MIN:
			return "pente trop forte"
		sol = r.position.y
		corps.transform = Transform3D(Basis(), Vector3(xz.x, sol + MARCHE + _corps.height / 2.0, xz.y))
		if not espace.intersect_shape(corps, 1).is_empty():
			return "obstacle"
	# Le trajet arrive bien au sol visé (pas sous un toit ou une table que l'arc aurait touchés).
	if absf(sol - arrivee.y) > 0.05:
		return "pas le même sol"
	return ""


## Le sol sous xz, à une marche près au-dessus ou au-dessous de sol (résultat d'intersect_ray, ou vide).
func _sol_sous(espace: PhysicsDirectSpaceState3D, xz: Vector2, sol: float, exclure: Array[RID]) -> Dictionary:
	for d: Vector2 in DECALAGES:
		var haut := Vector3(xz.x + d.x, sol + MARCHE + 0.05, xz.y + d.y)
		var bas := Vector3(xz.x + d.x, sol - MARCHE - 0.05, xz.y + d.y)
		var r := espace.intersect_ray(PhysicsRayQueryParameters3D.create(haut, bas, MASQUE, exclure))
		if not r.is_empty():
			return r
	return {}
