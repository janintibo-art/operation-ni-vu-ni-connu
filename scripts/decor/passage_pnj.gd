class_name PassagePnj
extends Node3D
## Un PNJ passe une seule fois, quand un drapeau tombe : il apparaît au premier point, marche de point
## en point, s'arrête au point « arret » le temps de ses répliques, puis rejoint le dernier point, qui
## devient son poste (on peut alors lui parler). Les répliques passent en notifications : le joueur
## garde la main et peut partir sans attendre la fin de la scène ; trop loin, il ne les entend pas.
## La scène attend que le joueur ait fini sa conversation pour commencer. Le drapeau « drapeau_vu » est
## posé au départ : une partie rechargée retrouve le PNJ à son poste, sans rejouer la scène. Avant le
## drapeau, le PNJ est caché, ne bloque pas le passage et on ne peut pas lui parler.
## M03 (S13) : après P03, le colonel von Kessel sort de l'administration, se vante près de la table de
## Pappel, qui lui répond, puis va se poster devant la porte de l'administration.
## Un PNJ à modèle 3D (AnimationRepos) marche avec son animation Walking (AnimationRepos.mener) ; une
## silhouette se dandine.

## Le PNJ (StaticBody3D de FabriquePersonnage).
@export var pnj: NodePath
@export var drapeau := "HN01"
@export var drapeau_vu := "kessel_passe"
## Points de passage, dans le repère du parent du PNJ ; il regarde dans le sens de sa marche.
@export var points: PackedVector3Array = []
## Rang du point où il s'arrête pour ses répliques (0 : dès son apparition).
@export var arret := 1
## Caps (degrés, comme rotation.y du PNJ) pendant les répliques, puis à son poste.
@export var cap_arret := 0.0
@export var cap_poste := 0.0
@export var repliques: PackedStringArray = []
## Délai entre deux répliques, et après la dernière (s).
@export var intervalle := 3.5
## Vitesse de marche (m/s).
@export var allure := 0.9
## Au-delà de cette distance (m) entre la caméra et le PNJ, ses répliques ne s'affichent pas.
@export var portee := 18.0

enum Phase { CACHE, ATTENTE, MARCHE, PAROLE, POSTE }

## Dandinement d'une silhouette qui n'a pas d'animation de marche : hauteur (m), pas par seconde.
const DANDINEMENT := 0.035
const CADENCE := 1.8
## Distance (m) en dessous de laquelle le joueur planté devant lui le fait attendre.
const GENE := 0.8

var phase := Phase.CACHE
var _pnj: Node3D
var _couche_corps := 1
var _point := 0
var _a_parle := false
var _replique := 0
var _attente := 0.0
var _temps := 0.0


func _ready() -> void:
	_pnj = get_node_or_null(pnj) as Node3D
	if _pnj == null or points.size() < 2:
		push_warning("PassagePnj : PNJ ou points manquants (%s)" % pnj)
		_pnj = null
		return
	if _pnj is CollisionObject3D:
		_couche_corps = (_pnj as CollisionObject3D).collision_layer
	Jeu.objectif_change.connect(func(_t: String) -> void: appliquer_etat())
	Jeu.etat_remplace.connect(func() -> void:
		phase = Phase.CACHE
		appliquer_etat())
	appliquer_etat()


func _process(delta: float) -> void:
	avancer_temps(delta)


## Place le PNJ selon l'état de la partie, sans interrompre une scène en cours.
func appliquer_etat() -> void:
	if _pnj == null:
		return
	if not Jeu.etat.a_drapeau(drapeau):
		phase = Phase.CACHE
		_montrer(false)
		return
	if phase in [Phase.MARCHE, Phase.PAROLE, Phase.POSTE]:
		return
	if Jeu.etat.a_drapeau(drapeau_vu):
		_prendre_poste()
	else:
		phase = Phase.ATTENTE
		_montrer(false)


## Fait avancer la scène de delta secondes (à chaque image ; les tests l'appellent directement).
func avancer_temps(delta: float) -> void:
	if _pnj == null:
		return
	match phase:
		Phase.ATTENTE:
			if not Jeu.en_conversation():
				_commencer()
		Phase.MARCHE:
			_marcher(delta)
		Phase.PAROLE:
			_attente -= delta
			if _attente <= 0.0:
				if _replique < repliques.size():
					_dire(repliques[_replique])
					_replique += 1
					_attente = intervalle
				else:
					_a_parle = true
					_suivant()


func _commencer() -> void:
	Jeu.etat.definir_drapeau(drapeau_vu)
	_point = 0
	_a_parle = false
	_replique = 0
	_temps = 0.0
	_pnj.position = points[0]
	var dir := points[1] - points[0]
	_pnj.rotation.y = atan2(-dir.x, -dir.z)
	_montrer(true)
	phase = Phase.MARCHE
	_arrive()


func _marcher(delta: float) -> void:
	var but := points[_point]
	var depuis := Vector3(_pnj.position.x, but.y, _pnj.position.z)
	var vers := but - depuis
	if _gene_par_le_joueur(vers):
		return
	_temps += delta
	var pas := allure * delta
	if vers.length() <= pas:
		_pnj.position = but
		_arrive()
		return
	var dir := vers.normalized()
	_pnj.rotation.y = atan2(-dir.x, -dir.z)
	var p := depuis + dir * pas
	var vie := _pnj.get_node_or_null("AnimationRepos")
	if vie == null:
		p.y = but.y + DANDINEMENT * absf(sin(_temps * PI * CADENCE))
	else:
		vie.mener(allure)
	_pnj.position = p


## Arrivé au point _point : s'y arrêter pour parler, rejoindre le suivant, ou prendre son poste.
func _arrive() -> void:
	if _point == arret and not _a_parle:
		phase = Phase.PAROLE
		_pnj.rotation.y = deg_to_rad(cap_arret)
		_arreter_marche()
		_attente = 0.0
		return
	_suivant()


func _suivant() -> void:
	if _point >= points.size() - 1:
		_prendre_poste()
		return
	_point += 1
	phase = Phase.MARCHE


func _prendre_poste() -> void:
	phase = Phase.POSTE
	_pnj.position = points[points.size() - 1]
	_pnj.rotation.y = deg_to_rad(cap_poste)
	_arreter_marche()
	_montrer(true, true)


## Visible ou caché (sans collision) ; on ne peut lui parler qu'à son poste.
func _montrer(oui: bool, parler := false) -> void:
	_pnj.visible = oui
	if _pnj is CollisionObject3D:
		(_pnj as CollisionObject3D).collision_layer = _couche_corps if oui else 0
	for i: Interactif in _pnj.find_children("*", "Interactif", true, false):
		i.actif = parler


func _dire(texte: String) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(_pnj.global_position) <= portee:
		Jeu.message.emit(texte)


## Le joueur se tient juste devant lui : il attend qu'il s'écarte, comme les PNJ qui font les cent pas.
func _gene_par_le_joueur(vers: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or vers.length() < 0.01:
		return false
	var d := cam.global_position - _pnj.global_position
	d.y = 0.0
	var gene := d.length() < GENE and d.dot(vers.normalized()) > 0.0
	if gene:
		_arreter_marche()
	return gene


## Fin de marche : le modèle 3D reprend son Idle, au cap qu'on vient de lui donner.
func _arreter_marche() -> void:
	var vie := _pnj.get_node_or_null("AnimationRepos")
	if vie:
		vie.mener(0.0)
