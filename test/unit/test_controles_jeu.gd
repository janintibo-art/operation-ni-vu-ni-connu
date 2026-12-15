extends GutTest
## Les actions existent pour le clavier, la souris et la manette.


func before_all() -> void:
	ControlesJeu.installer()


func _a_evenement(action: String, type: Variant) -> bool:
	for ev in InputMap.action_get_events(action):
		if is_instance_of(ev, type):
			return true
	return false


func test_toutes_les_actions_existent() -> void:
	for nom in ControlesJeu.TOUTES:
		assert_true(InputMap.has_action(nom), nom)


func test_deplacement_clavier_et_manette() -> void:
	for nom in [ControlesJeu.AVANCER, ControlesJeu.RECULER, ControlesJeu.GAUCHE, ControlesJeu.DROITE]:
		assert_true(_a_evenement(nom, InputEventKey), nom + " clavier")
		assert_true(_a_evenement(nom, InputEventJoypadMotion), nom + " manette")


func test_regard_manette() -> void:
	for nom in [ControlesJeu.REGARD_GAUCHE, ControlesJeu.REGARD_DROITE, ControlesJeu.REGARD_HAUT, ControlesJeu.REGARD_BAS]:
		assert_true(_a_evenement(nom, InputEventJoypadMotion), nom)


func test_boutons_manette() -> void:
	for nom in [ControlesJeu.INTERAGIR, ControlesJeu.CARNET, ControlesJeu.PAUSE]:
		assert_true(_a_evenement(nom, InputEventJoypadButton), nom)


func test_azerty_touche_physique() -> void:
	var trouve := false
	for ev in InputMap.action_get_events(ControlesJeu.AVANCER):
		if ev is InputEventKey and ev.physical_keycode == KEY_W:
			trouve = true
	assert_true(trouve, "W physique = Z en AZERTY")


func test_installer_deux_fois_ne_duplique_pas() -> void:
	var avant := InputMap.action_get_events(ControlesJeu.AVANCER).size()
	ControlesJeu.installer()
	assert_eq(InputMap.action_get_events(ControlesJeu.AVANCER).size(), avant)


func test_stick_simule_fait_avancer() -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_LEFT_Y
	ev.axis_value = -1.0
	assert_true(ev.is_action(ControlesJeu.AVANCER))
	ev.axis_value = -0.1
	assert_false(InputMap.event_is_action(ev, ControlesJeu.AVANCER) and ev.get_action_strength(ControlesJeu.AVANCER) > 0.0, "zone morte")
