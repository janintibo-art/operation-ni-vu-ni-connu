class_name ControlesJeu
extends RefCounted
## Crée les actions d'entrée du jeu : clavier, souris et manette.
## Les touches sont des touches « physiques » : W/A/S/D en QWERTY
## correspondent à Z/Q/S/D sur un clavier AZERTY.
## Créées par code (et non dans project.godot) pour rester lisibles,
## testables et remappables plus tard depuis le menu d'options.

const ZONE_MORTE := 0.2

const AVANCER := "avancer"
const RECULER := "reculer"
const GAUCHE := "gauche"
const DROITE := "droite"
const REGARD_GAUCHE := "regard_gauche"
const REGARD_DROITE := "regard_droite"
const REGARD_HAUT := "regard_haut"
const REGARD_BAS := "regard_bas"
const INTERAGIR := "interagir"
const CARNET := "carnet"
const PAUSE := "pause"
## Dialogues et formulaires : choisir une réponse (molette, croix haut/bas, touches 1 à 4).
const CHOIX_HAUT := "choix_haut"
const CHOIX_BAS := "choix_bas"
const CHOIX_1 := "choix_1"
const CHOIX_2 := "choix_2"
const CHOIX_3 := "choix_3"
const CHOIX_4 := "choix_4"

const TOUTES := [
	AVANCER, RECULER, GAUCHE, DROITE,
	REGARD_GAUCHE, REGARD_DROITE, REGARD_HAUT, REGARD_BAS,
	INTERAGIR, CARNET, PAUSE,
	CHOIX_HAUT, CHOIX_BAS, CHOIX_1, CHOIX_2, CHOIX_3, CHOIX_4,
]


## Installe les actions manquantes. Sans effet si elles existent déjà.
static func installer() -> void:
	_action(AVANCER, [_touche(KEY_W), _touche(KEY_UP), _axe(JOY_AXIS_LEFT_Y, -1.0)])
	_action(RECULER, [_touche(KEY_S), _touche(KEY_DOWN), _axe(JOY_AXIS_LEFT_Y, 1.0)])
	_action(GAUCHE, [_touche(KEY_A), _touche(KEY_LEFT), _axe(JOY_AXIS_LEFT_X, -1.0)])
	_action(DROITE, [_touche(KEY_D), _touche(KEY_RIGHT), _axe(JOY_AXIS_LEFT_X, 1.0)])
	_action(REGARD_GAUCHE, [_axe(JOY_AXIS_RIGHT_X, -1.0)])
	_action(REGARD_DROITE, [_axe(JOY_AXIS_RIGHT_X, 1.0)])
	_action(REGARD_HAUT, [_axe(JOY_AXIS_RIGHT_Y, -1.0)])
	_action(REGARD_BAS, [_axe(JOY_AXIS_RIGHT_Y, 1.0)])
	_action(INTERAGIR, [_touche(KEY_E), _souris(MOUSE_BUTTON_LEFT), _bouton(JOY_BUTTON_A)])
	_action(CARNET, [_touche(KEY_TAB), _bouton(JOY_BUTTON_BACK)])
	_action(PAUSE, [_touche(KEY_ESCAPE), _bouton(JOY_BUTTON_START)])
	_action(CHOIX_HAUT, [_souris(MOUSE_BUTTON_WHEEL_UP), _bouton(JOY_BUTTON_DPAD_UP)])
	_action(CHOIX_BAS, [_souris(MOUSE_BUTTON_WHEEL_DOWN), _bouton(JOY_BUTTON_DPAD_DOWN)])
	_action(CHOIX_1, [_touche(KEY_1), _touche(KEY_KP_1)])
	_action(CHOIX_2, [_touche(KEY_2), _touche(KEY_KP_2)])
	_action(CHOIX_3, [_touche(KEY_3), _touche(KEY_KP_3)])
	_action(CHOIX_4, [_touche(KEY_4), _touche(KEY_KP_4)])


static func _action(nom: String, evenements: Array) -> void:
	if InputMap.has_action(nom):
		return
	InputMap.add_action(nom, ZONE_MORTE)
	for ev in evenements:
		InputMap.action_add_event(nom, ev)


static func _touche(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	return ev


static func _souris(bouton: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = bouton
	return ev


static func _bouton(bouton: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = bouton
	ev.device = -1
	return ev


static func _axe(axe: JoyAxis, sens: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axe
	ev.axis_value = sens
	ev.device = -1
	return ev
