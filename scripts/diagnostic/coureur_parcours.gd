class_name CoureurParcours
extends Node
## Fait suivre au joueur un parcours de mesure (ParcoursMesure) : sauts, crans de regard, passages.
##
## L'horloge du parcours avance image par image, sauf pendant une pause (casque retiré, menu) et un
## rechargement (menu puis reprise) : chaque événement du programme arrive au même instant du
## parcours, quelle que soit la vitesse de la machine. Pendant le parcours, le joueur ne répond plus
## aux commandes (« ne touchez à rien »).

## Le parcours est fini (durée atteinte).
signal termine
## Un passage du programme vient d'être pris (« sortie », « trappe », « point_sur », « menu »).
signal passage(nom: String)

var id := ""
var duree := ParcoursMesure.DUREE
## Horloge du parcours (s), hors pauses et rechargements.
var temps := 0.0
var en_cours := false
## Niveau où court le joueur (remplacé après un rechargement).
var scene: Node
## Rechargement « menu puis reprise », fourni par le diagnostic (coroutine) ; sans lui, rien.
var recharger: Callable
## Vrai : avancer() n'est appelé que de l'extérieur (tests).
var manuel := false

var _programme: Dictionary
var _indice := 0
var _boucle := 0
var _occupe := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Pose le joueur au départ du parcours, sans le lancer.
func preparer(niveau: Node, id_parcours: String, duree_parcours := ParcoursMesure.DUREE) -> void:
	scene = niveau
	id = id_parcours
	duree = duree_parcours
	_programme = ParcoursMesure.programme(id)
	temps = 0.0
	_indice = 0
	_boucle = 0
	_tenir_joueur(true)
	var depart: Dictionary = _programme.evenements[0]
	poser(depart.pos, depart.lacet, false)


func lancer() -> void:
	en_cours = true


## Rend la main au joueur (fin du parcours ou interruption).
func arreter() -> void:
	en_cours = false
	_tenir_joueur(false)


func _process(delta: float) -> void:
	if not manuel and en_cours and not get_tree().paused:
		avancer(delta)


func avancer(delta: float) -> void:
	if not en_cours or _occupe:
		return
	temps += delta
	while en_cours and not _occupe:
		var evts: Array = _programme.evenements
		var e: Dictionary = evts[_indice]
		var t: float = e.t + _boucle * float(_programme.duree_boucle)
		if t > temps or t >= duree:
			break
		_indice += 1
		if _indice >= evts.size():
			_indice = 0
			_boucle += 1
		_executer(e)
	if en_cours and not _occupe and temps >= duree:
		arreter()
		termine.emit()


func _executer(e: Dictionary) -> void:
	if e.type == "poser":
		poser(e.pos, e.lacet, e.saut)
		return
	passage.emit(e.nom)
	match String(e.nom):
		"sortie", "trappe":
			var objet := scene.find_child("exit_service" if e.nom == "sortie" else "hatch_service", true, false)
			if objet is Interactif:
				Jeu.interagir_avec(objet)
		"point_sur":
			scene.ramener_au_point_sur()
		"menu":
			if recharger.is_valid():
				_occupe = true
				await recharger.call()
				var nouvelle := get_tree().current_scene
				if nouvelle != null and nouvelle.get("joueur") != null:
					scene = nouvelle
				_tenir_joueur(true)
				_occupe = false
	# Le jeu a posé le joueur ; on le recale exactement sur le programme (même regard à chaque mesure).
	poser(e.pos, e.lacet, false)


## Pose le joueur (pieds sur le sol trouvé sous le point), regard horizontal dans la direction lacet.
## Saut en VR : comme la téléportation du jeu (même signal, même bref fondu).
func poser(pos: Vector3, lacet: float, saut: bool) -> void:
	var joueur := _joueur()
	if joueur == null:
		return
	var p := sol_sous(pos, joueur)
	if saut and joueur.has_method("teleporter_vers"):
		joueur.teleporter_vers(p)
	else:
		joueur.global_position = p
	joueur.rotation = Vector3(0.0, deg_to_rad(lacet), 0.0)
	if joueur is CharacterBody3D:
		(joueur as CharacterBody3D).velocity = Vector3.ZERO
	if joueur.has_method("recaler_regard"):
		joueur.recaler_regard()


## Sol sous un point du parcours : premier obstacle fixe touché en descendant depuis 1,2 m au-dessus
## (marches de l'escalier, plancher) ; à défaut, le point lui-même.
func sol_sous(pos: Vector3, joueur: Node3D = null) -> Vector3:
	var espace := (scene as Node3D).get_world_3d().direct_space_state if scene is Node3D else null
	if espace == null:
		return pos
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 1.2, pos + Vector3.DOWN * 1.5)
	q.collide_with_areas = false
	if joueur is CollisionObject3D:
		q.exclude = [(joueur as CollisionObject3D).get_rid()]
	var hit := espace.intersect_ray(q)
	return hit.position if not hit.is_empty() else pos


func _joueur() -> Node3D:
	return scene.get("joueur") as Node3D if is_instance_valid(scene) else null


## Pendant le parcours, le joueur ne marche, ne tourne ni n'examine plus par lui-même.
func _tenir_joueur(tenu: bool) -> void:
	var joueur := _joueur()
	if joueur == null:
		return
	joueur.set_physics_process(not tenu)
	joueur.set_process_unhandled_input(not tenu)
