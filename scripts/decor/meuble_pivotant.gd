class_name MeublePivotant
extends Node3D
## L'étagère du baraquement 6 (P02, entité « cabinet_pivot ») : ce nœud est sa charnière.
## Fermée ou ouverte selon la partie au chargement (sans animation, QueteM02.passage_ferme) : fermée
## avant P02, ouverte ensuite, refermée pendant l'inspection de Kranz (passage_referme) puis rouverte
## après la visite. Chaque changement se fait par un quart de tour lent (Jeu.base_ouverte, puis à
## chaque progrès de la partie).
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
## Grondement du meuble qui pivote, puis butée (sons « meuble » et « meuble_fin »).
var _son: AudioStreamPlayer3D


func _ready() -> void:
	_son = AudioStreamPlayer3D.new()
	_son.name = "Son"
	_son.bus = BanqueSons.BUS_EFFETS
	_son.unit_size = 2.0
	_son.max_db = 0.0
	_son.position = Vector3(0, 1.0, 0)
	add_child(_son)
	for f in find_children("*", "CollisionShape3D", true, false):
		if f.get_parent() is StaticBody3D:
			_formes.append(f)
	Jeu.base_ouverte.connect(_sur_changement)
	Jeu.objectif_change.connect(func(_t: String) -> void: _sur_changement())
	Jeu.etat_remplace.connect(appliquer_etat)
	appliquer_etat()


## Angle voulu pour l'état de la partie.
func angle_voulu() -> float:
	return angle_ferme if QueteM02.passage_ferme(Jeu.etat) else angle_ouvert


## Pose fermée ou ouverte selon l'état de la partie, tout de suite.
func appliquer_etat() -> void:
	if _tween:
		_tween.kill()
	_attente = -1.0
	set_process(false)
	rotation_degrees.y = angle_voulu()
	_collision(true)


func est_ouvert() -> bool:
	return is_equal_approx(rotation_degrees.y, angle_ouvert)


func est_ferme() -> bool:
	return is_equal_approx(rotation_degrees.y, angle_ferme)


func en_mouvement() -> bool:
	return _attente >= 0.0 or (_tween != null and _tween.is_running())


## La partie a avancé : si l'étagère n'est pas comme elle devrait, elle pivote (après avoir attendu
## que le joueur sorte de sa course).
func _sur_changement() -> void:
	if en_mouvement() or is_equal_approx(rotation_degrees.y, angle_voulu()):
		return
	_attente = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_attente += delta
	if _attente < ATTENTE_MAX and joueur_dans_la_course():
		return
	_attente = -1.0
	set_process(false)
	pivoter(angle_voulu())


## Quart de tour lent vers cible (par défaut : ouverte).
func pivoter(cible: float = NAN) -> void:
	if is_nan(cible):
		cible = angle_ouvert
	_collision(false)
	_jouer("meuble")
	_tween = create_tween()
	_tween.tween_property(self, "rotation_degrees:y", cible, duree).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_fin_pivot)


func _fin_pivot() -> void:
	_collision(true)
	_jouer("meuble_fin")
	# La partie a pu changer pendant le mouvement (ex. visite finie juste après la fermeture).
	_sur_changement()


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


func _jouer(id: String) -> void:
	if _son and _son.is_inside_tree():
		_son.stream = BanqueSons.flux(id)
		_son.play()
		get_tree().call_group(BanqueSons.GROUPE_SOUS_TITRES, "sous_titrer", id, global_position)
