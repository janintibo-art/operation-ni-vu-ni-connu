class_name AnimationRepos
extends Node
## Vie d'un PNJ à modèle 3D (nœud enfant du personnage, posé par FabriquePersonnage).
##
## - Repos : l'animation Idle tourne en boucle (vitesse et départ propres à chacun),
##   entrecoupée de gestes tirés au hasard dans la liste du personnage
##   (data/personnages.json « gestes », animations de Gestes / data/gestes.json,
##   ou animations du GLB lui-même portant ce nom, par exemple venues de Meshy).
## - Regard : la tête suit la caméra du joueur (PC ou casque) quand il est proche
##   et devant le personnage (LookAtModifier3D, angles limités).
## - Conversation : le personnage se tourne vers le joueur et ponctue ses répliques
##   de gestes de parole (« gestes_parole ») ; « Oui… » fait hocher, « Non… » secouer la tête.
## - Trajet : s'il a des points de passage, il marche de l'un à l'autre (animation Walking,
##   cadence réglée sur sa vitesse pour que les pieds ne glissent pas) et s'y arrête un moment.
##   Il s'arrête aussi quand le joueur lui parle ou se met en travers de son chemin.
## - Visage (modèles qui ont les formes de tools/blender/visage_meshy.py) : il cligne des yeux,
##   remue la bouche le temps de ses répliques, et ses gestes ou ses questions changent son
##   expression (« visage » des gestes dans data/gestes.json).
## - Mené : un autre script le déplace (PassagePnj, le passage du colonel von Kessel) ; il ne fait
##   que marcher à la cadence demandée (mener(vitesse)), puis reprend sa vie au cap où on l'a laissé.

const ANIMATION := "Idle"
const MARCHE := "Walking"
## Fondu entre deux animations (s).
const FONDU := 0.45
## Distance (m) en dessous de laquelle le regard suit le joueur.
const PORTEE_REGARD := 4.5
## Demi-angle (degrés) du champ dans lequel le joueur doit être pour être suivi du regard.
const CHAMP_REGARD := 75.0
## Vitesse de rotation du corps (degrés par seconde).
const VITESSE_ROTATION := 140.0

## Gestes d'attente (noms de data/gestes.json).
@export var gestes: PackedStringArray = []
## Gestes joués quand le personnage parle.
@export var gestes_parole: PackedStringArray = []
## Nom affiché dans les dialogues (« locuteur »), pour savoir quand il parle.
@export var nom_locuteur := ""
## Attente entre deux gestes (s) : [min, max].
@export var attente_gestes := Vector2(6.0, 14.0)
## Points de passage, dans le repère du parent du personnage. Vide : il reste sur place.
@export var trajet: PackedVector3Array = []
## Cap (degrés, comme rotation.y du personnage) à prendre pendant la pause à chaque point ;
## NAN ou absent : il garde le cap de sa marche.
@export var caps_trajet: PackedFloat32Array = []
## Pause à chaque point (s) : [min, max].
@export var pause_trajet := Vector2(5.0, 12.0)
## Vitesse de marche voulue (m/s).
@export var allure := 1.15
## Vitesse naturelle de l'animation Walking du modèle (m/s, mesurée sur les pieds).
@export var vitesse_walking := 2.1
## La tête suit le joueur.
@export var regard := true
## Os qui suit le joueur du regard ; vide : la tête d'un squelette Mixamo (Gestes.PREFIXE_OS + « Head »).
## L'oie M. Piston a le sien (« Tete », voir tools/blender/preparer_meshy.py).
@export var os_regard := ""

enum Etat { REPOS, GESTE, MARCHE, MENE }

