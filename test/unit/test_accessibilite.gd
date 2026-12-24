extends GutTest
## L'accessibilité (V0.5, partie 3 ; doc 05, recette T36) : touches du clavier et de la manette
## personnalisables et gardées, aides à l'écran qui suivent les touches, options en rubriques, taille
## des textes, textes sur fond sombre, sous-titres des bruits, et en VR les textes dans le casque
## (notification, objectif, invite, carnet) et le bouton pour examiner au choix.

const CAMP := "res://scenes/camp/camp_c01.tscn"
const FICHIER_OPTIONS := "user://test_options_accessibilite.cfg"


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	Jeu.reglages = Reglages.new()
	ControlesJeu.appliquer({})


func after_each() -> void:
	ModeJeu.force = ""
	get_tree().paused = false
	ControlesJeu.appliquer({})
	get_tree().root.content_scale_factor = 1.0


func after_all() -> void:
	Jeu.reglages = Reglages.new()
	ControlesJeu.appliquer({})
	Jeu.nouvelle_partie()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FICHIER_OPTIONS))


static func _touche(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	return e


static func _bouton(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	return e


## L'objet interactif d'une entité du camp (le nœud qui porte son id, ou son enfant Interactif).
static func _interactif(racine: Node, id: String) -> Interactif:
	var n := racine.find_child(id, true, false)
	if n is Interactif:
		return n
	for c in n.get_children():
		if c is Interactif:
			return c
	return null


static func _a_la_touche(action: String, code: Key) -> bool:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey and (e as InputEventKey).physical_keycode == code:
			return true
	return false


# --- Touches personnalisables ------------------------------------------------------------------

func test_changer_une_touche_garde_les_fleches() -> void:
	var t := ControlesJeu.reaffecter({}, ControlesJeu.AVANCER, _touche(KEY_I))
	assert_eq(t, {"avancer": {"touche": KEY_I}})
	ControlesJeu.appliquer(t)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.AVANCER), KEY_I)
	assert_false(_a_la_touche(ControlesJeu.AVANCER, KEY_W), "l'ancienne touche ne sert plus")
	assert_true(_a_la_touche(ControlesJeu.AVANCER, KEY_UP), "les flèches restent")
	var stick := InputMap.action_get_events(ControlesJeu.AVANCER).filter(func(e: InputEvent) -> bool: return e is InputEventJoypadMotion)
	assert_eq(stick.size(), 1, "le stick reste")


func test_une_touche_deja_prise_est_echangee() -> void:
	var t := ControlesJeu.reaffecter({}, ControlesJeu.AVANCER, _touche(KEY_S))
	ControlesJeu.appliquer(t)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.AVANCER), KEY_S)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.RECULER), KEY_W, "reculer prend l'ancienne touche d'avancer")
	t = ControlesJeu.reaffecter(t, ControlesJeu.INTERAGIR, _touche(KEY_TAB))
	ControlesJeu.appliquer(t)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.INTERAGIR), KEY_TAB)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.CARNET), KEY_E)
	for a in ControlesJeu.REAFFECTABLES:
		for b in ControlesJeu.REAFFECTABLES:
			if a < b:
				assert_ne(ControlesJeu.touche_principale(a), ControlesJeu.touche_principale(b), "%s / %s" % [a, b])


