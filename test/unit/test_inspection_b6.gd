extends GutTest
## M02, partie 3, dans la scène du camp : le bureau, les trois objets de l'inspection et leurs places
## (étiquette, silhouette, large zone de pose), l'objet tenu devant la caméra, l'étagère qui se
## referme quand on entre dans la chambrée puis se rouvre après la visite, Kranz et Enzo à la porte,
## Olek qui descend à la base, le carnet et le tableau des missions, une partie rechargée en cours de route.

const CAMP := "res://scenes/camp/camp_c01.tscn"
const M02_EN_BAS := ["M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02"]
var camp: Node3D
var joueur: JoueurPC
var pivot: MeublePivotant
var rangement: RangementInspection


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	camp = load(CAMP).instantiate()
	add_child_autofree(camp)
	joueur = camp.get_node("JoueurPC")
	pivot = camp.find_child("cabinet_pivot", true, false) as MeublePivotant
	rangement = camp.find_child("inspection_b6", true, false) as RangementInspection
	await wait_physics_frames(2)


func after_all() -> void:
	Jeu.nouvelle_partie()


## Le tour de la Taupinière est fait et Ada a annoncé l'inspection.
func _annoncer() -> void:
	for d in M02_EN_BAS:
		Jeu.etat.definir_drapeau(d)
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	Jeu.etat.definir_drapeau("inspection_proposee")
	Jeu.objectif_change.emit(Jeu.objectif())


static func _interactif(n: Node) -> Interactif:
	for c in n.get_children():
		if c is Interactif:
			return c
	return null


## Le joueur debout en pos, regard au lacet et au tangage donnés (degrés) ; rend l'objet visé.
func _viser(pos: Vector3, lacet_deg: float, tangage_deg: float) -> Interactif:
	joueur.global_position = pos
	joueur.velocity = Vector3.ZERO
	joueur._lacet = deg_to_rad(lacet_deg)
	joueur.rotation.y = joueur._lacet
	joueur._tangage = deg_to_rad(tangage_deg)
	joueur.tete.rotation.x = joueur._tangage
	await wait_physics_frames(3)
	joueur.mettre_a_jour_cible()
	return joueur.cible


func test_bureau_objets_et_places_presents() -> void:
	assert_not_null(camp.find_child("Pupitre", true, false), "le bureau du baraquement 6")
	assert_not_null(rangement)
	for id: String in QueteM02.OBJETS_INSPECTION:
		var objet := rangement.get_node(id) as Node3D
		var i := _interactif(objet)
		assert_eq([i.id_entite, i.id_action], [id, "prendre"])
		var place := rangement.get_node("place_" + id) as Node3D
		var p := _interactif(place)
		assert_eq([p.id_entite, p.id_action], ["place_" + id, "poser"])
		assert_ne((place.get_node("Etiquette") as Label3D).text, "", "étiquette écrite : " + id)
		var zone := (p.get_node("Zone") as CollisionShape3D).shape as BoxShape3D
		assert_gt(minf(zone.size.x, zone.size.z), 0.39, "large volume d'accroche : " + id)
		# Avant l'annonce d'Ada : l'objet traîne (on peut le regarder), pas de silhouette, place coupée.
		assert_true(objet.visible)
		assert_true(i.actif)
		assert_false((place.get_node("Silhouette") as Node3D).visible)
		assert_false((place.get_node("Range") as Node3D).visible)
		assert_false(p.actif)
		assert_eq(p.collision_layer, 0, "une place coupée ne se vise pas")
	var lit := camp.find_child("bed_6_2", true, false)
	assert_eq(lit.get_node("Modele").scene_file_path, "res://assets/objets/lit_superpose_defait.gltf", "le lit du joueur attend sa couverture")
	for n in ["zone_chambree_06", "zone_escalier_base", "poste_kranz_porte", "poste_enzo_porte", "poste_olek_base"]:
		assert_not_null(camp.find_child(n, true, false), n)


