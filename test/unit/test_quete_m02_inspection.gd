extends GutTest
## M02, partie 3, par le service de jeu (sans scène) : Ada annonce l'inspection (fin de S08), les trois
## objets à prendre puis poser (S09, mode assisté), l'étagère refermée pendant la visite, Kranz qui
## attend que le joueur soit prêt, la soupe d'Enzo, M02_done et CP02B, puis le retour à la base,
## Ada et le tableau d'Olek (S10), qui invite à M03. Rechargement en pleine inspection.

const DOSSIER := "user://tests_m02_inspection"
const M01_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01", "M01_done"]
const OBJETS := ["service_book", "cup", "blanket"]


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


## Partie arrivée à la fin du tour de la Taupinière (M02.35).
func _tour_fait() -> void:
	for d in M01_FINIE + ["M02_lancee", "base_open", "entree_base", "parle_boulon_M02"]:
		Jeu.etat.definir_drapeau(d)
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	Jeu.etat.definir_valeur("mission_active", "M02")


func _inspection_annoncee() -> void:
	_tour_fait()
	Jeu.etat.definir_drapeau("inspection_proposee")


func _tout_range() -> void:
	_inspection_annoncee()
	for id in OBJETS:
		Jeu.etat.definir_drapeau("range_" + id)


## Lit tout le dialogue en cours avec ces réponses (dans l'ordre), et rend les lignes vues.
func _lire(reponses: Array = []) -> Array[Dictionary]:
	var vus: Array[Dictionary] = []
	var r := 0
	var garde := 0
	while Jeu.en_conversation() and garde < 40:
		var l := Jeu.ligne_courante()
		vus.append(l)
		if l.choix.is_empty():
			Jeu.conversation_avancer()
		else:
			Jeu.conversation_choisir(int(reponses[r]) if r < reponses.size() else 0)
			r += 1
		garde += 1
	return vus


static func _textes(vus: Array[Dictionary]) -> Array:
	return vus.map(func(l: Dictionary) -> String: return "%s|%s" % [l.locuteur, l.texte])


func _interactif(id: String, action: String) -> Interactif:
	var o := Interactif.new()
	o.id_entite = id
	o.id_action = action
	autofree(o)
	return o


func test_ada_annonce_l_inspection_apres_le_tour() -> void:
	_tour_fait()
	assert_eq(QueteM02.etape(Jeu.etat), "M02.35")
	assert_eq(Jeu.objectif(), "Retrouver Ada, près du tableau des missions.")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_inspection")
	assert_true(Jeu.parler("npc_ada"))
	var textes := _textes(_lire([1]))
	assert_has(textes, "Ada|Le colonel prépare une inspection. Le secret le plus difficile à cacher ici, c'est le désordre.")
	assert_true(Jeu.etat.a_drapeau("inspection_proposee"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.40")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.40"] + " (0/3).")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_inspection_rappel")


func test_hors_inspection_les_objets_se_regardent_seulement() -> void:
	_tour_fait()
	watch_signals(Jeu)
	var carnet := _interactif("service_book", "prendre")
	carnet.libelle = "Regarder le carnet de service"
	assert_eq(Jeu.libelle(carnet), "Regarder le carnet de service")
	assert_false(Jeu.interagir_avec(carnet))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM02.OBJETS_INSPECTION.service_book.examiner])
	assert_eq(Jeu.en_main, "")
	assert_false(Jeu.poser("service_book"), "pas de zone de pose avant l'annonce")


func test_prendre_puis_poser_a_la_bonne_place() -> void:
	_inspection_annoncee()
	watch_signals(Jeu)
	var tasse := _interactif("cup", "prendre")
	assert_eq(Jeu.libelle(tasse), "Prendre la tasse")
	assert_true(Jeu.interagir_avec(tasse))
	assert_eq(Jeu.en_main, "cup")
	assert_signal_emitted_with_parameters(Jeu, "en_main_change", ["cup"])
	assert_signal_emitted_with_parameters(Jeu, "message", ["Vous prenez la tasse. Sa place : sur la table."])
	# Mauvaise place : refus, l'objet reste en main.
	var bureau := _interactif("place_service_book", "poser")
	assert_eq(Jeu.libelle(bureau), "Place : carnet de service")
	assert_false(Jeu.interagir_avec(bureau))
	assert_signal_emitted_with_parameters(Jeu, "message", ["Pas ici : l'étiquette dit « Carnet de service »."])
	assert_eq(Jeu.en_main, "cup")
	# Bonne place.
	var table := _interactif("place_cup", "poser")
	assert_eq(Jeu.libelle(table), "Poser la tasse ici")
	assert_true(Jeu.interagir_avec(table))
	assert_true(Jeu.etat.a_drapeau("range_cup"))
	assert_eq(Jeu.en_main, "")
	assert_signal_emitted_with_parameters(Jeu, "message", ["Tasse rangée (1/3)."])
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.40"] + " (1/3).")
	assert_false(Jeu.interagir_avec(tasse), "une fois rangée, la tasse ne se reprend plus")
	assert_false(Jeu.interagir_avec(table))