func test_touches_refusees() -> void:
	for code in [KEY_ESCAPE, KEY_1, KEY_4, KEY_KP_2, KEY_F3, KEY_F4]:
		assert_ne(ControlesJeu.motif_refus(ControlesJeu.INTERAGIR, _touche(code)), "", "touche %d réservée" % code)
		var t := {}
		assert_true(is_same(ControlesJeu.reaffecter(t, ControlesJeu.INTERAGIR, _touche(code)), t), "rien ne change")
	assert_eq(ControlesJeu.motif_refus(ControlesJeu.RECULER, _touche(KEY_UP)), "Flèche haut sert déjà à « Avancer ».")
	assert_ne(ControlesJeu.motif_refus(ControlesJeu.AVANCER, _bouton(JOY_BUTTON_X)), "", "on marche au stick")
	assert_ne(ControlesJeu.motif_refus(ControlesJeu.INTERAGIR, _bouton(JOY_BUTTON_START)), "", "Start : la pause")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_RIGHT
	assert_ne(ControlesJeu.motif_refus(ControlesJeu.INTERAGIR, clic), "")
	assert_eq(ControlesJeu.motif_refus(ControlesJeu.AVANCER, _touche(KEY_UP)), "", "ses propres flèches : permis")


func test_boutons_de_manette_echanges() -> void:
	var t := ControlesJeu.reaffecter({}, ControlesJeu.INTERAGIR, _bouton(JOY_BUTTON_X))
	ControlesJeu.appliquer(t)
	assert_eq(ControlesJeu.bouton(ControlesJeu.INTERAGIR), JOY_BUTTON_X)
	t = ControlesJeu.reaffecter(t, ControlesJeu.INTERAGIR, _bouton(JOY_BUTTON_BACK))
	ControlesJeu.appliquer(t)
	assert_eq(ControlesJeu.bouton(ControlesJeu.INTERAGIR), JOY_BUTTON_BACK)
	assert_eq(ControlesJeu.bouton(ControlesJeu.CARNET), JOY_BUTTON_X, "le carnet prend l'ancien bouton")
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.INTERAGIR), KEY_E, "le clavier ne change pas")


func test_touches_gardees_dans_les_options() -> void:
	var r := Reglages.new()
	r.touches = ControlesJeu.reaffecter({}, ControlesJeu.CARNET, _touche(KEY_C))
	r.touches = ControlesJeu.reaffecter(r.touches, ControlesJeu.INTERAGIR, _bouton(JOY_BUTTON_Y))
	assert_eq(r.sauver(FICHIER_OPTIONS), OK)
	ControlesJeu.appliquer({})
	var relu := Reglages.charger(FICHIER_OPTIONS)
	assert_eq(relu.touches, r.touches, "préférences persistantes (T36)")
	ControlesJeu.appliquer(relu.touches)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.CARNET), KEY_C)
	assert_eq(ControlesJeu.bouton(ControlesJeu.INTERAGIR), JOY_BUTTON_Y)
	ControlesJeu.appliquer({"pause": {"touche": KEY_P}, "carnet": {"touche": KEY_C}})
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.PAUSE), KEY_ESCAPE, "la pause ne se change pas")
	ControlesJeu.appliquer({})
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.CARNET), KEY_TAB, "touches d'origine")


func test_noms_des_touches_et_aides() -> void:
	assert_eq(ControlesJeu.nom_touche(KEY_UP), "Flèche haut")
	assert_eq(ControlesJeu.nom_touche(KEY_SPACE), "Espace")
	assert_eq(ControlesJeu.nom_touche(KEY_KP_1), "1 (pavé)")
	assert_eq(ControlesJeu.nom_bouton(JOY_BUTTON_LEFT_SHOULDER), "LB")
	assert_eq(ControlesJeu.invite(ControlesJeu.INTERAGIR), "[E] / [A]")
	assert_eq(ControlesJeu.decrire(ControlesJeu.AVANCER), "Avancer : W (manette : stick gauche)")
	assert_eq(ControlesJeu.decrire(ControlesJeu.CARNET), "Ouvrir le carnet : Tab (manette : Back)")
	ControlesJeu.appliquer(ControlesJeu.reaffecter({}, ControlesJeu.INTERAGIR, _touche(KEY_F)))
	assert_eq(ControlesJeu.invite(ControlesJeu.INTERAGIR), "[F] / [A]")
	assert_string_contains(ControlesJeu.texte_aide(), "F ou A : examiner")
	assert_string_contains(ControlesJeu.texte_aide(), "W A S D (ou flèches)")