func test_pendant_l_inspection_silhouettes_et_zones_de_pose() -> void:
	_annoncer()
	for id: String in QueteM02.OBJETS_INSPECTION:
		var place := rangement.get_node("place_" + id) as Node3D
		var silhouette := place.get_node("Silhouette") as Node3D
		assert_true(silhouette.visible, id)
		var mi := silhouette.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var mat := mi.material_override as StandardMaterial3D
		assert_eq(mat.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA, "silhouette en fantôme : " + id)
		assert_eq(mi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_true(_interactif(place).actif, id)
		assert_eq(_interactif(place).collision_layer, Interactif.COUCHE)


func test_prendre_puis_poser_dans_la_scene() -> void:
	_annoncer()
	var tasse := rangement.get_node("cup") as Node3D
	assert_true(Jeu.interagir_avec(_interactif(tasse)))
	assert_false(tasse.visible, "la tasse a quitté le poêle")
	assert_false(_interactif(tasse).actif)
	var main := joueur.get_node("Tete/Camera3D/ObjetEnMain") as Node3D
	assert_eq(main.get_child_count(), 1, "la tasse est en main, devant la caméra")
	var modele := main.get_child(0) as Node3D
	assert_eq(modele.scene_file_path, QueteM02.OBJETS_INSPECTION.cup.modele)
	for v: GeometryInstance3D in modele.find_children("*", "GeometryInstance3D", true, false):
		assert_eq(v.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(v.layers, 1, "en surface : la couche du soleil")
	var texte: String = (camp.get("texte_carnet") as RichTextLabel).text
	assert_string_contains(texte, "Tasse : en main. Sa place : sur la table.")
	var place := rangement.get_node("place_cup") as Node3D
	assert_true(Jeu.interagir_avec(_interactif(place)))
	assert_eq(main.get_child_count(), 0, "mains libres")
	assert_true((place.get_node("Range") as Node3D).visible, "la tasse est sur la table")
	assert_false((place.get_node("Silhouette") as Node3D).visible)
	assert_false(_interactif(place).actif)
	assert_false(tasse.visible)


func test_on_vise_la_place_de_la_couverture_plutot_que_le_lit() -> void:
	# Hors inspection, le pied du lit 6-2 ne donne pas de place de pose (au plus le lit de M01).
	var avant := await _viser(Vector3(-17.9, 0, 0.6), 0.0, -40.0)
	assert_true(avant == null or avant.id_entite == "bed_6_2")
	_annoncer()
	var vise := await _viser(Vector3(-17.9, 0, 0.6), 0.0, -40.0)
	assert_not_null(vise)
	assert_eq(vise.id_entite, "place_blanket", "la zone de pose englobe la couchette")
	# Et les deux autres places se visent debout, de face.
	vise = await _viser(Vector3(-13.4, 0, 0.0), 0.0, -45.0)
	assert_eq(vise.id_entite if vise else "", "place_service_book")
	vise = await _viser(Vector3(-9.75, 0, 2.3), 90.0, -45.0)
	assert_eq(vise.id_entite if vise else "", "place_cup")


func test_l_etagere_se_referme_puis_se_rouvre() -> void:
	_annoncer()
	Jeu.etat_remplace.emit()
	await wait_physics_frames(2)
	assert_true(pivot.est_ouvert())
	pivot.duree = 0.2
	# Le joueur remonte dans la chambrée : la zone prévient le jeu, l'étagère pivote.
	joueur.global_position = Vector3(-12.0, 0, 2.0)
	await wait_physics_frames(6)
	assert_true(Jeu.etat.a_drapeau("passage_referme"))
	await wait_seconds(0.5)
	assert_true(pivot.est_ferme(), "refermée pendant l'inspection")
	var forme: CollisionShape3D = pivot.get_node("Meuble/Collision/Forme")
	assert_false(forme.disabled, "et de nouveau solide")
	Jeu.etat.definir_drapeau("inspection_c01_done")
	Jeu.etat.definir_drapeau("M02_done")
	Jeu.objectif_change.emit(Jeu.objectif())
	await wait_seconds(0.5)
	assert_true(pivot.est_ouvert(), "rouverte après la visite")


func test_l_etagere_ne_se_referme_pas_sur_le_joueur() -> void:
	_annoncer()
	Jeu.etat_remplace.emit()
	await wait_physics_frames(2)
	assert_true(pivot.est_ouvert())
	Jeu.etat.definir_drapeau("passage_referme")
	pivot.duree = 0.2
	joueur.global_position = pivot.global_position + Vector3(0.6, 0.1, 0.6)
	await wait_physics_frames(2)
	Jeu.objectif_change.emit(Jeu.objectif())
	await wait_seconds(0.5)
	assert_true(pivot.est_ouvert(), "elle attend que le joueur sorte de sa course")
	joueur.global_position = Vector3(-12.0, 0, 2.0)
	await wait_seconds(0.6)
	assert_true(pivot.est_ferme())


func test_kranz_et_enzo_attendent_a_la_porte() -> void:
	var kranz := camp.find_child("npc_kranz", true, false) as Node3D
	var enzo := camp.find_child("npc_enzo", true, false) as Node3D
	var vie: AnimationRepos = enzo.get_node("AnimationRepos")
	var depart_k := kranz.global_transform
	var depart_e := enzo.global_transform
	assert_false(vie.trajet.is_empty(), "Enzo fait les cent pas")
	_annoncer()
	for p in [[kranz, "poste_kranz_porte"], [enzo, "poste_enzo_porte"]]:
		var poste := camp.find_child(p[1], true, false) as Node3D
		assert_almost_eq((p[0] as Node3D).global_position.distance_to(poste.global_position), 0.0, 0.01, p[1])
		for v: GeometryInstance3D in (p[0] as Node3D).find_children("*", "GeometryInstance3D", true, false):
			assert_eq(v.layers & 2, 0, "en surface : pas les lampes de la cave")
	assert_true(vie.trajet_suspendu())
	assert_true(vie.trajet.is_empty(), "Enzo reste à la porte")
	# La porte du baraquement est à l'ouest des deux : ils la regardent.
	var porte := Vector3(-8.0, 0, 2.0)
	var devant := -kranz.global_transform.basis.z
	assert_gt(devant.dot((porte - kranz.global_position).normalized()), 0.9, "Kranz regarde la porte")
	await wait_seconds(0.3)
	assert_almost_eq(enzo.global_position.distance_to(camp.find_child("poste_enzo_porte", true, false).global_position), 0.0, 0.01)
	# Après la visite, quand le joueur redescend, ils reprennent leur place.
	for d in ["inspection_c01_done", "M02_done"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_almost_eq(kranz.global_position.distance_to(camp.find_child("poste_kranz_porte", true, false).global_position), 0.0, 0.01, "toujours à la porte juste après le verdict")
	Jeu.entrer_zone("escalier_base")
	assert_almost_eq(kranz.global_position.distance_to(depart_k.origin), 0.0, 0.01)
	assert_almost_eq(enzo.global_position.distance_to(depart_e.origin), 0.0, 0.01)
	assert_false(vie.trajet_suspendu())
	assert_false(vie.trajet.is_empty(), "Enzo reprend ses cent pas")


func test_olek_descend_a_la_base_apres_la_visite() -> void:
	var olek := camp.find_child("npc_olek", true, false) as Node3D
	var poste := camp.find_child("poste_olek_base", true, false) as Node3D
	var depart := olek.global_position
	_annoncer()
	for d in ["inspection_c01_done", "M02_done"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_almost_eq(olek.global_position.distance_to(depart), 0.0, 0.01, "encore au baraquement")
	Jeu.entrer_zone("escalier_base")
	assert_almost_eq(olek.global_position.distance_to(poste.global_position), 0.0, 0.01)
	var maillages := olek.find_children("*", "GeometryInstance3D", true, false)
	assert_gt(maillages.size(), 0)
	for v: GeometryInstance3D in maillages:
		assert_eq(v.layers, 2, "Olek reçoit la lumière de la base : " + v.name)
	var tableau := camp.find_child("TableauMissions", true, false) as Node3D
	var ecart := olek.global_position - tableau.global_position
	assert_lt(Vector2(ecart.x, ecart.z).length(), 1.5, "près du tableau")


func test_le_tableau_des_missions_a_trois_fiches() -> void:
	var t := camp.find_child("TableauMissions", true, false)
	assert_eq((t.get_node("Fiche_3") as Label3D).text, "", "fiche blanche avant l'annonce")
	_annoncer()
	assert_eq((t.get_node("Fiche_3") as Label3D).text, "Inspection du colonel")
	assert_eq((t.get_node("Statut_3") as Label3D).text, "EN COURS")
	Jeu.etat.definir_drapeau("inspection_c01_done")
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_eq((t.get_node("Statut_3") as Label3D).text, "RÉGLÉE")


func test_une_partie_rechargee_en_pleine_inspection() -> void:
	_annoncer()
	for d in ["passage_referme", "range_cup"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.etat.checkpoint("CP02A", QueteM02.POINT_BASE)
	var c2: Node3D = load(CAMP).instantiate()
	add_child_autofree(c2)
	await wait_physics_frames(2)
	var j2 := c2.get_node("JoueurPC") as Node3D
	assert_lt(j2.global_position.distance_to(c2.find_child(QueteM02.POINT_BASE, true, false).global_position), 0.3, "reprise au point sûr de la base")
	assert_true((c2.find_child("cabinet_pivot", true, false) as MeublePivotant).est_ferme(), "étagère fermée d'emblée")
	var r2 := c2.find_child("inspection_b6", true, false)
	assert_true((r2.get_node("place_cup/Range") as Node3D).visible, "la tasse rangée le reste")
	assert_true((r2.get_node("blanket") as Node3D).visible, "la couverture traîne toujours")
	var kranz := c2.find_child("npc_kranz", true, false) as Node3D
	assert_almost_eq(kranz.global_position.distance_to(c2.find_child("poste_kranz_porte", true, false).global_position), 0.0, 0.01)