func test_une_chose_a_la_fois() -> void:
	_inspection_annoncee()
	watch_signals(Jeu)
	assert_true(Jeu.prendre("cup"))
	assert_true(Jeu.prendre("blanket"))
	assert_eq(Jeu.en_main, "blanket")
	assert_signal_emitted_with_parameters(Jeu, "message",
		["La tasse retourne sur le poêle. Vous prenez la couverture. Sa place : pliée sur votre lit, le 6-2."])
	assert_false(Jeu.prendre("blanket"), "déjà en main")


func test_les_mains_vides_l_etiquette_dit_ou_chercher() -> void:
	_inspection_annoncee()
	watch_signals(Jeu)
	assert_false(Jeu.poser("blanket"))
	assert_signal_emitted_with_parameters(Jeu, "message",
		["L'étiquette dit : « Couverture ». La couverture traîne par terre, près du lit 6-2."])


func test_trois_objets_en_ordre_puis_kranz() -> void:
	_inspection_annoncee()
	assert_eq(Missions.dialogue_pour("npc_kranz", Jeu.etat), "kranz_attente_inspection")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_inspection")
	watch_signals(Jeu)
	for id in ["blanket", "service_book", "cup"]:
		assert_true(Jeu.prendre(id))
		assert_true(Jeu.poser(id))
	assert_signal_emitted_with_parameters(Jeu, "message", ["Tasse rangée (3/3). Tout est en ordre : prévenez le sergent Kranz, à la porte."])
	assert_eq(QueteM02.etape(Jeu.etat), "M02.41")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.41"])
	assert_eq(Missions.dialogue_pour("npc_kranz", Jeu.etat), "kranz_inspection")


func test_kranz_attend_que_le_joueur_soit_pret() -> void:
	_tout_range()
	assert_true(Jeu.parler("npc_kranz"))
	assert_eq(Jeu.ligne_courante().texte, "Inspection du baraquement 6, sur ordre du colonel. Vous êtes prêt ?")
	_lire([2])
	assert_false(Jeu.etat.a_drapeau("inspection_c01_done"), "« Un instant » : il attend, rien ne change")
	# La soupe d'Enzo, puis « Je suis prêt ».
	assert_true(Jeu.parler("npc_kranz"))
	var textes := _textes(_lire([1, 0]))
	assert_has(textes, "Enzo|Sergent, la soupe de ce matin avait un goût de lundi. Or nous sommes mardi.")
	assert_has(textes, "Sgt Kranz|Une étagère numérotée ?")
	assert_has(textes, "Enzo|C'est pour ne pas se perdre, sergent.")
	assert_has(textes, "Sgt Kranz|Logique.")
	assert_has(textes, "Sgt Kranz|Je note : ordre satisfaisant.")
	assert_eq(textes[-1], "Enzo|Ce sera affiché dans la cuisine.")
	for d in ["inspection_c01_done", "M02_done"]:
		assert_true(Jeu.etat.a_drapeau(d), d)
	assert_eq(Jeu.etat.dernier_checkpoint, "CP02B")
	assert_eq(Jeu.etat.point_sur, QueteM02.POINT_B6)
	assert_eq(QueteM02.etape(Jeu.etat), "M02.45")
	assert_eq(Missions.active(Jeu.etat), "M02", "l'épilogue (S10) reste dans M02")
	assert_eq(Missions.dialogue_pour("npc_kranz", Jeu.etat), "kranz_apres_inspection")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_apres_inspection")


func test_la_soupe_d_enzo_pendant_le_rangement() -> void:
	_inspection_annoncee()
	assert_true(Jeu.parler("npc_kranz"))
	var textes := _textes(_lire([1]))
	assert_has(textes, "Sgt Kranz|Je note. Goût de lundi.")
	assert_false(Jeu.etat.a_drapeau("inspection_c01_done"))
	assert_true(Jeu.parler("npc_enzo"))
	assert_string_contains(_textes(_lire())[-1], "parler de la soupe")