var etat := Etat.REPOS
var lecteur: AnimationPlayer
var hasard := RandomNumberGenerator.new()
var _corps: Node3D
var _anims_gestes: Dictionary = {}
var _anims_parole: Dictionary = {}
var _vitesse_idle := 1.0
var _prochain_geste := 0.0
var _dernier_geste := ""
var _cap_repos := 0.0
var _point := 0
var _pause := 0.0
## Trajet mis de côté pendant que le personnage est à un autre poste (suspendre_trajet).
var _trajet_garde := PackedVector3Array()
var _parle := false
var _ecoute := false
var _regard_mod: LookAtModifier3D
var _cible_regard: Marker3D
var _poids_regard := 0.0
# Visage : maillage à formes, index des formes, valeurs voulues et actuelles.
var _visage: MeshInstance3D
var _formes := {}
var _expression := {}
var _expression_ligne := {}
var _valeurs := {}
var _prochain_clin := 2.0
var _clin := -1.0
var _parole_reste := 0.0
var _parole_t := 0.0
var _phase := Vector3.ZERO

## Formes de visage reconnues.
const FORMES := ["parler", "cligner", "sourire", "serieux", "sourcils_hauts", "sourcils_fronces", "mecontent"]
## Durée d'un clignement (s).
const CLIN := 0.17


func _ready() -> void:
	_corps = get_parent() as Node3D
	lecteur = trouver_lecteur(_corps)
	if lecteur == null or not lecteur.has_animation(ANIMATION):
		return
	hasard.seed = hash(String(_corps.name)) if _corps else 0
	lecteur.get_animation(ANIMATION).loop_mode = Animation.LOOP_LINEAR
	if lecteur.has_animation(MARCHE):
		lecteur.get_animation(MARCHE).loop_mode = Animation.LOOP_LINEAR
	_vitesse_idle = hasard.randf_range(0.88, 1.08)
	lecteur.speed_scale = _vitesse_idle
	lecteur.play(ANIMATION)
	lecteur.seek(hasard.randf() * lecteur.current_animation_length, true)
	lecteur.animation_finished.connect(_sur_fin_animation)
	# Liste vide : aucun geste (Gestes.installer les installerait tous ; l'oie n'en a pas).
	if not gestes.is_empty():
		for nom in Gestes.installer(lecteur, Array(gestes)):
			_anims_gestes[nom.get_file()] = nom
	if not gestes_parole.is_empty():
		for nom in Gestes.installer(lecteur, Array(gestes_parole)):
			_anims_parole[nom.get_file()] = nom
	# Animations propres au modèle (ex. exportées de Meshy avec le GLB) : un nom de la
	# liste qui existe tel quel dans le lecteur est joué tel quel.
	for g in gestes:
		if lecteur.has_animation(g) and not _anims_gestes.has(g):
			_anims_gestes[g] = g
			lecteur.get_animation(g).loop_mode = Animation.LOOP_NONE
	for g in gestes_parole:
		if lecteur.has_animation(g) and not _anims_parole.has(g):
			_anims_parole[g] = g
			lecteur.get_animation(g).loop_mode = Animation.LOOP_NONE
	_prochain_geste = hasard.randf_range(2.0, attente_gestes.y)
	_cap_repos = _corps.rotation.y if _corps else 0.0
	_pause = hasard.randf_range(1.0, pause_trajet.x)
	if regard:
		_installer_regard()
	_installer_visage()
	var jeu := get_node_or_null("/root/Jeu")
	if jeu and jeu.has_signal("conversation_change"):
		jeu.conversation_change.connect(_sur_conversation)


func _process(delta: float) -> void:
	if lecteur == null or _corps == null:
		return
	var camera := get_viewport().get_camera_3d()
	_mettre_a_jour_regard(camera, delta)
	_mettre_a_jour_visage(delta)
	if _ecoute and camera and etat != Etat.MENE:
		_tourner_vers(camera.global_position, delta)
		if etat == Etat.MARCHE:
			_jouer_repos()
		return
	match etat:
		Etat.MARCHE:
			_marcher(delta, camera)
		Etat.REPOS:
			if not trajet.is_empty():
				_pause -= delta
				if _pause <= 0.0 and etat == Etat.REPOS:
					_partir()
					return
			# Cap du point d'arrêt (ou cap d'origine sans trajet, après une conversation).
			var cap := _cap_repos
			if not trajet.is_empty():
				cap = caps_trajet[_point] if _point < caps_trajet.size() else NAN
				cap = deg_to_rad(cap) if not is_nan(cap) else _corps.rotation.y
			if absf(angle_difference(_corps.rotation.y, cap)) > 0.01:
				_corps.rotation.y = rotate_toward(_corps.rotation.y, cap, deg_to_rad(VITESSE_ROTATION * 0.5) * delta)
			_prochain_geste -= delta
			if _prochain_geste <= 0.0:
				jouer_geste_au_hasard()
		Etat.GESTE, Etat.MENE:
			pass