# --- Menus : rubriques et écran des touches -----------------------------------------------------

func test_options_en_rubriques() -> void:
	var pc := MenuListe.options(Reglages.new(), false).entrees.map(func(e: Dictionary) -> String: return e.id)
	assert_eq(pc, ["options_son", "options_affichage", "options_commandes", "retour"])
	var vr := MenuListe.options(Reglages.new(), true).entrees.map(func(e: Dictionary) -> String: return e.id)
	assert_eq(vr, ["options_son", "options_affichage", "options_commandes", "options_vr", "retour"])
	# Chaque réglage est quelque part (sur PC ou en VR), et une seule fois.
	var vus := MenuListe.cles_options(false) + MenuListe.cles_options(true)
	for cle in Reglages.DEFAUTS:
		assert_has(vus, cle, cle)
	for vr_ou_pc in [false, true]:
		var cles := MenuListe.cles_options(vr_ou_pc)
		for cle in cles:
			assert_eq(cles.count(cle), 1, "%s en double" % cle)
		for id in MenuListe.RUBRIQUES:
			var m := MenuListe.sous_menu(id, Reglages.new(), vr_ou_pc)
			if m:
				assert_lte(m.entrees.size(), 8, "%s tient à l'écran" % id)
	assert_has(MenuListe.cles_rubrique("options_affichage", false), "plein_ecran")
	assert_does_not_have(MenuListe.cles_rubrique("options_affichage", true), "plein_ecran")
	assert_null(MenuListe.sous_menu("touches", Reglages.new(), true), "pas de clavier en VR")


func test_naviguer_dans_les_rubriques() -> void:
	var menu := VueMenu.new()
	menu.reglages = Jeu.reglages
	add_child_autofree(menu)
	var recus := []
	menu.choisi.connect(func(id: String) -> void: recus.append(id))
	assert_true(menu.gerer("options"))
	assert_eq(menu.liste.titre, "Options")
	assert_true(menu.gerer("options_son"))
	assert_eq(menu.liste.titre, "Son et sous-titres")
	assert_eq(menu.liste.entrees[4].reglage, "sous_titres")
	menu.revenir()
	assert_eq(recus, ["options"], "retour : vers les options")
	menu.gerer("options")
	assert_eq(menu.liste.entrees[menu.liste.selection].id, "options_son", "sélection sur la rubrique quittée")
	menu.revenir()
	assert_eq(recus[-1], "retour", "des options : retour au menu d'avant")
	assert_false(menu.gerer("reprendre"), "le reste est à la scène")


func test_ecran_des_touches() -> void:
	var menu := VueMenu.new()
	menu.reglages = Jeu.reglages
	add_child_autofree(menu)
	menu.gerer("options_commandes")
	var ids := menu.liste.entrees.map(func(e: Dictionary) -> String: return e.id)
	assert_has(ids, "touches")
	menu.gerer("touches")
	assert_eq(menu.liste.titre, MenuListe.TITRE_TOUCHES)
	assert_eq(menu.liste.texte(menu.liste.indice("touche:interagir")), "Examiner, parler, continuer : E (manette : A)")
	# Choisir l'action, puis appuyer sur la nouvelle touche.
	menu.liste.selection = menu.liste.indice("touche:interagir")
	menu.gerer("touche:interagir")
	assert_eq(menu.attente, "interagir")
	assert_string_contains(menu.liste.titre_complet(), "Appuyez sur la nouvelle touche")
	menu._input(_touche(KEY_F))
	assert_eq(menu.attente, "")
	assert_eq(Jeu.reglages.touches.interagir.touche, KEY_F)
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.INTERAGIR), KEY_F, "appliquée tout de suite")
	assert_eq(menu.liste.message, "« Examiner, parler, continuer » : F.")
	assert_eq(menu.liste.entrees[menu.liste.selection].id, "touche:interagir", "on reste sur la ligne")
	assert_string_contains(menu.liste.texte(menu.liste.selection), ": F (manette : A)")
	# Échap annule ; une touche réservée est refusée avec la raison.
	menu.gerer("touche:carnet")
	menu._input(_touche(KEY_ESCAPE))
	assert_eq(menu.liste.message, "Touche inchangée.")
	assert_false(Jeu.reglages.touches.has("carnet"))
	menu.gerer("touche:avancer")
	menu.recevoir_touche(_touche(KEY_2))
	assert_string_contains(menu.liste.message, "réservées")
	# Un clic de souris ne compte pas : on attend toujours.
	menu.gerer("touche:carnet")
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	menu._input(clic)
	assert_eq(menu.attente, "carnet")
	menu._input(_bouton(JOY_BUTTON_Y))
	assert_eq(ControlesJeu.bouton(ControlesJeu.CARNET), JOY_BUTTON_Y)
	menu.gerer("touches_origine")
	assert_eq(Jeu.reglages.touches, {})
	assert_eq(ControlesJeu.touche_principale(ControlesJeu.INTERAGIR), KEY_E)
	assert_eq(menu.liste.message, "Touches d'origine rétablies.")


