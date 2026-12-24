extends GutTest
## M02 dans la scène du camp : étagère pivotante et cadrans, escalier de la Taupinière (on descend,
## on remonte, on ne tombe pas), point sûr de la base, éclairage réservé à la base ; partie 2 :
## tableaux, plan, coffre, Ada qui descend, sortie de service dans les deux sens.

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
	Jeu.etat.definir_drapeau("base_open")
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


func test_entites_de_la_base_partie_2() -> void:
	var actions := {}
	var liste := []
	_interactifs(camp, liste)
	for o in liste:
		actions[o.id_entite] = [o.id_action, o.id_indice]
	assert_eq(actions.get("quest_board"), ["examiner", "CL_BOARD"])
	assert_eq(actions.get("evidence_board"), ["preuves", "CL_EVIDENCE"])
	assert_eq(actions.get("chest_base"), ["examiner", "CL_CHEST"])
	assert_eq(actions.get("map_base"), ["examiner", "CL_MAP"])
	assert_eq(actions.get("exit_service"), ["sortie", "CL_EXIT"])
	assert_eq(actions.get("hatch_service"), ["trappe", ""])
	for id in [QueteM02.POINT_SERVICE_BASE, QueteM02.POINT_SERVICE_SURFACE, "poste_ada_base"]:
		assert_not_null(camp.find_child(id, true, false), id)


func test_tableau_des_missions_ecrit_selon_la_partie() -> void:
	var t := camp.find_child("TableauMissions", true, false)
	assert_eq((t.get_node("Fiche_1") as Label3D).text, TableauMissions.FICHES[0])
	assert_eq((t.get_node("Statut_2") as Label3D).text, "EN COURS")
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_eq((t.get_node("Statut_2") as Label3D).text, "RÉGLÉE")
	var p := camp.find_child("TableauPreuves", true, false)
	assert_eq((p.get_node("Fiche_2") as Label3D).text, "QUI ?")


func test_la_preuve_s_epingle_sous_origine() -> void:
	var p := camp.find_child("TableauPreuves", true, false) as Node3D
	var fiche := p.get_node("PreuveOrigine") as Node3D
	assert_false(fiche.visible, "rien d'épinglé avant la fin de M03")
	Jeu.etat.definir_drapeau("HN01_classee")
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_true(fiche.visible)
	assert_eq((fiche.get_node("Code") as Label3D).text, "HN-01")
	var titre := p.get_node("Fiche_1") as Label3D
	assert_eq(titre.text, "ORIGINE ?")
	assert_almost_eq(fiche.position.x, titre.position.x, 0.03, "sous la fiche ORIGINE")
	assert_lt(fiche.position.y + 0.06, titre.position.y - 0.015, "sous son titre, sans le cacher")
	assert_gt(fiche.position.z - 0.001, 0.025, "devant la fiche du tableau")
	var m: MeshInstance3D = fiche.get_node("Papier")
	assert_eq(m.layers, EclairageBase.COUCHE, "éclairée par les lampes de la base")
	# Le point de reprise de la fin du chapitre fait face au tableau, à un pas.
	var point := camp.find_child(QueteM03.POINT_TABLEAU, true, false) as Node3D
	var vers := p.global_position - point.global_position
	vers.y = 0.0
	assert_gt((-point.global_transform.basis.z).dot(vers.normalized()), 0.95)
	assert_lt(vers.length(), 1.5)


func test_la_trappe_est_au_dessus_de_l_echelle_et_dehors() -> void:
	var echelle: Node3D = camp.find_child("EchelleService", true, false)
	var trappe: Node3D = camp.find_child("TrappeService", true, false)
	assert_almost_eq(trappe.global_position.x, echelle.global_position.x, 0.01)
	assert_almost_eq(trappe.global_position.z, echelle.global_position.z, 0.01)
	var m: MeshInstance3D = trappe.find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(m.layers & 2, 0, "la trappe est en surface : soleil, pas les lampes de la cave")
	var e: MeshInstance3D = echelle.find_children("*", "MeshInstance3D", true, false)[0]
	assert_eq(e.layers, 2, "l'échelle est dans la base")