## Un autre script déplace le personnage (PassagePnj) : vitesse > 0, il joue la marche à cette cadence
## (m/s) sans bouger de lui-même ; 0, il s'arrête et garde, au repos, le cap qu'on lui a donné.
func mener(vitesse: float) -> void:
	if lecteur == null:
		return
	if vitesse <= 0.0:
		if etat == Etat.MENE:
			_jouer_repos()
		recaler_repos()
		return
	if not lecteur.has_animation(MARCHE):
		return
	lecteur.speed_scale = vitesse / maxf(vitesse_walking, 0.1)
	if etat != Etat.MENE:
		etat = Etat.MENE
		lecteur.play(MARCHE, FONDU)


## Le personnage a été posé ailleurs (PostePnj) : son cap de repos devient celui de sa nouvelle place.
func recaler_repos() -> void:
	if _corps:
		_cap_repos = _corps.rotation.y


## Au poste (PostePnj), le personnage ne suit plus son trajet ; de retour à sa place d'origine (le
## premier point du trajet), il le reprend depuis le début. Sans trajet : rien à faire.
func suspendre_trajet(oui: bool) -> void:
	if oui:
		if trajet.is_empty():
			return
		_trajet_garde = trajet
		trajet = PackedVector3Array()
	elif not _trajet_garde.is_empty():
		trajet = _trajet_garde
		_trajet_garde = PackedVector3Array()
		_pause = hasard.randf_range(1.0, pause_trajet.x)
	else:
		return
	_point = 0
	if etat == Etat.MARCHE:
		_jouer_repos()


func trajet_suspendu() -> bool:
	return not _trajet_garde.is_empty()


## Joue un geste d'attente tiré au hasard (jamais deux fois le même de suite).
func jouer_geste_au_hasard() -> bool:
	_prochain_geste = hasard.randf_range(attente_gestes.x, attente_gestes.y)
	var choix := _anims_gestes.keys()
	if choix.size() > 1:
		choix.erase(_dernier_geste)
	if choix.is_empty():
		return false
	return jouer_geste(choix[hasard.randi() % choix.size()])


## Joue un geste par son nom (data/gestes.json). Faux s'il n'est pas installé.
func jouer_geste(id: String) -> bool:
	var nom: String = _anims_gestes.get(id, _anims_parole.get(id, ""))
	if nom.is_empty() or etat in [Etat.MARCHE, Etat.MENE]:
		return false
	_dernier_geste = id
	etat = Etat.GESTE
	lecteur.speed_scale = 1.0
	lecteur.play(nom, FONDU)
	_expression = Gestes.catalogue().get(id, {}).get("visage", {})
	return true


func gestes_installes() -> PackedStringArray:
	return PackedStringArray(_anims_gestes.keys() + _anims_parole.keys())


func _sur_fin_animation(nom: StringName) -> void:
	if etat == Etat.GESTE and String(nom) != ANIMATION and String(nom) != MARCHE:
		_jouer_repos()


func _jouer_repos() -> void:
	_expression = {}
	etat = Etat.REPOS
	lecteur.speed_scale = _vitesse_idle
	lecteur.play(ANIMATION, FONDU + 0.15)


# --- Conversation ----------------------------------------------------------------

