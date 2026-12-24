extends GutTest
## M02, première partie, par le service de jeu (sans scène) : Olek lance la mission, P02 (trois
## cadrans, 64 combinaisons), l'étagère ne s'ouvre qu'une fois, aides d'Olek, Boulon, checkpoints
## et rechargement.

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


func test_boulon_puis_exploration() -> void:
	_lancer_m02()
	Jeu.etat.definir_drapeau("base_open")
	Jeu.etat.definir_drapeau("entree_base")
	assert_true(Jeu.parler("npc_boulon"))
	assert_eq(Jeu.dialogues.id_actuel, "boulon_m02")
	assert_eq(Jeu.ligne_courante().texte, "Bienvenue dans mon atelier !")
	_finir_conversation(1)
	assert_true(Jeu.etat.a_drapeau("parle_boulon_M02"))
	assert_eq(QueteM02.etape(Jeu.etat), "M02.35")
	assert_eq(Missions.dialogue_pour("npc_boulon", Jeu.etat), "boulon_apres")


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
			"ada_m02", "ada_m02_ouverte", "boulon_m02", "boulon_apres"]:
		assert_true(Jeu.dialogues.dialogues.has(id), id)
	for id in ["CL_SHELF", "CL_POEM", "CL_FAN", "CL_PHOTO"]:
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
