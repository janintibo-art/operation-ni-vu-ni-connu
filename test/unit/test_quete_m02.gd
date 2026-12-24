extends GutTest
## M02, parties 1 et 2, par le service de jeu (sans scène) : Olek lance la mission, P02 (trois
## cadrans, 64 combinaisons), l'étagère ne s'ouvre qu'une fois, aides d'Olek, Boulon et Ada (S08),
## tour de la Taupinière, sortie de service dans les deux sens, checkpoints et rechargement.
## La partie 3 (inspection de Kranz, S10) est dans test_quete_m02_inspection.gd.

const DOSSIER := "user://tests_m02"
const M01_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01", "M01_done"]


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


func _m01_finie() -> void:
	for d in M01_FINIE:
		Jeu.etat.definir_drapeau(d)


func _finir_conversation(choix := 0) -> void:
	var garde := 0
	while Jeu.en_conversation() and garde < 50:
		var l := Jeu.ligne_courante()
		if l.choix.is_empty():
			Jeu.conversation_avancer()
		else:
			Jeu.conversation_choisir(mini(choix, l.choix.size() - 1))
		garde += 1


func _interactif(id: String, action: String, indice := "") -> Interactif:
	var o := Interactif.new()
	o.id_entite = id
	o.id_action = action
	o.id_indice = indice
	autofree(o)
	return o


func _lancer_m02() -> void:
	_m01_finie()
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m02")
	assert_true(Jeu.parler("npc_olek"))
	_finir_conversation()


func test_m02_attend_la_fin_de_m01() -> void:
	assert_eq(Missions.active(Jeu.etat), "M01")
	assert_eq(QueteM02.etape(Jeu.etat), "")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_avant", "Olek garde ses répliques de M01")
	assert_eq(Jeu.objectif(), QueteM01.objectif(Jeu.etat))


func test_olek_lance_m02() -> void:
	_m01_finie()
	assert_eq(Missions.active(Jeu.etat), "M02")
	assert_eq(QueteM02.etape(Jeu.etat), "M02.10")
	assert_string_contains(Jeu.objectif(), "Olek")
	_lancer_m02()
	assert_true(Jeu.etat.a_drapeau("M02_lancee"))
	assert_eq(Jeu.etat.valeur("mission_active"), "M02")
	assert_eq(QueteM02.etape(Jeu.etat), "M02.20")
	assert_string_contains(Jeu.objectif(), "(0/3)")


func test_les_trois_anomalies_comptent_dans_l_objectif() -> void:
	_lancer_m02()
	Jeu.interagir_avec(_interactif("fan_decor", "examiner", "CL_FAN"))
	assert_string_contains(Jeu.objectif(), "(1/3)")
	Jeu.interagir_avec(_interactif("photo_canteen", "examiner", "CL_PHOTO"))
	assert_string_contains(Jeu.objectif(), "(2/3)")
	# Le poème n'est pas une anomalie : il ne compte pas.
	Jeu.interagir_avec(_interactif("poem_enzo", "examiner", "CL_POEM"))
	assert_string_contains(Jeu.objectif(), "(2/3)")
	Jeu.interagir_avec(_interactif("cabinet_pivot", "etagere", "CL_SHELF"))
	assert_true(Jeu.etat.a_indice("CL_SHELF"), "le premier appui examine l'étagère")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.21"])


func test_p02_une_seule_solution_parmi_64() -> void:
	var p := PuzzleP02Cadrans.new()
	var justes := []
	for a in PuzzleP02Cadrans.SYMBOLES:
		for b in PuzzleP02Cadrans.SYMBOLES:
			for c in PuzzleP02Cadrans.SYMBOLES:
				p.regler([a, b, c])
				if p.est_juste():
					justes.append([a, b, c])
	assert_eq(justes, [["tasse", "plume", "cle"]])


func test_un_cadran_fait_le_tour_des_quatre_emblemes() -> void:
	var p := PuzzleP02Cadrans.new()
	watch_signals(p)
	assert_eq(p.combinaison(), ["roue", "roue", "roue"], "départ : aucune bonne réponse")
	var vus := []
	for i in 4:
		vus.append(p.tourner(1))
	assert_eq(vus, ["tasse", "plume", "cle", "roue"])
	assert_signal_emit_count(p, "cadran_tourne", 4)
	assert_eq(p.tourner(5), "", "cadran inconnu")
	assert_eq(PuzzleP02Cadrans.decrire(2, "cle"), "Cadran III : clé.")


