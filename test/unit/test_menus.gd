extends GutTest
## Menu principal, pause et options (v22) : réglages enregistrés, navigation, actions.

const FICHIER := "user://tests_options.cfg"


func after_each() -> void:
	get_tree().paused = false
	if FileAccess.file_exists(FICHIER):
		DirAccess.remove_absolute(FICHIER)


func test_reglages_aller_retour_et_valeurs_refusees() -> void:
	var r := Reglages.new()
	r.definir("sensibilite", 8)
	r.definir("noms_pnj", false)
	r.definir("volume", 33)
	assert_eq(r.valeurs.volume, Reglages.DEFAUTS.volume, "valeur hors liste refusée")
	assert_eq(r.sauver(FICHIER), OK)
	var r2 := Reglages.charger(FICHIER)
	assert_eq(r2.valeurs.sensibilite, 8)
	assert_false(r2.valeurs.noms_pnj)
	assert_almost_eq(Reglages.new().sensibilite_souris(), 0.0025, 0.00001, "5 = réglage d'origine")


func test_faire_defiler_boucle() -> void:
	var r := Reglages.new()
	r.faire_defiler("vr_rotation", -1)
	assert_eq(r.valeurs.vr_rotation, 0, "30 -> continue en reculant")
	assert_string_contains(r.texte("vr_rotation"), "continue")
	r.faire_defiler("vr_rotation", 1)
	assert_eq(r.valeurs.vr_rotation, 30)


func test_menu_principal_sans_partie_saute_continuer() -> void:
	var m := MenuListe.principal("")
	assert_false(m.entrees[0].actif, "Continuer grisé")
	assert_eq(m.entrees[m.selection].id, "nouvelle")
	m.deplacer(-1)
	assert_eq(m.entrees[m.selection].id, "quitter", "on saute l'entrée grisée en boucle")
	var avec := MenuListe.principal("12 min de jeu")
	assert_eq(avec.valider(), "continuer")


func test_options_changent_les_reglages() -> void:
	var r := Reglages.new()
	var o := MenuListe.sous_menu("options_affichage", r, false)
	var recu := [0]
	o.reglage_change.connect(func() -> void: recu[0] += 1)
	o.selection = 2
	assert_eq(o.entrees[2].reglage, "noms_pnj")
	assert_eq(o.valider(), "", "un réglage avance d'un cran au lieu de valider")
	assert_false(r.valeurs.noms_pnj)
	assert_eq(recu[0], 1)
	assert_has(MenuListe.cles_options(true), "vr_rotation")
	assert_does_not_have(MenuListe.cles_options(true), "sensibilite", "pas de souris en VR")


func test_pause_dans_le_camp() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	add_child_autofree(camp)
	await get_tree().process_frame
	camp.ouvrir_pause()
	assert_true(get_tree().paused)
	assert_true(camp.menu.ouvert)
	assert_eq(camp.menu.liste.titre, "Pause")
	camp._sur_choix_menu("options")
	assert_eq(camp.menu.liste.titre, "Options")
	camp.menu.revenir()
	assert_eq(camp.menu.liste.titre, "Pause", "Retour ramène à la pause")
	assert_eq(camp.menu.liste.entrees[camp.menu.liste.selection].id, "options", "sur l'entrée Options")
	camp._sur_choix_menu("reprendre")
	assert_false(get_tree().paused)
	assert_false(camp.menu.ouvert)


## Cahier C01 : depuis le souterrain, on revient au dernier point sûr même meuble fermé, après confirmation.
func test_revenir_au_dernier_point_sur() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	Jeu.etat.point_sur = QueteM02.POINT_BASE
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	add_child_autofree(camp)
	await get_tree().process_frame
	var base: Node3D = camp.find_child("safe_spawn_base", true, false)
	var b6: Node3D = camp.find_child("spawn_barracks_06", true, false)
	camp.joueur.global_position = Vector3(-18.0, 0.1, 9.0)
	Jeu.checkpoint("CP02A", QueteM02.POINT_B6)
	camp.ouvrir_pause()
	camp._sur_choix_menu("point_sur")
	assert_eq(camp.menu.liste.titre, MenuListe.TITRE_POINT_SUR, "confirmation demandée")
	camp._sur_choix_menu("rester")
	assert_eq(camp.menu.liste.titre, "Pause", "« Non » ramène à la pause sans bouger")
	assert_almost_eq(camp.joueur.global_position.z, 9.0, 0.01)
	camp._sur_choix_menu("point_sur")
	camp._sur_choix_menu("aller_point_sur")
	assert_false(get_tree().paused)
	assert_almost_eq(camp.joueur.global_position.distance_to(b6.global_position), 0.0, 0.01, "au dernier point sûr")
	assert_almost_eq(camp.joueur._lacet, b6.global_rotation.y, 0.001, "le regard suit l'orientation du point")
	assert_gt(b6.global_position.distance_to(base.global_position), 3.0)
	Jeu.nouvelle_partie()


func test_noms_des_pnj_masquables() -> void:
	var camp: Node = load("res://scenes/camp/camp_c01.tscn").instantiate()
	add_child_autofree(camp)
	await get_tree().process_frame
	var noms := camp.find_children("Nom", "Label3D", true, false)
	assert_gt(noms.size(), 3)
	Jeu.reglages.valeurs.noms_pnj = false
	Jeu.reglages_changes.emit()
	assert_false((noms[0] as Label3D).visible)
	Jeu.reglages.valeurs.noms_pnj = true
	Jeu.reglages_changes.emit()
	assert_true((noms[0] as Label3D).visible)


func test_menu_principal_s_ouvre_devant_le_camp() -> void:
	var m: Node = load("res://scenes/menu_principal.tscn").instantiate()
	add_child_autofree(m)
	await get_tree().process_frame
	assert_not_null(m.get_node_or_null("Decor/vallee"), "le décor du camp")
	assert_null(m.get_node_or_null("Decor/JoueurPC"), "sans joueur")
	assert_true(m.menu.ouvert)
	assert_eq(m.menu.liste.titre, "Opération ni vu ni connu")
