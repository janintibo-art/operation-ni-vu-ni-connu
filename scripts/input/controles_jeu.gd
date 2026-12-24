class_name ControlesJeu
extends RefCounted
## Crée les actions d'entrée du jeu : clavier, souris et manette.
## Les touches sont des touches « physiques » : W/A/S/D en QWERTY
## correspondent à Z/Q/S/D sur un clavier AZERTY.
## Créées par code (et non dans project.godot) pour rester lisibles et testables.
## Remappage (doc 05, recette T36) : dans les options, la touche principale et le bouton de manette
## des actions REAFFECTABLES se changent ; les flèches, la souris et les sticks restent en plus.
## La pause (Échap, Start) ne se change pas : on doit toujours pouvoir ouvrir le menu.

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
## Actions dont on peut changer la touche principale (et le bouton de manette pour les deux dernières).
const REAFFECTABLES := [AVANCER, RECULER, GAUCHE, DROITE, INTERAGIR, CARNET]
const LIBELLES := {
	AVANCER: "Avancer", RECULER: "Reculer", GAUCHE: "Aller à gauche", DROITE: "Aller à droite",
	INTERAGIR: "Examiner, parler, continuer", CARNET: "Ouvrir le carnet",
}
## Touches qu'on ne peut pas prendre : la pause, les touches 1 à 4 des réponses, F3 et F4 (diagnostic).
const TOUCHES_RESERVEES := [KEY_ESCAPE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_F3, KEY_F4]
const BOUTONS_RESERVES := [JOY_BUTTON_START]
## Noms des touches courantes en français (sinon le nom donné par le système).
const NOMS_TOUCHES := {
	"Up": "Flèche haut", "Down": "Flèche bas", "Left": "Flèche gauche", "Right": "Flèche droite",
	"Space": "Espace", "Escape": "Échap", "Enter": "Entrée", "Kp Enter": "Entrée (pavé)", "Shift": "Maj",
	"Backspace": "Retour arrière", "CapsLock": "Verr. maj", "Delete": "Suppr", "Insert": "Inser",
	"PageUp": "Page préc.", "PageDown": "Page suiv.", "Home": "Début", "End": "Fin",
	"Semicolon": ";", "Comma": ",", "Period": ".", "Slash": "/", "Apostrophe": "'", "Minus": "-", "Equal": "=",
	"BracketLeft": "[", "BracketRight": "]", "Backslash": "\\", "QuoteLeft": "`",
}
const NOMS_BOUTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "croix haut",
	JOY_BUTTON_DPAD_DOWN: "croix bas", JOY_BUTTON_DPAD_LEFT: "croix gauche", JOY_BUTTON_DPAD_RIGHT: "croix droite",
}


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


## Remet les actions réaffectables comme à l'origine, puis pose les choix du joueur :
## touches = {action: {"touche": code physique, "bouton": bouton de manette}} (Reglages.touches).
static func appliquer(touches: Dictionary) -> void:
	for nom in REAFFECTABLES:
		if InputMap.has_action(nom):
			InputMap.erase_action(nom)
	installer()
	for nom in touches:
		if not REAFFECTABLES.has(nom):
			continue
		var choix: Dictionary = touches[nom]
		if int(choix.get("touche", 0)) > 0:
			_remplacer(nom, InputEventKey, _touche(int(choix.touche)))
		if choix.has("bouton") and int(choix.bouton) >= 0 and nom in [INTERAGIR, CARNET]:
			_remplacer(nom, InputEventJoypadButton, _bouton(int(choix.bouton)))