func test_tourner_un_cadran_par_l_etagere() -> void:
	watch_signals(Jeu)
	assert_true(Jeu.interagir_avec(_interactif("cadran_2", "cadran")))
	assert_eq(Jeu.p02.symbole(1), "tasse")
	assert_signal_emitted_with_parameters(Jeu, "cadran_change", [1, "tasse"])


func test_pousser_avant_m02_ne_fait_rien() -> void:
	_m01_finie()
	Jeu.p02.regler(PuzzleP02Cadrans.SOLUTION)
	assert_false(Jeu.pousser_etagere())
	assert_false(Jeu.etat.a_drapeau("base_open"), "même avec la bonne combinaison")


func test_mauvaise_combinaison_ne_change_pas_le_passage() -> void:
	_lancer_m02()
	Jeu.p02.regler(["tasse", "cle", "plume"])
	assert_false(Jeu.pousser_etagere())
	assert_false(Jeu.etat.a_drapeau("base_open"))
	assert_eq(int(Jeu.etat.valeur("essais_P02", 0)), 1)
	assert_eq(QueteM02.etape(Jeu.etat), "M02.20")


## Comme P01 (décision D08) : le puzzle est libre dès la mission lancée, sans indice obligatoire.
func test_bonne_combinaison_sans_indice_ouvre_le_passage_une_fois() -> void:
	_lancer_m02()
	assert_eq(Jeu.etat.indices.size(), 0)
	watch_signals(Jeu)
	Jeu.p02.regler(PuzzleP02Cadrans.SOLUTION)
	assert_true(Jeu.pousser_etagere())
	assert_true(Jeu.etat.a_drapeau("base_open"))
	assert_signal_emit_count(Jeu, "base_ouverte", 1)
	assert_eq(Jeu.etat.dernier_checkpoint, "CP02A")
	assert_eq(Jeu.etat.point_sur, QueteM02.POINT_B6)
	assert_eq(QueteM02.etape(Jeu.etat), "M02.25")
	assert_false(Jeu.pousser_etagere(), "déjà ouvert")
	assert_signal_emit_count(Jeu, "base_ouverte", 1)
	assert_false(Jeu.interagir_avec(_interactif("cadran_1", "cadran")), "les cadrans sont bloqués une fois ouvert")


func test_l_etagere_examinee_se_pousse() -> void:
	_lancer_m02()
	var etagere := _interactif("cabinet_pivot", "etagere", "CL_SHELF")
	etagere.libelle = "Examiner l'étagère numérotée"
	assert_eq(Jeu.libelle(etagere), "Examiner l'étagère numérotée")
	Jeu.interagir_avec(etagere)
	assert_eq(Jeu.libelle(etagere), "Pousser l'étagère")
	Jeu.p02.regler(PuzzleP02Cadrans.SOLUTION)
	assert_true(Jeu.interagir_avec(etagere))
	assert_eq(Jeu.libelle(etagere), "Passage ouvert")


func test_entree_dans_la_base_et_point_sur() -> void:
	_lancer_m02()
	Jeu.p02.regler(PuzzleP02Cadrans.SOLUTION)
	Jeu.pousser_etagere()
	Jeu.entrer_zone("base_common")
	assert_true(Jeu.etat.a_drapeau("entree_base"))
	assert_eq(Jeu.etat.point_sur, QueteM02.POINT_BASE)
	assert_eq(QueteM02.etape(Jeu.etat), "M02.30")


func _en_bas() -> void:
	_lancer_m02()
	Jeu.etat.definir_drapeau("base_open")
	Jeu.etat.definir_drapeau("entree_base")


func test_boulon_puis_le_tour_de_la_base() -> void:
	_en_bas()
	assert_true(Jeu.parler("npc_boulon"))
	assert_eq(Jeu.dialogues.id_actuel, "boulon_m02")
	assert_eq(Jeu.ligne_courante().texte, "Bienvenue dans mon atelier !")
	_finir_conversation(1)
	assert_true(Jeu.etat.a_drapeau("parle_boulon_M02"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.32")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.32"] + " (0/4).")
	assert_eq(Missions.dialogue_pour("npc_boulon", Jeu.etat), "boulon_apres")


