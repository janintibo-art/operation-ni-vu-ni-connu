extends GutTest
## M03, partie 1, par le service de jeu (sans scène) : après M02, Ada lance l'affaire (S11) ; les trois
## avis se lisent dans n'importe quel ordre, même avant M03 ; Pappel annonce la circulaire ; voie A (bon
## d'Enzo, question de contrôle de Pappel, mauvaise réponse sans pénalité) ou voie B (le banc) ; la
## circulaire lue sur la table (CL_HN01_circular). Objectifs, libellés, tableau des missions, rechargement.

const DOSSIER := "user://tests_m03"
const M02_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01",
	"M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02", "inspection_proposee", "range_service_book",
	"range_cup", "range_blanket", "inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02"]
const AVIS := {"notice_workshop": "CL_NOTICE_WORKSHOP", "notice_kitchen": "CL_NOTICE_KITCHEN", "notice_admin": "CL_NOTICE_ADMIN"}


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


func _m02_finie() -> void:
	for d in M02_FINIE:
		Jeu.etat.definir_drapeau(d)
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)


func _lancee() -> void:
	_m02_finie()
	Jeu.etat.definir_drapeau("M03_lancee")
	Jeu.etat.definir_valeur("mission_active", "M03")


func _interactif(id: String, action: String, indice := "") -> Interactif:
	var o := Interactif.new()
	o.id_entite = id
	o.id_action = action
	o.id_indice = indice
	o.libelle = "défaut"
	autofree(o)
	return o


func _lire_avis(ids: Array) -> void:
	for id: String in ids:
		Jeu.interagir_avec(_interactif(id, "examiner", AVIS[id]))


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


func test_m03_commence_apres_m02() -> void:
	var e := EtatJeu.new()
	for d in M02_FINIE:
		if d != "olek_tableau_M02":
			e.definir_drapeau(d)
	assert_eq(QueteM03.etape(e), "", "M02 pas finie : Olek n'a pas montré le tableau")
	assert_eq(QueteM03.dialogue_pour("npc_ada", e), "")
	assert_eq(Missions.active(e), "M02")
	_m02_finie()
	assert_eq(Missions.active(Jeu.etat), "M03")
	assert_eq(QueteM03.etape(Jeu.etat), "M03.10")
	assert_eq(Jeu.objectif(), "Retrouver Ada, à la Taupinière : elle a une nouvelle affaire.")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_briefing")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m03_attente")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_harmonica", "Pappel n'a encore rien à annoncer")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_apres_inspection")


func test_le_briefing_d_ada_lance_m03() -> void:
	for reponse in [0, 1]:
		Jeu.nouvelle_partie()
		_m02_finie()
		assert_true(Jeu.parler("npc_ada"))
		var textes := _textes(_lire([reponse]))
		assert_has(textes, "Ada|Quelqu'un modifie le service du camp. Trois avis ont été remplacés ce matin. Nous devons savoir lequel a déclenché le changement.")
		assert_true(Jeu.etat.a_drapeau("M03_lancee"), "réponse %d" % reponse)
		assert_eq(Jeu.etat.valeur("mission_active"), "M03")
	assert_eq(QueteM03.etape(Jeu.etat), "M03.20")
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.20"] + " (0/3).")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_rappel")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m03")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_circulaire")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_m03_bon")
	assert_eq(Missions.dialogue_pour("npc_kranz", Jeu.etat), "kranz_m03")
	assert_eq(Missions.dialogue_pour("npc_boulon", Jeu.etat), "boulon_m03")


## Le cahier : les preuves peuvent être relevées avant l'objectif, la transition les réutilise.
func test_les_avis_se_lisent_dans_n_importe_quel_ordre_meme_avant_m03() -> void:
	_lire_avis(["notice_admin"])
	assert_true(Jeu.etat.a_indice("CL_NOTICE_ADMIN"), "lisible dès le début de la partie")
	_lancee()
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.20"] + " (1/3).")
	_lire_avis(["notice_kitchen"])
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.20"] + " (2/3).")
	_lire_avis(["notice_workshop"])
	assert_eq(QueteM03.avis_lus(Jeu.etat), 3)
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.21"])


func test_pappel_annonce_la_circulaire_en_approchant() -> void:
	_m02_finie()
	watch_signals(Jeu)
	Jeu.entrer_zone("tableau_public")
	assert_signal_not_emitted(Jeu, "message", "rien à annoncer avant M03")
	_lancee()
	Jeu.entrer_zone("tableau_public")
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.ANNONCE_PAPPEL])
	assert_true(Jeu.etat.a_drapeau("circulaire_annoncee"))
	assert_signal_emit_count(Jeu, "message", 1)
	Jeu.entrer_zone("tableau_public")
	assert_signal_emit_count(Jeu, "message", 1, "une seule fois")


