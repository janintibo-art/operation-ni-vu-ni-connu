class_name JoueurVR
extends CharacterBody3D
## Joueur VR (OpenXR). Deux mains aux rôles fixes :
## - main de déplacement (la gauche, ou la droite si l'on est gaucher) : marcher au stick dans la
##   direction du regard, ou viser une téléportation (pousser le stick vers l'avant, relâcher pour y
##   aller, le tirer en arrière pour annuler) ;
## - main dominante : rayon de visée et gâchette (ou poignée, au choix), stick pour tourner par crans
##   (30° par défaut) ou en continu, et pour choisir une réponse pendant une conversation ;
## - bouton du haut de la main de déplacement (Y à gauche, B à droite) : ouvrir ou fermer le carnet.
## Confort (doc 05, recette T03, T04, T35) : pas de roulis, aucun mouvement de caméra imposé, vignette
## pendant les déplacements au stick, vitesse réglable, jeu assis (hauteur des yeux recalée sur un adulte
## debout), rien ne bouge pendant une pause ni après, tant que les sticks ne sont pas revenus au repos,
## et une manette qui n'est plus suivie ne fait plus avancer. VR non testée en casque.

## Après chaque téléportation (le niveau fait un bref fondu au noir).
signal teleporte(depuis: Vector3, vers: Vector3)
## Bouton du carnet (le niveau l'ouvre ou le ferme).
signal carnet_demande
## L'objet visé par la main dominante change (null : plus rien).
signal cible_changee(objet: Interactif)

## Hauteur des yeux visée en jeu assis (m) : celle d'un adulte debout.
const HAUTEUR_YEUX := 1.6
## En dessous, la tête n'est pas encore suivie : on attend pour recaler la hauteur.
const HAUTEUR_SUIVIE_MIN := 0.5
const DECALAGE_MAX := 1.0
## Stick poussé (viser) et stick au repos.
const SEUIL_POUSSE := 0.6
const SEUIL_REPOS := 0.3
## Vignette : [angle où elle commence (rad), force au bord] pour non, légère (50°) et forte (32°).
const VIGNETTES := [[0.0, 0.0], [0.873, 0.85], [0.559, 1.0]]
const COULEUR_VALIDE := Color(0.35, 0.9, 0.45)
const COULEUR_INVALIDE := Color(0.95, 0.15, 0.1)

enum Visee { REPOS, VISE, ANNULEE }

@export var vitesse_marche := 2.5
@export var acceleration := 15.0
@export var angle_cran_degres := 30.0
@export var rotation_continue := false
@export var vitesse_rotation_continue := 90.0
## Téléportation au lieu de la marche au stick.
@export var teleportation := false
## 0 : pas de vignette, 1 : légère, 2 : forte.
@export_range(0, 2) var niveau_vignette := 1
## Jeu assis : la hauteur des yeux est recalée à HAUTEUR_YEUX (au réglage, puis à chaque recentrage).
@export var assis := false:
	set = _regler_assis
## Main dominante gauche : le rayon et la rotation passent à gauche, la marche à droite.
@export var gaucher := false:
	set = regler_gaucher
## Bouton qui examine et fait avancer les conversations : « trigger_click » ou « grip_click »
## (réglage « VR : bouton pour examiner », pour qui serre mieux la poignée que la gâchette).
@export var bouton_action := "trigger_click"

@onready var origine: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var main_gauche: XRController3D = $XROrigin3D/MainGauche
@onready var main_droite: XRController3D = $XROrigin3D/MainDroite
@onready var rayon: RayCast3D = $XROrigin3D/MainDroite/Rayon
@onready var pointeur: MeshInstance3D = $XROrigin3D/MainDroite/Rayon/Pointeur

var cible: Interactif = null
var visee := Teleportation.new()
## 0 à 1 : la vignette suit le mouvement (monte vite, redescend en une demi-seconde).
var force_vignette := 0.0
## Tests et captures : sticks imposés par nom de main ({"MainGauche": Vector2(0, 1)}).
var sticks_simules := {}

var _crans := RotationParCrans.new()
var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _stick_choix_arme := true
var _etat_visee := Visee.REPOS
var _attendre_repos := false
var _calibrer := false
var _arc: MultiMeshInstance3D
var _repere: MeshInstance3D
var _vignette: MeshInstance3D


func _ready() -> void:
	rayon.add_exception(self)
	main_gauche.button_pressed.connect(_sur_bouton.bind(main_gauche))
	main_droite.button_pressed.connect(_sur_bouton.bind(main_droite))
	_creer_visuels()
	regler_gaucher(gaucher)


func main_pointeur() -> XRController3D:
	return main_gauche if gaucher else main_droite


func main_deplacement() -> XRController3D:
	return main_droite if gaucher else main_gauche


func en_visee() -> bool:
	return _etat_visee == Visee.VISE