## S08 : Ada corrige Boulon, puis le cliquetis et « le silence, mais en pièces détachées ».
func test_ada_s_en_mele_quand_boulon_parle() -> void:
	_en_bas()
	Jeu.parler("npc_boulon")
	var vus: Array[Dictionary] = []
	var garde := 0
	while Jeu.en_conversation() and garde < 20:
		var l := Jeu.ligne_courante()
		vus.append(l)
		if l.choix.is_empty():
			Jeu.conversation_avancer()
		else:
			Jeu.conversation_choisir(0)
		garde += 1
	var textes := vus.map(func(l: Dictionary) -> String: return "%s|%s" % [l.locuteur, l.texte])
	assert_has(textes, "Ada|C'est une salle commune. L'atelier, c'est le coin où il y a le moins de fumée.")
	assert_has(textes, "Ada|C'est donc le silence, mais en pièces détachées.")
	assert_eq(vus[1].locuteur, "Ada", "Ada répond tout de suite à « Bienvenue dans mon atelier ! »")
	var didascalie := vus.filter(func(l: Dictionary) -> bool: return l.locuteur == "")
	assert_eq(didascalie.size(), 1, "le cliquetis est une didascalie, sans locuteur")
	assert_string_contains(vus[-1].texte, "sortie de service")
	assert_true(Jeu.etat.a_drapeau("parle_boulon_M02"))


func test_le_tour_de_la_base_compte_quatre_notes_dans_n_importe_quel_ordre() -> void:
	_en_bas()
	Jeu.etat.definir_drapeau("parle_boulon_M02")
	var notes := [["map_base", "CL_MAP"], ["evidence_board", "CL_EVIDENCE"], ["chest_base", "CL_CHEST"], ["quest_board", "CL_BOARD"]]
	var n := 0
	for i in notes:
		# Le tableau des preuves a son action (il servira à la fin de M03) : avant, il s'examine.
		var action := "preuves" if i[0] == "evidence_board" else "examiner"
		assert_true(Jeu.interagir_avec(_interactif(i[0], action, i[1])), i[1])
		if i[1] != "CL_EVIDENCE":
			n += 1
		assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.32"] + " (%d/4)." % n, "le tableau des preuves ne compte pas")
	assert_eq(QueteM02.etape(Jeu.etat), "M02.32", "il manque la sortie de service")
	Jeu.interagir_avec(_interactif("exit_service", "sortie", "CL_EXIT"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.35")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.35"])


func test_les_notes_vues_avant_boulon_comptent_ensuite() -> void:
	_en_bas()
	for i in [["quest_board", "CL_BOARD"], ["chest_base", "CL_CHEST"]]:
		Jeu.interagir_avec(_interactif(i[0], "examiner", i[1]))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.30", "Boulon d'abord")
	Jeu.etat.definir_drapeau("parle_boulon_M02")
	assert_eq(Jeu.objectif(), QueteM02.OBJECTIFS["M02.32"] + " (2/4).")


func test_sortie_de_service_dans_les_deux_sens() -> void:
	_en_bas()
	var echelle := _interactif("exit_service", "sortie", "CL_EXIT")
	echelle.libelle = "Examiner l'échelle"
	var trappe := _interactif("hatch_service", "trappe")
	trappe.libelle = "Examiner la trappe"
	watch_signals(Jeu)
	# En surface, la trappe reste fermée tant qu'on ne connaît pas la sortie.
	assert_false(Jeu.interagir_avec(trappe))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM02.TRAPPE_FERMEE])
	assert_eq(Jeu.libelle(trappe), "Examiner la trappe")
	# Dans la base, l'échelle s'examine d'abord (note), puis on monte.
	assert_eq(Jeu.libelle(echelle), "Examiner l'échelle")
	assert_true(Jeu.interagir_avec(echelle))
	assert_true(Jeu.etat.a_indice("CL_EXIT"))
	assert_signal_not_emitted(Jeu, "passage_demande", "examiner ne fait pas monter")
	assert_eq(Jeu.libelle(echelle), "Monter par la sortie de service")
	assert_true(Jeu.interagir_avec(echelle))
	assert_signal_emitted_with_parameters(Jeu, "passage_demande", [QueteM02.POINT_SERVICE_SURFACE])
	assert_eq(Jeu.libelle(trappe), "Descendre par la trappe de service")
	assert_true(Jeu.interagir_avec(trappe))
	assert_signal_emitted_with_parameters(Jeu, "passage_demande", [QueteM02.POINT_SERVICE_BASE])


func test_ada_et_olek_une_fois_la_base_ouverte() -> void:
	_en_bas()
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_base_boulon", "Ada envoie d'abord saluer Boulon")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m02_base", "Olek parle de l'autre sortie")
	Jeu.etat.definir_drapeau("parle_boulon_M02")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_base_visite")
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_inspection", "le tour fait, Ada annonce l'inspection")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m02_sortie")


