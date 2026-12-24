class_name JoueurPC
extends CharacterBody3D
## Joueur à la première personne : clavier/souris et manette.

signal pause_demandee
signal cible_changee(objet: Interactif)

@export var vitesse_marche := 3.0
@export var acceleration := 20.0
@export var sensibilite_souris := 0.0025
@export var sensibilite_manette := 2.5
@export var inverser_axe_vertical := false

@onready var tete: Node3D = $Tete
@onready var visee: RayCast3D = $Tete/Camera3D/Visee

var cible: Interactif = null
var _lacet := 0.0
var _tangage := 0.0
var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)


func _ready() -> void:
	ControlesJeu.installer()
	visee.add_exception(self)
	_lacet = rotation.y


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var d: Vector2 = event.relative * sensibilite_souris
		if inverser_axe_vertical:
			d.y = -d.y
		_tourner(d)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(ControlesJeu.PAUSE):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		pause_demandee.emit()
	elif event.is_action_pressed(ControlesJeu.INTERAGIR) and cible != null:
		Jeu.interagir_avec(cible)


func _physics_process(delta: float) -> void:
	var stick := Input.get_vector(
		ControlesJeu.REGARD_GAUCHE, ControlesJeu.REGARD_DROITE,
		ControlesJeu.REGARD_HAUT, ControlesJeu.REGARD_BAS)
	if stick != Vector2.ZERO:
		if inverser_axe_vertical:
			stick.y = -stick.y
		_tourner(stick * sensibilite_manette * delta)

	var entree := Input.get_vector(
		ControlesJeu.GAUCHE, ControlesJeu.DROITE,
		ControlesJeu.AVANCER, ControlesJeu.RECULER)
	var cible_vitesse := CalculJoueur.direction_monde(entree, _lacet) * vitesse_marche
	var h := CalculJoueur.vitesse_horizontale(velocity, cible_vitesse, acceleration, delta)
	velocity.x = h.x
	velocity.z = h.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravite * delta
	move_and_slide()
	mettre_a_jour_cible()


## Cherche l'objet visé au centre de l'écran (les murs bloquent la visée).
func mettre_a_jour_cible() -> void:
	visee.force_raycast_update()
	var objet: Interactif = null
	if visee.is_colliding() and visee.get_collider() is Interactif:
		objet = visee.get_collider()
	if objet != cible:
		cible = objet
		cible_changee.emit(cible)


## Après un déplacement imposé (retour au point sûr) : le regard repart de la nouvelle orientation.
func recaler_regard() -> void:
	_lacet = rotation.y
	_tangage = 0.0
	tete.rotation.x = 0.0


func _tourner(d: Vector2) -> void:
	var r := CalculJoueur.appliquer_regard(_lacet, _tangage, d)
	_lacet = r.x
	_tangage = r.y
	rotation.y = _lacet
	tete.rotation.x = _tangage