func test_ada_descend_a_la_base_quand_on_y_entre() -> void:
	var ada: Node3D = camp.find_child("npc_ada", true, false)
	var poste: Node3D = camp.find_child("poste_ada_base", true, false)
	var depart := ada.global_position
	assert_gt(depart.y, -0.5, "Ada commence au baraquement 6")
	Jeu.entrer_zone("base_common")
	assert_almost_eq(ada.global_position.distance_to(poste.global_position), 0.0, 0.01)
	assert_almost_eq(ada.global_rotation.y, poste.global_rotation.y, 0.01)
	var maillages := ada.find_children("*", "GeometryInstance3D", true, false)
	assert_gt(maillages.size(), 0)
	for v: GeometryInstance3D in maillages:
		assert_eq(v.layers, 2, "Ada reçoit la lumière de la base, pas le soleil : " + v.name)
	Jeu.nouvelle_partie()
	assert_almost_eq(ada.global_position.distance_to(depart), 0.0, 0.01, "nouvelle partie : Ada remonte")
	for v: GeometryInstance3D in maillages:
		assert_eq(v.layers & 2, 0, v.name)


func test_une_partie_chargee_en_bas_y_trouve_ada() -> void:
	Jeu.etat.definir_drapeau("entree_base")
	var c2: Node3D = load(CAMP).instantiate()
	add_child_autofree(c2)
	var ada: Node3D = c2.find_child("npc_ada", true, false)
	var poste: Node3D = c2.find_child("poste_ada_base", true, false)
	assert_almost_eq(ada.global_position.distance_to(poste.global_position), 0.0, 0.01)


func test_sortie_de_service_remonte_puis_redescend() -> void:
	for d in ["M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02"]:
		Jeu.etat.definir_drapeau(d)
	var surface: Node3D = camp.find_child(QueteM02.POINT_SERVICE_SURFACE, true, false)
	var bas: Node3D = camp.find_child(QueteM02.POINT_SERVICE_BASE, true, false)
	joueur.global_transform = bas.global_transform
	await wait_physics_frames(5)
	var echelle := camp.find_child("exit_service", true, false) as Interactif
	assert_true(Jeu.interagir_avec(echelle), "examiner l'échelle note la sortie")
	assert_lt(joueur.global_position.distance_to(bas.global_position), 0.3, "examiner ne fait pas monter")
	assert_true(Jeu.interagir_avec(echelle))
	assert_almost_eq(joueur.global_position.distance_to(surface.global_position), 0.0, 0.01)
	var voile: VoileFondu = camp.get("voile")
	assert_almost_eq(voile.opacite, 1.0, 0.01, "noir pendant le déplacement")
	await wait_physics_frames(20)
	assert_true(joueur.is_on_floor(), "on sort debout dans l'allée")
	assert_almost_eq(joueur.global_position.y, 0.0, 0.15)
	await wait_seconds(0.8)
	assert_eq(voile.opacite, 0.0, "l'image revient")
	var trappe := camp.find_child("hatch_service", true, false) as Interactif
	assert_true(Jeu.interagir_avec(trappe))
	await wait_physics_frames(20)
	assert_true(joueur.is_on_floor())
	assert_almost_eq(joueur.global_position.y, -3.4, 0.15)
	assert_lt(joueur.global_position.distance_to(bas.global_position), 0.3)


func test_la_trappe_ne_s_ouvre_pas_avant_d_avoir_vu_la_sortie() -> void:
	var trappe := camp.find_child("hatch_service", true, false) as Interactif
	var avant := joueur.global_position
	assert_false(Jeu.interagir_avec(trappe))
	await wait_physics_frames(2)
	assert_lt(joueur.global_position.distance_to(avant), 0.3)