func test_la_visite_d_ada_se_quitte_toujours() -> void:
	_en_bas()
	Jeu.etat.definir_drapeau("parle_boulon_M02")
	assert_true(Jeu.parler("npc_ada"))
	# Les trois questions ramènent au choix ; la quatrième réponse termine.
	for i in 3:
		Jeu.conversation_choisir(i)
		assert_true(Jeu.en_conversation())
		Jeu.conversation_avancer()
		assert_eq(Jeu.ligne_courante().choix.size(), 4)
	Jeu.conversation_choisir(3)
	Jeu.conversation_avancer()
	assert_false(Jeu.en_conversation())


func test_tableau_des_missions_suit_la_partie() -> void:
	_en_bas()
	assert_eq(TableauMissions.statuts(Jeu.etat), ["RÉGLÉE", "EN COURS", "", ""])
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	assert_eq(TableauMissions.statuts(Jeu.etat), ["RÉGLÉE", "RÉGLÉE", "", ""], "troisième fiche blanche avant l'annonce d'Ada")


func test_une_didascalie_s_affiche_sans_nom_en_vr() -> void:
	assert_eq(BulleVR.mettre_en_forme({"locuteur": "", "texte": "(Clic.)", "choix": []}, 0), "(Clic.)\n(gâchette : continuer)")
	assert_string_starts_with(BulleVR.mettre_en_forme({"locuteur": "Ada", "texte": "Oui.", "choix": []}, 0), "Ada :\nOui.")


func test_olek_aide_en_trois_paliers() -> void:
	_lancer_m02()
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_aide_1")
	# Refuser l'aide ne la fait pas avancer.
	Jeu.parler("npc_olek")
	_finir_conversation(1)
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_aide_1")
	for attendu in ["olek_aide_2", "olek_aide_3", "olek_aide_3"]:
		Jeu.parler("npc_olek")
		_finir_conversation(0)
		assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), attendu)
	Jeu.etat.definir_drapeau("base_open")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m02_ouverte")


func test_la_solution_d_olek_est_la_bonne() -> void:
	var lignes: Dictionary = Jeu.dialogues.dialogues["olek_aide_3"].lignes
	var texte: String = lignes["solution"].texte
	for i in 3:
		var nom: String = PuzzleP02Cadrans.NOMS[PuzzleP02Cadrans.SOLUTION[i]]
		assert_string_contains(texte, "Cadran %s : la %s" % [PuzzleP02Cadrans.NUMEROS[i], nom])


func test_enzo_et_ada_pendant_m02() -> void:
	_m01_finie()
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_secret", "M01 répond tant que le poème n'est pas lu")
	Jeu.interagir_avec(_interactif("poem_enzo", "examiner", "CL_POEM"))
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_poeme")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_apres")
	Jeu.etat.definir_drapeau("M02_lancee")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m02")
	Jeu.etat.definir_drapeau("base_open")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m02_ouverte")


func test_dialogues_et_indices_de_m02_existent() -> void:
	assert_eq(Jeu.dialogues.erreurs, [])
	for id in ["olek_m02", "olek_aide_1", "olek_aide_2", "olek_aide_3", "olek_m02_ouverte", "enzo_poeme",
			"ada_m02", "ada_m02_ouverte", "boulon_m02", "boulon_apres", "ada_base_boulon", "ada_base_visite",
			"olek_m02_base", "olek_m02_sortie"]:
		assert_true(Jeu.dialogues.dialogues.has(id), id)
	for id in ["CL_SHELF", "CL_POEM", "CL_FAN", "CL_PHOTO", "CL_BOARD", "CL_CHEST", "CL_MAP", "CL_EXIT", "CL_EVIDENCE"]:
		assert_true(Jeu.donnees.a_indice(id), id)
		assert_eq(Jeu.donnees.indices[id].mission, "M02")


func test_rechargement_apres_ouverture() -> void:
	_lancer_m02()
	Jeu.interagir_avec(_interactif("photo_canteen", "examiner", "CL_PHOTO"))
	Jeu.p02.regler(PuzzleP02Cadrans.SOLUTION)
	Jeu.pousser_etagere()
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "m02"), OK)
	var recharge := s.charger("m02")
	assert_eq(QueteM02.etape(recharge), "M02.25")
	assert_true(recharge.a_indice("CL_PHOTO"))
	assert_eq(recharge.point_sur, QueteM02.POINT_B6)
	assert_eq(Missions.dialogue_pour("npc_olek", recharge), "olek_m02_ouverte")
	s.supprimer("m02")