func test_les_aides_du_camp_suivent_les_touches() -> void:
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(2)
	Jeu.reglages.touches = ControlesJeu.reaffecter({}, ControlesJeu.INTERAGIR, _touche(KEY_F))
	Jeu.reglages_modifies()
	assert_string_contains(camp.aide.text, "F ou A : examiner")
	camp._sur_cible(_interactif(camp, "notice_assignment"))
	assert_string_starts_with(camp.invite.text, "[F] / [A]  ")
	assert_true(Jeu.parler("npc_kranz"))
	await wait_process_frames(2)
	assert_eq(camp.conversation.suite.text, "[F] / [A]  continuer")
	assert_false(camp.invite.visible, "pas d'invite pendant une conversation")
	Jeu.conversation_interrompre()
	camp.basculer_carnet()
	assert_string_contains(camp.texte_carnet.text, "Tab] / [lb]Back] pour fermer")


# --- Taille des textes et fond sombre ----------------------------------------------------------

func test_taille_des_textes() -> void:
	assert_eq(Reglages.echelle_interface(100, Vector2(1152, 648)), 1.0)
	assert_almost_eq(Reglages.echelle_interface(125, Vector2(1152, 648)), 1.2, 0.001, "limitée par la fenêtre")
	assert_almost_eq(Reglages.echelle_interface(150, Vector2(1920, 1080)), 1.5, 0.001)
	assert_almost_eq(Reglages.echelle_interface(150, Vector2(1280, 720)), 1.3333, 0.001)
	assert_eq(Reglages.echelle_interface(150, Vector2(800, 500)), 1.0, "jamais plus petit qu'à 100 %")
	var r := Reglages.new()
	r.definir("taille_textes", 125)
	assert_eq(r.texte("taille_textes"), "Taille des textes : 125 %")
	r.appliquer_echelle()
	var attendu := Reglages.echelle_interface(125, Vector2(get_tree().root.size))
	assert_almost_eq(get_tree().root.content_scale_factor, attendu, 0.001)
	r.definir("taille_textes", 100)
	r.appliquer_echelle()
	assert_eq(get_tree().root.content_scale_factor, 1.0)