func regler_gaucher(v: bool) -> void:
	gaucher = v
	if is_node_ready() and rayon.get_parent() != main_pointeur():
		rayon.reparent(main_pointeur(), false)


func _regler_assis(v: bool) -> void:
	if v and not assis:
		_calibrer = true
	assis = v


## Recaler la hauteur des yeux (jeu assis) dès que la tête est suivie : au recentrage du casque.
func calibrer_hauteur() -> void:
	_calibrer = true


## Plus aucun mouvement tant que les deux sticks ne sont pas revenus au repos (après une pause, pour
## qu'un stick encore poussé dans le menu ne fasse pas marcher, tourner ou téléporter).
func exiger_repos() -> void:
	_attendre_repos = true
	_etat_visee = Visee.REPOS
	_masquer_visee()


func _notification(quoi: int) -> void:
	match quoi:
		NOTIFICATION_PAUSED:
			velocity = Vector3.ZERO
			force_vignette = 0.0
			if _vignette:
				_vignette.visible = false
			exiger_repos()
		NOTIFICATION_UNPAUSED:
			exiger_repos()


## Stick d'une main : zéro si la manette n'est plus suivie (perte de suivi : on s'arrête).
func lire_stick(main: XRController3D) -> Vector2:
	if sticks_simules.has(main.name):
		return sticks_simules[main.name]
	if not main.get_is_active():
		return Vector2.ZERO
	return main.get_vector2("primary")


func _sur_bouton(nom: String, main: XRController3D) -> void:
	# En pause, les boutons servent au menu.
	if get_tree().paused:
		return
	if nom == "by_button" and main == main_deplacement():
		carnet_demande.emit()
		return
	# Seule la main dominante interagit, avec le bouton choisi.
	if nom != bouton_action or main != main_pointeur():
		return
	if Jeu.en_conversation():
		Jeu.conversation_valider()
	elif cible != null:
		Jeu.interagir_avec(cible)


## Rayon de la main dominante : l'objet visé est signalé par un point.
func mettre_a_jour_cible() -> void:
	rayon.force_raycast_update()
	var avant := cible
	cible = null
	if rayon.is_colliding() and rayon.get_collider() is Interactif:
		cible = rayon.get_collider()
	pointeur.visible = cible != null
	if cible != null:
		pointeur.global_position = rayon.get_collision_point()
	if cible != avant:
		cible_changee.emit(cible)


func _physics_process(delta: float) -> void:
	_crans.angle_cran_degres = angle_cran_degres
	var marche := lire_stick(main_deplacement())
	var tourne := lire_stick(main_pointeur())
	if _attendre_repos:
		if marche.length() < SEUIL_REPOS and tourne.length() < SEUIL_REPOS:
			_attendre_repos = false
		marche = Vector2.ZERO
		tourne = Vector2.ZERO
	# Pendant une conversation, stick de la main dominante haut/bas = changer de réponse.
	if Jeu.en_conversation() and _stick_choix_arme and absf(tourne.y) > SEUIL_POUSSE:
		Jeu.conversation_deplacer(-1 if tourne.y > 0.0 else 1)
		_stick_choix_arme = false
	elif absf(tourne.y) < SEUIL_REPOS:
		_stick_choix_arme = true
	var en_rotation := false
	if rotation_continue:
		var x := CalculVR.zone_morte(Vector2(tourne.x, 0.0)).x
		if x != 0.0:
			_tourner_autour_de_la_tete(-x * deg_to_rad(vitesse_rotation_continue) * delta)
			en_rotation = true
	else:
		var angle := _crans.mettre_a_jour(tourne.x)
		if angle != 0.0:
			_tourner_autour_de_la_tete(angle)
	if teleportation:
		_viser_teleportation(marche)
		marche = Vector2.ZERO
	else:
		_etat_visee = Visee.REPOS
		_masquer_visee()
	_marcher(marche, delta)
	_maj_vignette(delta, en_rotation)
	_maj_hauteur()
	mettre_a_jour_cible()


func _marcher(stick: Vector2, delta: float) -> void:
	var lacet := CalculVR.lacet_de(camera.global_transform.basis)
	var voulue := CalculVR.direction_depuis_stick(stick, lacet) * vitesse_marche
	var h := CalculJoueur.vitesse_horizontale(velocity, voulue, acceleration, delta)
	velocity.x = h.x
	velocity.z = h.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravite * delta
	move_and_slide()