func test_l_etagere_se_referme_dans_la_chambree_et_se_rouvre_apres() -> void:
	_tour_fait()
	Jeu.etat.ajouter_indice("CL_SHELF")
	Jeu.entrer_zone("chambree_06")
	assert_false(Jeu.etat.a_drapeau("passage_referme"), "rien avant l'annonce d'Ada")
	assert_false(QueteM02.passage_ferme(Jeu.etat))
	Jeu.etat.definir_drapeau("inspection_proposee")
	watch_signals(Jeu)
	Jeu.entrer_zone("chambree_06")
	assert_true(Jeu.etat.a_drapeau("passage_referme"))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM02.PASSAGE_REFERME])
	assert_true(QueteM02.passage_ferme(Jeu.etat))
	var etagere := _interactif("cabinet_pivot", "etagere")
	etagere.id_indice = "CL_SHELF"
	assert_eq(Jeu.libelle(etagere), "Pousser l'étagère")
	assert_false(Jeu.interagir_avec(etagere))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM02.ETAGERE_BLOQUEE])
	assert_false(Jeu.interagir_avec(_interactif("cadran_1", "cadran")), "les cadrans ne rouvrent pas le passage")
	assert_true(Jeu.etat.a_drapeau("base_open"), "base_open reste acquis")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_inspection")
	Jeu.etat.definir_drapeau("inspection_c01_done")
	assert_false(QueteM02.passage_ferme(Jeu.etat), "rouverte après la visite")
	assert_eq(Jeu.libelle(etagere), "Passage ouvert")


func test_olek_indique_la_sortie_de_service() -> void:
	_inspection_annoncee()
	assert_true(Jeu.parler("npc_olek"))
	assert_string_contains(_textes(_lire())[-1], "sortie de service")


func test_retour_a_la_base_ada_puis_le_tableau_d_olek() -> void:
	_tout_range()
	Jeu.etat.definir_drapeau("inspection_c01_done")
	Jeu.etat.definir_drapeau("M02_done")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_apres_visite", "Olek est encore au baraquement")
	Jeu.entrer_zone("chambree_06")
	Jeu.entrer_zone("barracks_06")
	assert_eq(QueteM02.etape(Jeu.etat), "M02.45")
	Jeu.entrer_zone("escalier_base")
	assert_true(Jeu.etat.a_drapeau("M02_retour_base"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.46")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m02_attente", "Ada d'abord")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m02_fin")
	assert_true(Jeu.parler("npc_ada"))
	var vus := _lire([2])
	var textes := _textes(vus)
	assert_has(textes, "Ada|Maintenant, vous savez ce qu'on fait ici. Nous récoltons des renseignements. Notre priorité, c'est d'aider les gens, pas de jouer les héros.")
	var choix: Array = vus.filter(func(l: Dictionary) -> bool: return not l.choix.is_empty())[0].choix
	assert_eq(choix.size(), 3, "Jules choisit une réponse")
	assert_true(Jeu.etat.a_drapeau("parle_ada_M02_fin"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.47")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_tableau")
	watch_signals(Jeu)
	assert_true(Jeu.parler("npc_olek"))
	textes = _textes(_lire([1]))
	assert_has(textes, "Olek|Votre affectation : réglée. La visite de la cave : réglée. L'inspection du colonel : réglée, et par vous.")
	assert_true(QueteM02.terminee(Jeu.etat))
	assert_eq(Jeu.etat.valeur("mission_active", "?"), "")
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM02.FIN_MISSION])
	assert_eq(QueteM02.etape(Jeu.etat), "")
	# M03 prend la suite : Ada a une nouvelle affaire (S11).
	assert_eq(Missions.active(Jeu.etat), "M03")
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.10"])
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m03_attente")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_briefing")


## S10 : « Fin M02 et invitation à M03 ». Olek finit sur la nouvelle affaire d'Ada ; aucun texte ne
## montre de numéro de mission au joueur.
func test_la_fin_de_m02_invite_a_m03() -> void:
	var fin: Dictionary = Jeu.dialogues.dialogues["olek_tableau"].lignes["l4"]
	assert_string_contains(String(fin.texte), "Ada a déjà une autre fiche")
	var textes: Array[String] = [QueteM02.FIN_MISSION, Missions.objectif(EtatJeu.new())]
	for v in QueteM02.OBJECTIFS.values():
		textes.append(String(v))
	for id in ["ada_m02_fin", "olek_tableau", "ada_m02_apres", "kranz_inspection"]:
		for l in Jeu.dialogues.dialogues[id].lignes.values():
			textes.append(String(l.texte))
	for t in textes:
		assert_false(t.contains("M03"), t)