func test_fond_sombre_sur_pc() -> void:
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(2)
	assert_false((camp.get("notification") as Label).has_theme_stylebox_override("normal"), "sans réglage : l'allure d'avant")
	assert_true(camp.sous_titres.has_theme_stylebox_override("normal"), "les sous-titres ont toujours leur plaque")
	Jeu.reglages.definir("contraste", true)
	Jeu.reglages_modifies()
	for l: Label in [(camp.get("notification") as Label), camp.objectif, camp.invite, camp.aide]:
		assert_true(l.has_theme_stylebox_override("normal"), l.name)
	assert_eq(camp.conversation._fond.bg_color.a, 1.0, "conversation opaque")
	assert_eq(camp.menu._style_cadre.bg_color.a, 1.0, "menus opaques")
	assert_eq((camp.carnet.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a, 1.0, "carnet opaque")
	camp.afficher_notification("")
	camp._process(0.0)
	assert_false((camp.get("notification") as Label).visible, "pas de plaque vide")
	Jeu.reglages.definir("contraste", false)
	Jeu.reglages_modifies()
	assert_false((camp.get("notification") as Label).has_theme_stylebox_override("normal"))


# --- Sous-titres des bruits --------------------------------------------------------------------

func test_sous_titres_des_bruits() -> void:
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(2)
	camp.son.jouer("tampon")
	assert_eq(camp.sous_titres.text, "", "réglage désactivé par défaut")
	Jeu.reglages.definir("sous_titres", true)
	Jeu.reglages_modifies()
	camp.son.jouer("tampon")
	assert_eq(camp.sous_titres.text, "[Coup de tampon]")
	assert_true(camp.sous_titres.visible)
	camp.son.jouer("pas_bois_1")
	camp.son.jouer("ui_valider")
	assert_eq(camp.sous_titres.text, "[Coup de tampon]", "ni les pas ni l'interface")
	camp.son.jouer_a("casier", camp.joueur.global_position + Vector3(40, 0, 0))
	assert_eq(camp.sous_titres.text, "[Coup de tampon]", "trop loin pour être entendu")
	get_tree().call_group(BanqueSons.GROUPE_SOUS_TITRES, "sous_titrer", "meuble", camp.joueur.global_position)
	assert_eq(camp.sous_titres.text, "[Coup de tampon]\n[L'étagère pivote en grondant]", "deux lignes au plus")
	camp.son.jouer("mission")
	assert_eq(camp.sous_titres.text, "[L'étagère pivote en grondant]\n[Petit air de fin de mission]")
	camp.son._vieillir_sous_titres(30.0)
	assert_eq(camp.sous_titres.text, "", "ils s'effacent")
	Jeu.reglages.definir("sous_titres", false)
	Jeu.reglages_modifies()
	camp.son.jouer("tampon")
	assert_eq(camp.sous_titres.text, "")


func test_chaque_sous_titre_a_son_bruit() -> void:
	for id in BanqueSons.SOUS_TITRES:
		assert_not_null(BanqueSons.flux(id), id)
		var t := String(BanqueSons.SOUS_TITRES[id])
		assert_true(t.begins_with("[") and t.ends_with("]"), t)
	for id in ["ui_survol", "ui_valider", "ui_suite", "papier", "prendre", "poser", "indice", "preuve"]:
		assert_false(BanqueSons.SOUS_TITRES.has(id), id)


func test_l_etabli_s_entend_depuis_la_chambree() -> void:
	Jeu.reglages.definir("sous_titres", true)
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(2)
	var source := camp.find_child("SonAtelier", true, false) as AudioStreamPlayer3D
	assert_not_null(source)
	# Juste au-dessus de l'établi, sur le plancher de la chambrée.
	var e := camp.get_world_3d().direct_space_state
	var haut := Vector3(source.global_position.x, 3.0, source.global_position.z)
	var sol := e.intersect_ray(PhysicsRayQueryParameters3D.create(haut, haut + Vector3.DOWN * 4.0, 1))
	assert_false(sol.is_empty())
	camp.joueur.global_position = sol.position + Vector3.UP * 0.05
	await wait_seconds(0.8)
	assert_eq(camp.son.lieu, "dedans", "sous le toit du B6")
	assert_string_contains(camp.sous_titres.text, "sous le plancher")


# --- VR : textes dans le casque, bouton au choix -----------------------------------------------

func _camp_vr() -> Node3D:
	ModeJeu.force = ModeJeu.VR
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(3)
	return camp


func test_textes_dans_le_casque() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	var a: AffichageVR = camp.affichage_vr
	assert_eq(a.get_parent(), vr.camera, "devant le regard")
	assert_string_contains(a.notification.text, "Objectif : ", "l'objectif s'affiche au début")
	camp.afficher_notification("Indice noté au carnet : essai")
	assert_string_contains(a.notification.text, "Indice noté au carnet : essai")
	assert_true(a.notification.visible)
	assert_eq(a.notification.text.count("\n\uFEFF\n"), 1, "deux notifications à la fois au plus, séparées d'une ligne")
	camp._sur_cible(_interactif(camp, "notice_assignment"))
	assert_eq(a.invite.text, "[gâchette]  " + Jeu.libelle(_interactif(camp, "notice_assignment")))
	assert_eq(camp.invite.text, "", "pas d'invite 2D en VR")
	Jeu.reglages.definir("vr_bouton", "grip")
	Jeu.reglages.definir("sous_titres", true)
	Jeu.reglages_modifies()
	assert_string_starts_with(a.invite.text, "[poignée]  ")
	assert_eq(vr.bouton_action, "grip_click")
	assert_eq(camp.bulle_vr.nom_bouton, "poignée")
	camp.son.jouer("cliquetis")
	assert_eq(a.sous_titres.text, "[Quelque chose cliquette, puis « ding »]")
	await wait_process_frames(3)
	assert_gt(a.notification.taille_fond().y, 0.05, "une plaque derrière le texte")


func test_carnet_dans_le_casque() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	var a: AffichageVR = camp.affichage_vr
	for id in ["CL_BED", "CL_PACK", "CL_LOCKER", "CL_BOARD", "CL_MAP", "CL_CHEST"]:
		Jeu.etat.ajouter_indice(id)
	vr._sur_bouton("by_button", vr.main_gauche)
	assert_true(a.carnet_ouvert(), "Y (main de déplacement) ouvre le carnet")
	assert_true(camp.carnet.visible)
	assert_string_contains(a.carnet.text, "Carnet")
	assert_string_contains(a.carnet.text, "Y : fermer le carnet")
	assert_false(a.carnet.text.contains("[b]"), "sans balises")
	assert_false(a.notification.visible, "le carnet passe devant")
	assert_gt(a._lignes.size(), AffichageVR.LIGNES_CARNET, "assez de pages pour défiler")
	assert_string_contains(a.carnet.text, "stick : faire défiler")
	a.stick_simule = Vector2(0, -1)
	a._process(0.0)
	assert_eq(a.debut, 0, "stick déjà poussé à l'ouverture : on attend qu'il revienne au repos")
	a.stick_simule = Vector2.ZERO
	a._process(0.0)
	a.stick_simule = Vector2(0, -1)
	a._process(0.0)
	assert_eq(a.debut, AffichageVR.PAS_DEFILEMENT, "stick vers le bas : on descend")
	a._process(0.0)
	assert_eq(a.debut, AffichageVR.PAS_DEFILEMENT, "un cran par poussée")
	a.stick_simule = Vector2.ZERO
	a._process(0.0)
	a.stick_simule = Vector2(0, 1)
	a._process(0.0)
	assert_eq(a.debut, 0)
	vr._sur_bouton("by_button", vr.main_droite)
	assert_true(a.carnet_ouvert(), "le bouton de l'autre main n'y touche pas")
	vr._sur_bouton("by_button", vr.main_gauche)
	assert_false(a.carnet_ouvert())
	assert_false(camp.carnet.visible)
	vr._sur_bouton("by_button", vr.main_gauche)
	camp.ouvrir_pause()
	assert_false(a.carnet_ouvert(), "la pause range le carnet (même place devant le regard)")
	vr._sur_bouton("by_button", vr.main_gauche)
	assert_false(a.carnet_ouvert(), "pendant la pause, les boutons servent au menu")
	camp.reprendre()


func test_bouton_poignee_pour_examiner() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	var recus := []
	Jeu.interaction.connect(func(o: Interactif) -> void: recus.append(o))
	vr.cible = _interactif(camp, "notice_assignment")
	Jeu.reglages.definir("vr_bouton", "grip")
	Jeu.reglages_modifies()
	vr._sur_bouton("trigger_click", vr.main_droite)
	assert_eq(recus.size(), 0, "la gâchette ne sert plus à examiner")
	vr._sur_bouton("grip_click", vr.main_droite)
	assert_eq(recus.size(), 1, "la poignée examine")


func test_panneaux_vr_taille_et_fond() -> void:
	var p := PanneauTexteVR.new().preparer("Essai", 40, 600, 0.001, 8, true)
	add_child_autofree(p)
	p.text = "Une phrase assez longue pour tenir sur plusieurs lignes dans le panneau de texte."
	await wait_process_frames(3)
	var normal := p.taille_fond()
	assert_gt(normal.x, 0.3)
	assert_almost_eq(p.get_aabb().get_center().x, 0.0, 0.002, "bloc centré sur le regard")
	p.text = "Court"
	await wait_process_frames(4)
	assert_almost_eq(p.get_aabb().get_center().x, 0.0, 0.002, "un texte court aussi")
	assert_lt(p.taille_fond().x, 0.2, "la plaque épouse le texte")
	p.text = "Une phrase assez longue pour tenir sur plusieurs lignes dans le panneau de texte."
	await wait_process_frames(4)
	p.echelle = 1.5
	await wait_process_frames(3)
	assert_eq(p.font_size, 60)
	assert_gt(p.taille_fond().y, normal.y * 1.3, "plus grand, donc plus haut")
	assert_lte(p.taille_fond().x, 0.6 + 2.0 * PanneauTexteVR.MARGE + 0.001, "mais pas plus large")
	p.contraste = true
	assert_almost_eq(p._materiau_fond.albedo_color.a, PanneauTexteVR.OPACITE_FOND_CONTRASTE, 0.001)
	for ligne in PanneauTexteVR.couper("un deux trois quatre cinq six sept huit neuf dix onze douze", 40, 200.0):
		assert_lte(ThemeDB.fallback_font.get_string_size(ligne, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x, 200.0, ligne)
	assert_eq(PanneauTexteVR.sans_balises("[b]Carnet[/b] [i]x[/i] [Coup de tampon]"), "Carnet x [Coup de tampon]")
	assert_eq(PanneauTexteVR.garder_lignes_vides("a\n\n\nb"), "a\n\uFEFF\n\uFEFF\nb")
	p.text = PanneauTexteVR.garder_lignes_vides("a\n\nb")
	await wait_process_frames(2)
	assert_almost_eq(p.get_aabb().size.y, 3.0 * ThemeDB.fallback_font.get_height(60) * 0.001, 0.01, "trois lignes, dont une vide")


func test_menu_vr_suit_les_reglages() -> void:
	var camp := await _camp_vr()
	Jeu.reglages.definir("taille_textes", 150)
	Jeu.reglages.definir("contraste", true)
	Jeu.reglages_modifies()
	camp.ouvrir_pause()
	var panneau: PanneauTexteVR = camp.menu._panneau_vr
	assert_eq(panneau.font_size, 66)
	assert_true(panneau.contraste)
	assert_eq(camp.affichage_vr.notification.font_size, roundi(camp.affichage_vr.notification.taille_base * 1.5))
	assert_eq(camp.bulle_vr.font_size, 60)
	camp._sur_choix_menu("options")
	camp._sur_choix_menu("options_commandes")
	assert_string_contains(panneau.text, "Bouton pour examiner : gâchette")
	assert_string_contains(panneau.text, "\n\uFEFF\n(stick", "ligne vide gardée avant l'aide")
