extends Node3D
## Scène de démarrage provisoire : salle greybox pour tester les contrôles.

@onready var aide: Label = $Interface/Aide
@onready var etat_manette: Label = $Interface/EtatManette
@onready var joueur: JoueurPC = $JoueurPC


func _ready() -> void:
	Input.joy_connection_changed.connect(_sur_manette)
	joueur.pause_demandee.connect(_sur_pause)
	_maj_manette()


func _process(_delta: float) -> void:
	aide.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _sur_manette(_appareil: int, _connectee: bool) -> void:
	_maj_manette()


func _maj_manette() -> void:
	var manettes := Input.get_connected_joypads()
	if manettes.is_empty():
		etat_manette.text = "Aucune manette"
	else:
		etat_manette.text = "Manette : " + Input.get_joy_name(manettes[0])


func _sur_pause() -> void:
	aide.visible = true
