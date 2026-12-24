class_name MeublePivotant
extends Node3D
## L'étagère du baraquement 6 (P02, entité « cabinet_pivot ») : ce nœud est sa charnière.
## Fermée ou ouverte selon « base_open » au chargement (sans animation) ; elle pivote d'un quart
## de tour, lentement, quand Jeu.base_ouverte arrive (une seule fois par partie).
## Pendant le mouvement sa collision est coupée : elle ne pousse jamais le joueur. Si le joueur se
## tient dans sa course, elle attend qu'il s'écarte (au plus ATTENTE_MAX secondes).

const ATTENTE_MAX := 8.0

## Lacet (degrés) de l'étagère fermée, puis ouverte.
@export var angle_ferme := 90.0
@export var angle_ouvert := 180.0
## Durée du pivotement (s).
@export var duree := 4.0
## Rayon balayé par l'étagère autour de la charnière (m), coin arrière compris.
@export var rayon_course := 1.55

var _formes: Array[CollisionShape3D] = []
var _attente := -1.0
var _tween: Tween


func _ready() -> void:
	for f in find_children("*", "CollisionShape3D", true, false):
		if f.get_parent() is StaticBody3D:
			_formes.append(f)
	Jeu.base_ouverte.connect(_sur_ouverture)
	Jeu.etat_remplace.connect(appliquer_etat)
	appliquer_etat()


## Pose fermée ou ouverte selon l'état de la partie, tout de suite.
func appliquer_etat() -> void:
	if _tween:
		_tween.kill()
	_attente = -1.0
	set_process(false)
	rotation_degrees.y = angle_ouvert if Jeu.etat.a_drapeau("base_open") else angle_ferme
	_collision(true)


func est_ouvert() -> bool:
	return is_equal_approx(rotation_degrees.y, angle_ouvert)


func en_mouvement() -> bool:
	return _attente >= 0.0 or (_tween != null and _tween.is_running())


func _sur_ouverture() -> void:
	if est_ouvert() or en_mouvement():
		return
	_attente = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_attente += delta
	if _attente < ATTENTE_MAX and joueur_dans_la_course():
		return
	_attente = -1.0
	set_process(false)
	pivoter()


func pivoter() -> void:
	_collision(false)
	_tween = create_tween()
	_tween.tween_property(self, "rotation_degrees:y", angle_ouvert, duree).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_collision.bind(true))


## Le joueur (PC ou VR) se tient-il là où l'étagère va passer ?
func joueur_dans_la_course() -> bool:
	var j := _joueur()
	if j == null:
		return false
	# Repère de la charnière, étagère fermée : elle s'étend vers -x et pivote vers +z (côté chambrée).
	var base := Basis(Vector3.UP, deg_to_rad(angle_ferme))
	var p := base.inverse() * (j.global_position - global_position)
	p.y = 0.0
	return p.z > -0.35 and p.x < 0.35 and p.length() < rayon_course + 0.35


func _joueur() -> Node3D:
	var n := get_parent()
	while n != null:
		if "joueur" in n and n.joueur is Node3D:
			return n.joueur
		n = n.get_parent()
	return null


func _collision(active: bool) -> void:
	for f in _formes:
		f.set_deferred("disabled", not active)