func _sur_conversation(ligne: Dictionary) -> void:
	var jeu := get_node_or_null("/root/Jeu")
	if ligne.is_empty():
		_ecoute = false
		_parle = false
		_parole_reste = 0.0
		_expression_ligne = {}
		return
	var locuteur := String(ligne.get("locuteur", ""))
	var parle := not nom_locuteur.is_empty() and locuteur == nom_locuteur
	var interlocuteur: String = String(jeu.get("interlocuteur")) if jeu and jeu.get("interlocuteur") != null else ""
	_ecoute = parle or interlocuteur == String(_corps.name)
	if parle:
		_ponctuer(String(ligne.get("texte", "")))
		parler_pendant(String(ligne.get("texte", "")))
	else:
		_parole_reste = 0.0
		_expression_ligne = {}
	_parle = parle


## Geste de parole adapté au début de la réplique, sinon au hasard (une fois sur trois : rien).
func _ponctuer(texte: String) -> void:
	if _anims_parole.is_empty():
		return
	var t := texte.strip_edges().to_lower()
	var id := ""
	if t.begins_with("oui") and _anims_parole.has("hocher_tete"):
		id = "hocher_tete"
	elif t.begins_with("non") and _anims_parole.has("secouer_tete"):
		id = "secouer_tete"
	elif hasard.randf() < 0.67:
		var choix := _anims_parole.keys()
		choix.erase("secouer_tete")
		if choix.size() > 1:
			choix.erase(_dernier_geste)
		if not choix.is_empty():
			id = choix[hasard.randi() % choix.size()]
	if not id.is_empty():
		if etat == Etat.MARCHE:
			_jouer_repos()
		jouer_geste(id)


# --- Visage --------------------------------------------------------------------

func _installer_visage() -> void:
	for mi in _corps.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh as ArrayMesh
		if m == null:
			continue
		for i in m.get_blend_shape_count():
			var nom := String(m.get_blend_shape_name(i))
			if nom in FORMES:
				_formes[nom] = i
		if not _formes.is_empty():
			_visage = mi
			break
	for f in _formes.keys():
		_valeurs[f] = 0.0
	_prochain_clin = hasard.randf_range(1.0, 4.0)
	_phase = Vector3(hasard.randf() * TAU, hasard.randf() * TAU, hasard.randf() * TAU)


## Vrai si le modèle a des formes de visage.
func a_un_visage() -> bool:
	return _visage != null


## La bouche remue le temps de dire ce texte (environ 14 caractères par seconde).
## Une question lève les sourcils ; une exclamation un peu aussi.
func parler_pendant(texte: String) -> void:
	_parole_reste = clampf(texte.length() / 14.0, 0.8, 7.0)
	_parole_t = 0.0
	var t := texte.strip_edges()
	_expression_ligne = {}
	if t.ends_with("?"):
		_expression_ligne = {"sourcils_hauts": 0.6}
	elif t.ends_with("!"):
		_expression_ligne = {"sourcils_hauts": 0.35}


## Valeur voulue de chaque forme à cet instant.
func valeurs_voulues(delta: float) -> Dictionary:
	var v := {}
	for f in _formes.keys():
		v[f] = 0.0
	for f in _expression.keys():
		v[f] = maxf(float(v.get(f, 0.0)), float(_expression[f]))
	for f in _expression_ligne.keys():
		v[f] = maxf(float(v.get(f, 0.0)), float(_expression_ligne[f]))
	# Bouche : syllabes irrégulières (trois sinus de périodes différentes), fermée entre deux mots.
	if _parole_reste > 0.0:
		_parole_reste -= delta
		_parole_t += delta
		var s := sin(_parole_t * 17.0 + _phase.x) * 0.5 + sin(_parole_t * 9.3 + _phase.y) * 0.3 + sin(_parole_t * 4.1 + _phase.z) * 0.2
		var fin := clampf(_parole_reste / 0.25, 0.0, 1.0)
		v["parler"] = clampf(0.12 + s * 0.42, 0.0, 0.55) * fin
	# Clignements, parfois doubles.
	_prochain_clin -= delta
	if _prochain_clin <= 0.0:
		_clin = 0.0
		_prochain_clin = hasard.randf_range(2.0, 6.0) if hasard.randf() > 0.15 else 0.3
	if _clin >= 0.0:
		_clin += delta
		v["cligner"] = sin(clampf(_clin / CLIN, 0.0, 1.0) * PI)
		if _clin >= CLIN:
			_clin = -1.0
	return v