func test_retour_par_la_trappe_compte_aussi() -> void:
	_tout_range()
	Jeu.etat.definir_drapeau("inspection_c01_done")
	Jeu.etat.definir_drapeau("M02_done")
	Jeu.entrer_zone("base_common")
	assert_true(Jeu.etat.a_drapeau("M02_retour_base"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.46")


func test_le_carnet_dit_ou_est_chaque_objet() -> void:
	_inspection_annoncee()
	Jeu.etat.definir_drapeau("range_cup")
	var r := QueteM02.rappels(Jeu.etat, "blanket")
	assert_eq(r, [
		"Carnet de service : sur le banc. Sa place : sur le bureau.",
		"Tasse : à sa place, sur la table.",
		"Couverture : en main. Sa place : pliée sur votre lit, le 6-2.",
	])
	var texte := Carnet.texte(Jeu.etat, Jeu.donnees, Jeu.objectif(), r)
	assert_string_contains(texte, "[b]À ranger avant l'inspection[/b]")
	assert_string_contains(texte, "- Carnet de service : sur le banc. Sa place : sur le bureau.")
	Jeu.etat.definir_drapeau("inspection_c01_done")
	assert_eq(QueteM02.rappels(Jeu.etat, ""), [], "plus de rappel après la visite")


func test_tableau_des_missions_trois_affaires() -> void:
	_tour_fait()
	assert_eq(TableauMissions.fiches(Jeu.etat), ["Affectation du nouveau", "Visite de la cave au nouveau", "", ""])
	assert_eq(TableauMissions.statuts(Jeu.etat), ["RÉGLÉE", "RÉGLÉE", "", ""])
	Jeu.etat.definir_drapeau("inspection_proposee")
	assert_eq(TableauMissions.fiches(Jeu.etat)[2], "Inspection du colonel")
	assert_eq(TableauMissions.statuts(Jeu.etat)[2], "EN COURS")
	Jeu.etat.definir_drapeau("inspection_c01_done")
	assert_eq(TableauMissions.statuts(Jeu.etat), ["RÉGLÉE", "RÉGLÉE", "RÉGLÉE", ""])


## Quitter en pleine inspection : la partie reprend au dernier point sûr, l'objet qu'on tenait est de
## nouveau là où il traînait, rien de rangé n'est perdu, jamais de blocage (la sortie de service reste).
func test_rechargement_en_pleine_inspection() -> void:
	_inspection_annoncee()
	Jeu.etat.checkpoint("CP02A", QueteM02.POINT_BASE)
	Jeu.entrer_zone("chambree_06")
	Jeu.prendre("cup")
	Jeu.poser("cup")
	Jeu.prendre("blanket")
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "inspection"), OK)
	var recharge := s.charger("inspection")
	assert_eq(QueteM02.etape(recharge), "M02.40")
	assert_eq(QueteM02.objectif(recharge), QueteM02.OBJECTIFS["M02.40"] + " (1/3).")
	assert_eq(recharge.point_sur, QueteM02.POINT_BASE, "reprise dans la base")
	assert_true(QueteM02.passage_ferme(recharge), "l'étagère reste fermée : on remonte par la sortie de service")
	assert_true(QueteM02.trappe_connue(recharge))
	assert_eq(QueteM02.rappels(recharge)[2], "Couverture : par terre, près du lit 6-2. Sa place : pliée sur votre lit, le 6-2.")
	s.supprimer("inspection")
	Jeu.nouvelle_partie()
	assert_eq(Jeu.en_main, "", "nouvelle partie : mains libres")


func test_dialogues_de_la_partie_3_existent() -> void:
	assert_eq(Jeu.dialogues.erreurs, [])
	for id in ["ada_inspection", "ada_inspection_rappel", "olek_inspection", "enzo_inspection", "kranz_attente_inspection",
			"kranz_inspection", "kranz_apres_inspection", "enzo_apres_inspection", "boulon_inspection", "olek_apres_visite",
			"olek_m02_attente", "ada_m02_fin", "ada_m02_apres", "olek_tableau"]:
		assert_true(Jeu.dialogues.dialogues.has(id), id)
	for id in OBJETS:
		assert_true(ResourceLoader.exists(QueteM02.OBJETS_INSPECTION[id].modele), id)
