extends GutTest
## M02 dans la scène du camp : étagère pivotante et cadrans, escalier de la Taupinière (on descend,
## on remonte, on ne tombe pas), point sûr de la base, éclairage réservé à la base.

const CAMP := "res://scenes/camp/camp_c01.tscn"
var camp: Node3D
var joueur: JoueurPC
var pivot: MeublePivotant


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	camp = load(CAMP).instantiate()
	add_child_autofree(camp)
	joueur = camp.get_node("JoueurPC")
	pivot = camp.find_child("cabinet_pivot", true, false) as MeublePivotant
	await wait_physics_frames(2)


func after_each() -> void:
	for a in ControlesJeu.TOUTES:
		Input.action_release(a)


func after_all() -> void:
	Jeu.nouvelle_partie()


func _ouvrir_sans_animation() -> void:
	Jeu.etat.definir_drapeau("M02_lancee")
	Jeu.etat.definir_drapeau("base_open")
	Jeu.etat_remplace.emit()
	await wait_physics_frames(2)


## Fait marcher le joueur tout droit pendant n images physiques.
func _marcher(depart: Vector3, lacet_deg: float, images: int) -> Vector3:
	joueur.global_position = depart
	joueur.velocity = Vector3.ZERO
	joueur._lacet = deg_to_rad(lacet_deg)
	joueur.rotation.y = joueur._lacet
	await wait_physics_frames(3)
	Input.action_press(ControlesJeu.AVANCER)
	await wait_physics_frames(images)
	Input.action_release(ControlesJeu.AVANCER)
	return joueur.global_position


func test_entites_de_m02_presentes() -> void:
	assert_not_null(pivot, "cabinet_pivot est l'étagère pivotante")
	for id in ["cadran_1", "cadran_2", "cadran_3", "poem_enzo", "npc_boulon", "safe_spawn_base", "zone_base_common"]:
		assert_not_null(camp.find_child(id, true, false), id)
	var actions := {}
	var liste := []
	_interactifs(camp, liste)
	for o in liste:
		actions[o.id_entite] = [o.id_action, o.id_indice]
	assert_eq(actions.get("cabinet_pivot"), ["etagere", "CL_SHELF"])
	assert_eq(actions.get("cadran_2"), ["cadran", ""])
	assert_eq(actions.get("fan_decor"), ["examiner", "CL_FAN"])
	assert_eq(actions.get("photo_canteen"), ["examiner", "CL_PHOTO"])
	assert_eq(actions.get("poem_enzo"), ["examiner", "CL_POEM"])
	assert_eq(actions.get("npc_boulon"), ["parler", ""])


func _interactifs(n: Node, liste: Array) -> void:
	if n is Interactif:
		liste.append(n)
	for c in n.get_children():
		_interactifs(c, liste)


func test_etagere_fermee_puis_ouverte_selon_la_partie() -> void:
	assert_almost_eq(pivot.rotation_degrees.y, 90.0, 0.01)
	await _ouvrir_sans_animation()
	assert_true(pivot.est_ouvert(), "une partie rechargée retrouve le passage ouvert")
	Jeu.nouvelle_partie()
	await wait_physics_frames(1)
	assert_almost_eq(pivot.rotation_degrees.y, 90.0, 0.01, "nouvelle partie : refermée")


func test_l_etagere_attend_que_le_joueur_s_ecarte() -> void:
	pivot.duree = 0.2
	joueur.global_position = pivot.global_position + Vector3(0.6, 0.1, 0.6)
	await wait_physics_frames(2)
	assert_true(pivot.joueur_dans_la_course())
	Jeu.base_ouverte.emit()
	await wait_seconds(0.5)
	assert_almost_eq(pivot.rotation_degrees.y, 90.0, 0.01, "pas de collision sur le joueur")
	joueur.global_position = pivot.global_position + Vector3(2.5, 0.1, 1.5)
	await wait_seconds(0.6)
	assert_true(pivot.est_ouvert())
	var forme: CollisionShape3D = pivot.get_node("Meuble/Collision/Forme")
	assert_false(forme.disabled, "collision rendue une fois immobile")


func test_un_cadran_tourne_a_l_ecran() -> void:
	var cadran: CadranP02 = pivot.get_node("Meuble/Cadran_1")
	assert_eq(cadran.symbole_affiche(), "roue")
	Jeu.p02.tourner(0)
	await wait_seconds(0.4)
	assert_eq(cadran.symbole_affiche(), "tasse")
	await _ouvrir_sans_animation()
	assert_eq((pivot.get_node("Meuble/Cadran_3") as CadranP02).symbole_affiche(), "cle", "ouvert : cadrans sur la solution")


func test_etagere_fermee_bloque_le_reduit() -> void:
	var fin := await _marcher(Vector3(-20.3, 0.1, 2.2), 90.0, 120)
	assert_gt(fin.x, -21.5, "l'étagère fermée bouche l'ouverture")


func test_passage_ouvert_mene_a_l_escalier() -> void:
	await _ouvrir_sans_animation()
	var fin := await _marcher(Vector3(-20.3, 0.1, 2.4), 90.0, 150)
	assert_lt(fin.x, -22.6, "on entre dans le réduit")
	assert_gt(fin.y, -0.2, "le palier est à niveau")


func test_descendre_puis_remonter_l_escalier() -> void:
	await _ouvrir_sans_animation()
	var bas := await _marcher(Vector3(-23.0, 0.1, 2.5), 180.0, 300)
	assert_lt(bas.y, -3.2, "en bas de l'escalier")
	assert_gt(bas.z, 7.0, "dans la salle")
	assert_true(joueur.is_on_floor())
	assert_true(Jeu.etat.a_drapeau("entree_base"), "M02.25 : entrée dans la base")
	var haut := await _marcher(Vector3(-23.0, -3.3, 7.6), 0.0, 300)
	assert_gt(haut.y, -0.1, "remonté au baraquement 6")
	assert_lt(haut.z, 2.95)


func test_on_ne_tombe_pas_hors_de_l_escalier() -> void:
	await _ouvrir_sans_animation()
	for lacet in [90.0, -90.0]:
		var fin := await _marcher(Vector3(-23.0, -1.6, 4.8), lacet, 90)
		assert_between(fin.x, -23.65, -22.35, "reste entre les habillages")
		assert_gt(fin.y, -3.5)


func test_point_sur_de_la_base() -> void:
	Jeu.etat.point_sur = QueteM02.POINT_BASE
	var c2: Node3D = load(CAMP).instantiate()
	add_child_autofree(c2)
	var j: JoueurPC = c2.get_node("JoueurPC")
	var p: Node3D = c2.find_child("safe_spawn_base", true, false)
	assert_almost_eq(j.global_position.x, p.global_position.x, 0.5)
	await wait_physics_frames(20)
	assert_true(j.is_on_floor())
	assert_almost_eq(j.global_position.y, -3.4, 0.15)


func test_lumieres_de_la_base_reservees_a_la_base() -> void:
	var base := camp.get_node("base_common")
	var salle: MeshInstance3D = base.get_node("Salle").find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(salle.layers, 2, "la salle n'est que sur la couche de la base")
	var lampe: OmniLight3D = base.get_node("LampeBase_1/Lumiere")
	assert_eq(lampe.light_cull_mask, 2)
	var soleil: DirectionalLight3D = camp.get_node("Soleil")
	assert_eq(soleil.light_cull_mask & 2, 0, "le soleil ne traverse pas le sol")
	var lit: MeshInstance3D = camp.find_child("bed_6_1", true, false).find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(lit.layers & 2, 0, "les lampes de la base n'éclairent pas le baraquement")