func test_pappel_explique_les_deux_voies() -> void:
	_lancee()
	assert_true(Jeu.parler("npc_pappel"))
	var textes := _textes(_lire([1]))
	assert_has(textes, "Cpl Pappel|Avis à la population ! Une circulaire est arrivée ce matin. À l'encre noire !")
	assert_has(textes, "Cpl Pappel|Consultation au créneau public, après l'attente réglementaire sur le banc. Ou tout de suite, sur bon de consultation.")
	assert_false(QueteM03.circulaire_accessible(Jeu.etat), "il faut un bon, ou le créneau")


func test_voie_a_le_bon_d_enzo_et_la_question_de_pappel() -> void:
	_lancee()
	_lire_avis(["notice_workshop", "notice_kitchen", "notice_admin"])
	assert_true(Jeu.parler("npc_enzo"))
	var textes := _textes(_lire([0]))
	assert_has(textes, "Enzo|Vous avez vu l'avis de la cuisine ? Compter les cuillères deux fois ! Moi, je les compte trois fois : une pour l'administration, deux pour être sûr.")
	assert_has(textes, "|Enzo vous tend un ticket de cantine, tamponné à la louche.")
	assert_true(Jeu.etat.a_drapeau("bon_consultation"))
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_m03_apres_bon")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_bon")
	# Mauvaise réponse : Pappel renvoie au tableau des avis, rien n'est perdu.
	assert_true(Jeu.parler("npc_pappel"))
	textes = _textes(_lire([0]))
	assert_has(textes, "Cpl Pappel|Question de contrôle, c'est le règlement : quel emblème porte l'avis de la cuisine ?")
	assert_has(textes, "Cpl Pappel|Ah non. Allez donc relire le tableau des avis, et revenez me voir quand vous serez sûr.")
	assert_false(QueteM03.circulaire_accessible(Jeu.etat))
	assert_true(Jeu.etat.a_drapeau("bon_consultation"), "le bon reste")
	# Bonne réponse : le Soleil.
	assert_true(Jeu.parler("npc_pappel"))
	_lire([1])
	assert_true(QueteM03.circulaire_accessible(Jeu.etat))
	assert_eq(Jeu.etat.valeur("voie_M03"), "A")
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.22"])
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_consultation")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_m03")


func test_la_question_de_pappel_a_une_seule_bonne_reponse() -> void:
	var l2: Dictionary = Jeu.dialogues.dialogues["pappel_bon"].lignes["l2"]
	var justes: Array = l2.choix.filter(func(c: Dictionary) -> bool: return c.suivant == "juste")
	assert_eq(l2.choix.size(), 3)
	assert_eq(justes.size(), 1)
	assert_eq(justes[0].texte, "Le Soleil.", "l'emblème de l'avis de la cuisine")


func test_on_peut_refuser_le_bon_d_enzo() -> void:
	_lancee()
	assert_true(Jeu.parler("npc_enzo"))
	var textes := _textes(_lire([1]))
	assert_has(textes, "Enzo|Comme vous voudrez. Le bon reste dans ma poche, au chaud, avec la louche.")
	assert_false(Jeu.etat.a_drapeau("bon_consultation"))
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_m03_bon", "il le propose encore")


func test_voie_b_le_banc_et_le_creneau_public() -> void:
	var banc := _interactif("bench_wait", "banc")
	_m02_finie()
	watch_signals(Jeu)
	assert_false(Jeu.interagir_avec(banc), "rien à attendre avant M03")
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.BANC])
	_lancee()
	assert_true(Jeu.interagir_avec(banc))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.CRENEAU_OUVERT])
	assert_signal_emitted_with_parameters(Jeu, "passage_demande", [QueteM03.POINT_BANC])
	assert_true(QueteM03.circulaire_accessible(Jeu.etat))
	assert_eq(Jeu.etat.valeur("voie_M03"), "B")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_consultation")
	assert_false(Jeu.interagir_avec(banc), "le créneau est déjà ouvert")
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.BANC_CRENEAU_OUVERT])
	assert_signal_emit_count(Jeu, "passage_demande", 1, "un seul fondu")