## Stick de la main de déplacement poussé vers l'avant : l'arc s'affiche (vert si l'arrivée est bonne,
## rouge sinon) ; relâché : on y va si c'était vert ; tiré en arrière : on annule.
func _viser_teleportation(stick: Vector2) -> void:
	match _etat_visee:
		Visee.REPOS:
			if stick.y > SEUIL_POUSSE:
				_etat_visee = Visee.VISE
		Visee.ANNULEE:
			if stick.length() < SEUIL_REPOS:
				_etat_visee = Visee.REPOS
	if _etat_visee != Visee.VISE:
		_masquer_visee()
		return
	if stick.y < -SEUIL_POUSSE:
		_etat_visee = Visee.ANNULEE
		_masquer_visee()
		return
	if stick.length() < SEUIL_REPOS:
		_etat_visee = Visee.REPOS
		_masquer_visee()
		if visee.valide:
			teleporter_vers(visee.point)
		return
	var main := main_deplacement()
	var soi: Array[RID] = [get_rid()]
	visee.viser(get_world_3d().direct_space_state, main.global_position, -main.global_transform.basis.z,
		global_position, soi)
	_afficher_visee()


## Les pieds arrivent au point visé (vérifié par Teleportation : le corps y tient).
func teleporter_vers(p: Vector3) -> void:
	var depuis := global_position
	global_position = p
	velocity = Vector3.ZERO
	teleporte.emit(depuis, p)


func _maj_vignette(delta: float, en_rotation: bool) -> void:
	var but := clampf(Vector2(velocity.x, velocity.z).length() / maxf(vitesse_marche, 0.1), 0.0, 1.0)
	if en_rotation:
		but = 1.0
	force_vignette = move_toward(force_vignette, but, delta * (4.0 if but > force_vignette else 2.0))
	var reglage: Array = VIGNETTES[clampi(niveau_vignette, 0, VIGNETTES.size() - 1)]
	var force := force_vignette * float(reglage[1])
	_vignette.visible = force > 0.01
	var m := _vignette.material_override as ShaderMaterial
	m.set_shader_parameter("force", force)
	m.set_shader_parameter("angle_interieur", float(reglage[0]))


func _maj_hauteur() -> void:
	if not assis:
		origine.position.y = 0.0
		_calibrer = false
	elif _calibrer and camera.position.y > HAUTEUR_SUIVIE_MIN:
		origine.position.y = clampf(HAUTEUR_YEUX - camera.position.y, 0.0, DECALAGE_MAX)
		_calibrer = false


## Tourne le corps autour de la position de la tête, pour que le joueur
## ne se sente pas déplacé de côté pendant la rotation.
func _tourner_autour_de_la_tete(angle: float) -> void:
	var avant := camera.global_position
	rotate_y(angle)
	var apres := camera.global_position
	global_position += Vector3(avant.x - apres.x, 0.0, avant.z - apres.z)


func _afficher_visee() -> void:
	var mm := _arc.multimesh
	var couleur := COULEUR_VALIDE if visee.valide else COULEUR_INVALIDE
	var n := mini(visee.points.size(), mm.instance_count)
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis(), visee.points[i]))
		mm.set_instance_color(i, couleur)
	mm.visible_instance_count = n
	_arc.visible = true
	_repere.visible = visee.valide
	if visee.valide:
		var haut := visee.normale.normalized()
		_repere.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, haut)), visee.point + haut * 0.02)


func _masquer_visee() -> void:
	if _arc:
		_arc.visible = false
		_repere.visible = false


func _creer_visuels() -> void:
	var boule := SphereMesh.new()
	boule.radius = 0.012
	boule.height = 0.024
	boule.radial_segments = 8
	boule.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = boule
	mm.instance_count = Teleportation.POINTS_ARC + 1
	mm.visible_instance_count = 0
	var mat_arc := StandardMaterial3D.new()
	mat_arc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_arc.vertex_color_use_as_albedo = true
	_arc = MultiMeshInstance3D.new()
	_arc.name = "ArcTeleportation"
	_arc.multimesh = mm
	_arc.material_override = mat_arc
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.top_level = true
	_arc.visible = false
	add_child(_arc)
	_arc.global_transform = Transform3D.IDENTITY
	var anneau := TorusMesh.new()
	anneau.inner_radius = 0.24
	anneau.outer_radius = 0.3
	anneau.rings = 32
	anneau.ring_segments = 6
	var mat_repere := StandardMaterial3D.new()
	mat_repere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_repere.albedo_color = COULEUR_VALIDE
	_repere = MeshInstance3D.new()
	_repere.name = "RepereTeleportation"
	_repere.mesh = anneau
	_repere.material_override = mat_repere
	_repere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_repere.top_level = true
	_repere.visible = false
	add_child(_repere)
	var carre := QuadMesh.new()
	carre.size = Vector2(2, 2)
	var mat_vignette := ShaderMaterial.new()
	mat_vignette.shader = preload("res://shaders/vignette_vr.gdshader")
	mat_vignette.render_priority = 5
	_vignette = MeshInstance3D.new()
	_vignette.name = "Vignette"
	_vignette.mesh = carre
	_vignette.material_override = mat_vignette
	_vignette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vignette.position = Vector3(0, 0, -0.12)
	_vignette.visible = false
	camera.add_child(_vignette)
