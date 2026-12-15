extends Node3D
## Scène de démarrage provisoire : salle greybox pour tester les contrôles.
## Choisit le joueur PC ou VR selon la présence d'un casque OpenXR.

const SCENE_PC := preload("res://scenes/joueur_pc.tscn")
const SCENE_VR := preload("res://scenes/joueur_vr.tscn")

@onready var aide: Label = $Interface/Aide
@onready var etat_manette: Label = $Interface/EtatManette
@onready var etiquette_mode: Label = $Interface/Mode
@onready var depart: Marker3D = $PointDepart

var mode := ModeJeu.PC
var joueur: CharacterBody3D


func _ready() -> void:
	mode = ModeJeu.choisir(ModeJeu.openxr_pret(), OS.get_cmdline_user_args())
	if mode == ModeJeu.VR:
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		joueur = SCENE_VR.instantiate()
		etiquette_mode.text = "Mode : VR (regardez dans le casque)"
	else:
		joueur = SCENE_PC.instantiate()
		joueur.pause_demandee.connect(_sur_pause)
		etiquette_mode.text = "Mode : PC"
	add_child(joueur)
	joueur.global_transform = depart.global_transform
	Input.joy_connection_changed.connect(_sur_manette)
	_maj_manette()


func _process(_delta: float) -> void:
	aide.visible = mode == ModeJeu.PC and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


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