func _mettre_a_jour_visage(delta: float) -> void:
	if _visage == null:
		return
	var voulu := valeurs_voulues(delta)
	for f in _formes.keys():
		var cible := float(voulu.get(f, 0.0))
		# Clignement et bouche suivent tout de suite ; les expressions arrivent en douceur.
		var vitesse := 60.0 if f == "cligner" or f == "parler" else 3.0
		_valeurs[f] = move_toward(float(_valeurs[f]), cible, vitesse * delta)
		_visage.set_blend_shape_value(_formes[f], _valeurs[f])


# --- Trajet ----------------------------------------------------------------------

func _partir() -> void:
	if trajet.is_empty():
		return
	_point = (_point + 1) % trajet.size()
	etat = Etat.MARCHE
	lecteur.speed_scale = allure / maxf(vitesse_walking, 0.1)
	lecteur.play(MARCHE, FONDU)


func _marcher(delta: float, camera: Camera3D) -> void:
	var but := trajet[_point]
	var pos := _corps.position
	var vers := Vector3(but.x - pos.x, 0, but.z - pos.z)
	var reste := vers.length()
	if reste < 0.08:
		_corps.position = Vector3(but.x, but.y, but.z)
		_pause = hasard.randf_range(pause_trajet.x, pause_trajet.y)
		_prochain_geste = hasard.randf_range(1.0, 3.0)
		_jouer_repos()
		return
	var dir := vers / reste
	# On ne marche pas sur le joueur : il attend qu'il passe.
	if camera and _bloque_par(camera.global_position, dir):
		_pause = 1.5
		_jouer_repos()
		return
	var cap := atan2(-dir.x, -dir.z)
	_corps.rotation.y = rotate_toward(_corps.rotation.y, cap, deg_to_rad(VITESSE_ROTATION) * delta)
	# Il démarre en tournant : il n'avance vraiment qu'une fois à peu près dans l'axe.
	var alignement := clampf(1.0 - absf(angle_difference(_corps.rotation.y, cap)) / (PI / 2.0), 0.0, 1.0)
	var pas := minf(allure * alignement * delta, reste)
	_corps.position += dir * pas
	_corps.position.y = lerpf(_corps.position.y, but.y, clampf(delta * 4.0, 0.0, 1.0))


func _bloque_par(joueur: Vector3, dir: Vector3) -> bool:
	var parent := _corps.get_parent() as Node3D
	var local := parent.to_local(joueur) if parent else joueur
	var v := Vector3(local.x - _corps.position.x, 0, local.z - _corps.position.z)
	return v.length() < 1.4 and v.normalized().dot(dir) > 0.5


func _tourner_vers(cible: Vector3, delta: float) -> void:
	var v := cible - _corps.global_position
	v.y = 0.0
	if v.length() < 0.2:
		return
	var parent := _corps.get_parent() as Node3D
	var v_local := parent.global_transform.basis.inverse() * v if parent else v
	var cap := atan2(-v_local.x, -v_local.z)
	_corps.rotation.y = rotate_toward(_corps.rotation.y, cap, deg_to_rad(VITESSE_ROTATION) * delta)


# --- Regard ----------------------------------------------------------------------

