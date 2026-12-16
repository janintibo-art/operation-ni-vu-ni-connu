class_name JoueurVR
extends CharacterBody3D
## Joueur VR (OpenXR) : stick gauche pour marcher (direction du regard),
## stick droit pour tourner par crans (30° par défaut) ou en continu.
## Pas de roulis, pas de mouvement de caméra imposé.

@export var vitesse_marche := 2.5
@export var acceleration := 15.0
@export var angle_cran_degres := 30.0
@export var rotation_continue := false
@export var vitesse_rotation_continue := 90.0

@onready var origine: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var main_gauche: XRController3D = $XROrigin3D/MainGauche
@onready var main_droite: XRController3D = $XROrigin3D/MainDroite
@onready var rayon: RayCast3D = $XROrigin3D/MainDroite/Rayon
@onready var pointeur: MeshInstance3D = $XROrigin3D/MainDroite/Rayon/Pointeur

var _crans := RotationParCrans.new()
var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var cible: Interactif = null
var _stick_choix_arme := true


func _ready() -> void:
	rayon.add_exception(self)
	main_droite.button_pressed.connect(_sur_bouton)


func _sur_bouton(nom: String) -> void:
	if nom != "trigger_click":
		return
	if Jeu.en_conversation():
		Jeu.conversation_valider()
	elif cible != null:
		Jeu.interagir_avec(cible)


## Rayon de la main droite : l'objet visé est signalé par un point.
func mettre_a_jour_cible() -> void:
	rayon.force_raycast_update()
	cible = null
	if rayon.is_colliding() and rayon.get_collider() is Interactif:
		cible = rayon.get_collider()
	pointeur.visible = cible != null
	if cible != null:
		pointeur.global_position = rayon.get_collision_point()


func _physics_process(delta: float) -> void:
	_crans.angle_cran_degres = angle_cran_degres
	# Pendant une conversation, stick droit haut/bas = changer de réponse.
	var y := main_droite.get_vector2("primary").y
	if Jeu.en_conversation() and _stick_choix_arme and absf(y) > 0.6:
		Jeu.conversation_deplacer(-1 if y > 0.0 else 1)
		_stick_choix_arme = false
	elif absf(y) < 0.3:
		_stick_choix_arme = true
	var tourner := main_droite.get_vector2("primary").x
	if rotation_continue:
		var x := CalculVR.zone_morte(Vector2(tourner, 0.0)).x
		if x != 0.0:
			_tourner_autour_de_la_tete(-x * deg_to_rad(vitesse_rotation_continue) * delta)
	else:
		var angle := _crans.mettre_a_jour(tourner)
		if angle != 0.0:
			_tourner_autour_de_la_tete(angle)

	var lacet := CalculVR.lacet_de(camera.global_transform.basis)
	var cible := CalculVR.direction_depuis_stick(main_gauche.get_vector2("primary"), lacet) * vitesse_marche
	var h := CalculJoueur.vitesse_horizontale(velocity, cible, acceleration, delta)
	velocity.x = h.x
	velocity.z = h.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravite * delta
	move_and_slide()
	mettre_a_jour_cible()


## Tourne le corps autour de la position de la tête, pour que le joueur
## ne se sente pas déplacé de côté pendant la rotation.
func _tourner_autour_de_la_tete(angle: float) -> void:
	var avant := camera.global_position
	rotate_y(angle)
	var apres := camera.global_position
	global_position += Vector3(avant.x - apres.x, 0.0, avant.z - apres.z)