func test_la_circulaire_reste_gardee_puis_se_lit() -> void:
	var circ := _interactif("circular_HN01", "circulaire", QueteM03.CIRCULAIRE)
	_lancee()
	_lire_avis(["notice_workshop", "notice_kitchen", "notice_admin"])
	watch_signals(Jeu)
	assert_false(Jeu.interagir_avec(circ))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.CIRCULAIRE_GARDEE])
	assert_false(Jeu.etat.a_indice(QueteM03.CIRCULAIRE))
	Jeu.etat.definir_drapeau("circulaire_accessible")
	assert_true(Jeu.interagir_avec(circ))
	assert_signal_emitted_with_parameters(Jeu, "indice_note", [QueteM03.CIRCULAIRE])
	assert_string_contains(Jeu.donnees.texte_indice(QueteM03.CIRCULAIRE), "HN-01")
	assert_string_contains(Jeu.donnees.texte_indice(QueteM03.CIRCULAIRE), "cadran tout noir")
	assert_eq(QueteM03.etape(Jeu.etat), "M03.30")
	assert_eq(Jeu.objectif(), "Comparer la circulaire aux trois avis et au registre public, sur la table de Pappel.")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_circulaire")


## La circulaire lue avant les avis : l'objectif réclame encore les avis, puis passe à la comparaison.
func test_circulaire_avant_les_avis() -> void:
	_lancee()
	Jeu.etat.definir_drapeau("circulaire_accessible")
	Jeu.interagir_avec(_interactif("circular_HN01", "circulaire", QueteM03.CIRCULAIRE))
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.20"] + " (0/3).")
	_lire_avis(["notice_workshop", "notice_kitchen", "notice_admin"])
	assert_eq(QueteM03.etape(Jeu.etat), "M03.30")


func test_libelles_du_banc_et_de_la_circulaire() -> void:
	var banc := _interactif("bench_wait", "banc")
	var circ := _interactif("circular_HN01", "circulaire", QueteM03.CIRCULAIRE)
	_m02_finie()
	assert_eq(Jeu.libelle(banc), "défaut")
	assert_eq(Jeu.libelle(circ), "défaut")
	_lancee()
	assert_eq(Jeu.libelle(banc), "Attendre le créneau public")
	Jeu.etat.definir_drapeau("circulaire_accessible")
	assert_eq(Jeu.libelle(banc), "défaut")
	assert_eq(Jeu.libelle(circ), "Lire la circulaire")


func test_tableau_des_missions_quatrieme_affaire() -> void:
	_m02_finie()
	assert_eq(TableauMissions.fiches(Jeu.etat)[3], "", "pas encore d'affaire")
	assert_eq(TableauMissions.statuts(Jeu.etat)[3], "")
	_lancee()
	assert_eq(TableauMissions.fiches(Jeu.etat)[3], "Premier renseignement")
	assert_eq(TableauMissions.statuts(Jeu.etat), ["RÉGLÉE", "RÉGLÉE", "RÉGLÉE", "EN COURS"])


## Quitter en cours de route : les avis lus, le bon d'Enzo et la consultation ouverte restent.
func test_rechargement_garde_avis_bon_et_consultation() -> void:
	_lancee()
	_lire_avis(["notice_kitchen", "notice_admin"])
	Jeu.etat.definir_drapeau("bon_consultation")
	Jeu.etat.checkpoint("CP02B", QueteM02.POINT_B6)
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "m03"), OK)
	var recharge := s.charger("m03")
	assert_eq(QueteM03.etape(recharge), "M03.20")
	assert_eq(QueteM03.objectif(recharge), QueteM03.OBJECTIFS["M03.20"] + " (2/3).")
	assert_eq(QueteM03.dialogue_pour("npc_pappel", recharge), "pappel_bon")
	recharge.definir_drapeau("circulaire_accessible")
	assert_eq(s.sauver(recharge, "m03"), OK)
	assert_true(QueteM03.circulaire_accessible(s.charger("m03")))
	s.supprimer("m03")


func test_dialogues_de_la_partie_1_existent() -> void:
	assert_eq(Jeu.dialogues.erreurs, [])
	assert_eq(Jeu.donnees.erreurs, [])
	for id in ["olek_m03_attente", "ada_m03_briefing", "ada_m03_rappel", "ada_m03_circulaire", "olek_m03", "enzo_m03_bon",
			"enzo_m03_apres_bon", "enzo_m03", "pappel_circulaire", "pappel_bon", "pappel_consultation", "kranz_m03", "boulon_m03"]:
		assert_true(Jeu.dialogues.dialogues.has(id), id)
	for i in QueteM03.AVIS + [QueteM03.CIRCULAIRE]:
		assert_true(Jeu.donnees.a_indice(i), i)
		assert_false(Jeu.donnees.est_note(i), i + " est un indice (il servira à P03)")