func _installer_regard() -> void:
	var squelettes := _corps.find_children("*", "Skeleton3D", true, false)
	if squelettes.is_empty():
		return
	var squelette: Skeleton3D = squelettes[0]
	var os := squelette.find_bone(os_regard if not os_regard.is_empty() else Gestes.PREFIXE_OS + "Head")
	if os < 0:
		return
	_cible_regard = Marker3D.new()
	_cible_regard.name = "CibleRegard"
	_corps.add_child.call_deferred(_cible_regard)
	var m := LookAtModifier3D.new()
	m.name = "Regard"
	m.bone_name = squelette.get_bone_name(os)
	# Axes de l'os de la tête : celui qui regarde devant le personnage, celui qui monte.
	var racine := lecteur.get_node(lecteur.root_node)
	var repere := Gestes._repere(racine, squelette)
	var tete := squelette.get_bone_global_rest(os).basis.orthonormalized()
	var devant := tete.inverse() * (repere.inverse() * Vector3.BACK)
	var haut := tete.inverse() * (repere.inverse() * Vector3.UP)
	m.forward_axis = _axe_os(devant)
	m.primary_rotation_axis = _axe_principal(haut)
	m.use_angle_limitation = true
	m.symmetry_limitation = true
	m.primary_limit_angle = deg_to_rad(65.0)
	m.primary_damp_threshold = 0.7
	m.secondary_limit_angle = deg_to_rad(28.0)
	m.secondary_damp_threshold = 0.7
	m.duration = 0.35
	m.transition_type = Tween.TRANS_SINE
	m.influence = 0.0
	squelette.add_child(m)
	_regard_mod = m
	_relier_cible.call_deferred()


func _notification(what: int) -> void:
	# La cible du regard est ajoutée en différé : si le personnage disparaît avant
	# (tests qui libèrent le camp aussitôt), elle resterait orpheline.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_cible_regard) and _cible_regard.get_parent() == null:
		_cible_regard.free()


func _relier_cible() -> void:
	if _regard_mod and _cible_regard and _cible_regard.is_inside_tree():
		_regard_mod.target_node = _regard_mod.get_path_to(_cible_regard)


func _mettre_a_jour_regard(camera: Camera3D, delta: float) -> void:
	if _regard_mod == null or _cible_regard == null or not _cible_regard.is_inside_tree():
		return
	var voulu := 0.0
	if camera:
		_cible_regard.global_position = camera.global_position
		var v := camera.global_position - _corps.global_position
		var d := Vector2(v.x, v.z).length()
		var devant := -_corps.global_transform.basis.z
		var angle := rad_to_deg(Vector2(devant.x, devant.z).angle_to(Vector2(v.x, v.z)))
		if _ecoute:
			voulu = 1.0
		elif d < PORTEE_REGARD and absf(angle) < CHAMP_REGARD and etat != Etat.GESTE:
			voulu = clampf((PORTEE_REGARD - d) / 1.5, 0.0, 1.0) * (0.6 if etat in [Etat.MARCHE, Etat.MENE] else 1.0)
	_poids_regard = move_toward(_poids_regard, voulu, delta * 1.6)
	_regard_mod.influence = _poids_regard
	_regard_mod.active = _poids_regard > 0.001


static func _axe_os(v: Vector3) -> SkeletonModifier3D.BoneAxis:
	var a := v.abs()
	if a.x >= a.y and a.x >= a.z:
		return SkeletonModifier3D.BONE_AXIS_PLUS_X if v.x > 0 else SkeletonModifier3D.BONE_AXIS_MINUS_X
	if a.y >= a.z:
		return SkeletonModifier3D.BONE_AXIS_PLUS_Y if v.y > 0 else SkeletonModifier3D.BONE_AXIS_MINUS_Y
	return SkeletonModifier3D.BONE_AXIS_PLUS_Z if v.z > 0 else SkeletonModifier3D.BONE_AXIS_MINUS_Z


static func _axe_principal(v: Vector3) -> Vector3.Axis:
	var a := v.abs()
	if a.x >= a.y and a.x >= a.z:
		return Vector3.AXIS_X
	if a.y >= a.z:
		return Vector3.AXIS_Y
	return Vector3.AXIS_Z


static func trouver_lecteur(racine: Node) -> AnimationPlayer:
	if racine == null:
		return null
	return racine.find_child("AnimationPlayer", true, false) as AnimationPlayer
