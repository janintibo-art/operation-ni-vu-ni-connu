extends GutTest
## Viser un objet de la salle de test et l'examiner, comme un joueur PC.

var racine: Node3D
var joueur: JoueurPC


func before_each() -> void:
	Jeu.etat = EtatJeu.new()
	racine = load("res://scenes/salle_test.tscn").instantiate()
	add_child_autofree(racine)
	joueur = racine.get_node("JoueurPC")
	joueur.set_physics_process(false)
	await wait_physics_frames(2)


func _placer_devant(pos: Vector3) -> void:
	joueur.global_position = pos
	joueur.rotation.y = 0.0
	joueur.get_node("Tete").rotation.x = 0.0
	await wait_physics_frames(2)
	joueur.mettre_a_jour_cible()


func test_viser_le_tableau() -> void:
	await _placer_devant(Vector3(-2, 0, -0.5))
	assert_not_null(joueur.cible)
	assert_eq(joueur.cible.id_indice, "CL_BED")
	assert_eq(racine.get_node("Interface/Invite").text, "[E] / [A]  Lire le tableau d'affectation")


func test_rien_vise_au_depart() -> void:
	await _placer_devant(Vector3(0, 0, 5))
	assert_null(joueur.cible)


func test_examiner_note_l_indice_et_le_carnet() -> void:
	await _placer_devant(Vector3(-2, 0, -0.5))
	assert_true(Jeu.interagir_avec(joueur.cible))
	assert_true(Jeu.etat.a_indice("CL_BED"))
	assert_string_contains(racine.get_node("Interface/Notification").text, "Tableau d'affectation")
	racine.basculer_carnet()
	assert_true(racine.get_node("Interface/Carnet").visible)
	assert_string_contains(racine.get_node("Interface/Carnet/Texte").text, "lit 6-2")
	# Le carnet reprend l'objectif : le bandeau et la notification, qu'il recouvrirait, s'effacent.
	assert_string_contains(racine.get_node("Interface/Carnet/Texte").text, "Objectif : " + Jeu.objectif())
	assert_false(racine.get_node("Interface/Objectif").visible)
	assert_eq(racine.get_node("Interface/Notification").text, "")
	racine.basculer_carnet()
	assert_true(racine.get_node("Interface/Objectif").visible)
