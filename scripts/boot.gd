extends Node3D
## Scène de démarrage provisoire : salle greybox pour tester les contrôles,
## les interactions et le carnet. Choisit le joueur PC ou VR.

const SCENE_PC := preload("res://scenes/joueur_pc.tscn")
const SCENE_VR := preload("res://scenes/joueur_vr.tscn")
const DUREE_NOTIFICATION := 3.0

@onready var aide: Label = $Interface/Aide
@onready var etat_manette: Label = $Interface/EtatManette
@onready var etiquette_mode: Label = $Interface/Mode
@onready var invite: Label = $Interface/Invite
@onready var notification: Label = $Interface/Notification
@onready var carnet: PanelContainer = $Interface/Carnet
@onready var texte_carnet: RichTextLabel = $Interface/Carnet/Texte
@onready var depart: Marker3D = $PointDepart

var mode := ModeJeu.PC
var joueur: CharacterBody3D
var _temps_notification := 0.0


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
		joueur.cible_changee.connect(_sur_cible)
		etiquette_mode.text = "Mode : PC"
	add_child(joueur)
	joueur.global_transform = depart.global_transform
	Jeu.indice_note.connect(_sur_indice)
	Input.joy_connection_changed.connect(_sur_manette)
	_maj_manette()
	_maj_carnet()


func _process(delta: float) -> void:
	aide.visible = mode == ModeJeu.PC and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not carnet.visible
	if _temps_notification > 0.0:
		_temps_notification -= delta
		if _temps_notification <= 0.0:
			notification.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ControlesJeu.CARNET):
		basculer_carnet()


func basculer_carnet() -> void:
	carnet.visible = not carnet.visible
	_maj_carnet()


func _sur_cible(objet: Interactif) -> void:
	invite.text = "" if objet == null else "[E] / [A]  " + objet.libelle


func _sur_indice(id: String) -> void:
	afficher_notification("Indice noté au carnet : " + Jeu.donnees.titre_indice(id))
	_maj_carnet()


func afficher_notification(texte: String) -> void:
	notification.text = texte
	_temps_notification = DUREE_NOTIFICATION


func _maj_carnet() -> void:
	texte_carnet.text = Carnet.texte(Jeu.etat, Jeu.donnees) + "\n[i]Tab / Back pour fermer[/i]"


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