## Pourquoi cette touche (ou ce bouton) ne peut pas aller à cette action ; « » si elle le peut.
static func motif_refus(nom: String, ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code := _code(ev as InputEventKey)
		if code == KEY_NONE:
			return "Touche inconnue."
		if TOUCHES_RESERVEES.has(code):
			return "Échap, 1 à 4, F3 et F4 sont réservées (pause, réponses, diagnostic)."
		# Une touche en plus d'une autre action (flèches) ne se prend pas : elle ferait deux choses.
		for autre in REAFFECTABLES:
			if autre != nom and code != touche_principale(autre):
				for e in InputMap.action_get_events(autre):
					if e is InputEventKey and (e as InputEventKey).physical_keycode == code:
						return "%s sert déjà à « %s »." % [nom_touche(code), LIBELLES[autre]]
		return ""
	if ev is InputEventJoypadButton:
		if not nom in [INTERAGIR, CARNET]:
			return "À la manette, on marche avec le stick gauche."
		if BOUTONS_RESERVES.has((ev as InputEventJoypadButton).button_index):
			return "Start est réservé à la pause."
		return ""
	return "Seuls une touche du clavier ou un bouton de manette conviennent."


## Nouveau choix du joueur pour une action : renvoie les touches à enregistrer. Une touche (ou un
## bouton) déjà prise par une autre action réaffectable lui est échangée contre l'ancienne de celle-ci.
## Renvoie touches lui-même (is_same) si l'événement ne convient pas (voir motif_refus).
static func reaffecter(touches: Dictionary, nom: String, ev: InputEvent) -> Dictionary:
	if not REAFFECTABLES.has(nom) or motif_refus(nom, ev) != "":
		return touches
	var nouveau := touches.duplicate(true)
	var champ := "touche"
	var valeur := -1
	if ev is InputEventKey:
		valeur = _code(ev as InputEventKey)
	else:
		champ = "bouton"
		valeur = (ev as InputEventJoypadButton).button_index
	var ancien := touche_principale(nom) if champ == "touche" else bouton(nom)
	for autre in REAFFECTABLES:
		if autre == nom:
			continue
		var sien := touche_principale(autre) if champ == "touche" else bouton(autre)
		if sien == valeur:
			var d: Dictionary = nouveau.get(autre, {})
			d[champ] = ancien
			nouveau[autre] = d
	var mien: Dictionary = nouveau.get(nom, {})
	mien[champ] = valeur
	nouveau[nom] = mien
	return nouveau


static func _code(ev: InputEventKey) -> Key:
	return ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode


## Code physique de la touche principale d'une action (la première touche), 0 s'il n'y en a pas.
static func touche_principale(nom: String) -> int:
	for ev in InputMap.action_get_events(nom):
		if ev is InputEventKey:
			return (ev as InputEventKey).physical_keycode
	return 0


## Premier bouton de manette d'une action, -1 s'il n'y en a pas.
static func bouton(nom: String) -> int:
	for ev in InputMap.action_get_events(nom):
		if ev is InputEventJoypadButton:
			return (ev as InputEventJoypadButton).button_index
	return -1


## Nom d'une touche physique tel qu'il est écrit sur le clavier du joueur (Z en AZERTY pour W).
static func nom_touche(code_physique: int) -> String:
	if code_physique <= 0:
		return "—"
	var code := code_physique as Key
	# Sans affichage (tests), le système ne connaît pas la disposition du clavier.
	if DisplayServer.get_name() != "headless":
		var selon_clavier := DisplayServer.keyboard_get_keycode_from_physical(code)
		if selon_clavier != KEY_NONE:
			code = selon_clavier
	var nom := OS.get_keycode_string(code)
	if nom.begins_with("Kp "):
		return "%s (pavé)" % nom.substr(3)
	return NOMS_TOUCHES.get(nom, nom)


static func nom_bouton(b: int) -> String:
	return NOMS_BOUTONS.get(b, "bouton %d" % b) if b >= 0 else "—"


## Ce qu'on lit dans le menu des touches : « Avancer : Z (manette : stick gauche) ».
static func decrire(nom: String) -> String:
	var manette := "stick gauche" if nom in [AVANCER, RECULER, GAUCHE, DROITE] else nom_bouton(bouton(nom))
	return "%s : %s (manette : %s)" % [LIBELLES.get(nom, nom), nom_touche(touche_principale(nom)), manette]


## Rappel court d'une action à l'écran : « [E] / [A] ».
static func invite(nom: String) -> String:
	var b := bouton(nom)
	if b < 0:
		return "[%s]" % nom_touche(touche_principale(nom))
	return "[%s] / [%s]" % [nom_touche(touche_principale(nom)), nom_bouton(b)]


## Aide affichée au début d'une partie sur PC, avec les touches choisies par le joueur.
static func texte_aide() -> String:
	var marche := "%s %s %s %s" % [nom_touche(touche_principale(AVANCER)), nom_touche(touche_principale(GAUCHE)),
		nom_touche(touche_principale(RECULER)), nom_touche(touche_principale(DROITE))]
	return ("Cliquez pour jouer.\nClavier : %s (ou flèches) pour marcher, souris pour regarder, Échap pour la pause"
		+ " (options, sauvegarde).\nManette : stick gauche pour marcher, stick droit pour regarder, Start pour la pause."
		+ "\n%s ou %s : examiner. %s ou %s : carnet.") % [marche, nom_touche(touche_principale(INTERAGIR)),
		nom_bouton(bouton(INTERAGIR)), nom_touche(touche_principale(CARNET)), nom_bouton(bouton(CARNET))]


## Remplace le premier événement du type donné (ou l'ajoute en tête s'il n'y en a pas).
static func _remplacer(nom: String, type: Variant, nouvel: InputEvent) -> void:
	var evenements := InputMap.action_get_events(nom)
	InputMap.action_erase_events(nom)
	var fait := false
	for ev in evenements:
		if not fait and is_instance_of(ev, type):
			InputMap.action_add_event(nom, nouvel)
			fait = true
		else:
			InputMap.action_add_event(nom, ev)
	if not fait:
		InputMap.action_add_event(nom, nouvel)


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
