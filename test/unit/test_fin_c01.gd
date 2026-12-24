extends GutTest
## M03, partie 3 (S14, S15) et fin du chapitre 1, par le service de jeu (sans scène) : la preuve HN-01
## épinglée sous ORIGINE au tableau des preuves (une autre page : Ada explique, sans pénalité), le point
## avec Ada et Olek (M03_done, C01_done, CP03B), le bilan interactif et non bloquant, Boulon et Ada,
## « Chapitre 1 terminé » et l'exploration libre ; interruptions, rechargement, répliques d'après.

const DOSSIER := "user://tests_fin_c01"
const M02_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01",
	"M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02", "inspection_proposee", "range_service_book",
	"range_cup", "range_blanket", "inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02"]

var tableau: Interactif
var messages: Array[String] = []


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	tableau = Interactif.new()
	tableau.id_entite = "evidence_board"
	tableau.id_action = "preuves"
	tableau.id_indice = "CL_EVIDENCE"
	tableau.libelle = "Examiner le tableau des preuves"
	autofree(tableau)
	messages.clear()
	Jeu.message.connect(_sur_message)


func after_each() -> void:
	Jeu.message.disconnect(_sur_message)


func after_all() -> void:
	Jeu.nouvelle_partie()


func _sur_message(t: String) -> void:
	messages.append(t)


## P03 réussi (preuve HN-01 au carnet), comme à la fin de la partie 2.
func _preuve() -> void:
	for d in M02_FINIE + ["M03_lancee", "circulaire_annoncee", "circulaire_accessible", "kessel_passe"]:
		Jeu.etat.definir_drapeau(d)
	for i in QueteM02.LIEUX_BASE + QueteM03.AVIS + [QueteM03.CIRCULAIRE, QueteM03.REGISTRE]:
		Jeu.etat.ajouter_indice(i)
	Jeu.etat.definir_valeur("mission_active", "M03")
	assert_true(QueteM03.valider_p03(Jeu.etat, 1))


## Choisit la réponse dont le texte est donné, sur la ligne en cours.
func _repondre(texte: String) -> void:
	var l := Jeu.ligne_courante()
	assert_has(l.get("choix", []), texte, "réponse proposée")
	Jeu.conversation_choisir(l.choix.find(texte))


func _titre(id: String) -> String:
	return Jeu.donnees.titre_indice(id)


## Épingle la preuve au tableau : le point avec Ada commence.
func _epingler() -> void:
	assert_true(Jeu.interagir_avec(tableau))
	_repondre(_titre(QueteM03.PREUVE))


## Passe les lignes sans choix de la conversation en cours ; rend les « locuteur|texte » vus.
func _avancer_tout() -> Array:
	var vus := []
	var garde := 0
	while Jeu.en_conversation() and Jeu.ligne_courante().choix.is_empty() and garde < 20:
		var l := Jeu.ligne_courante()
		vus.append("%s|%s" % [l.locuteur, l.texte])
		Jeu.conversation_avancer()
		garde += 1
	return vus


func test_m03_40_rapporter_et_epingler_sous_origine() -> void:
	_preuve()
	assert_eq(QueteM03.etape(Jeu.etat), "M03.40")
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.40"])
	assert_string_contains(Jeu.objectif(), "ORIGINE")
	assert_eq(Jeu.libelle(tableau), "Épingler la preuve HN-01 sous ORIGINE")
	assert_true(Jeu.interagir_avec(tableau))
	var l := Jeu.ligne_courante()
	assert_eq(l.locuteur, FormulairePreuves.LOCUTEUR)
	assert_eq(l.texte, FormulairePreuves.QUESTION)
	var attendus := []
	for p in QueteM03.PAGES_ORIGINE:
		attendus.append(_titre(p))
	attendus.append(FormulairePreuves.RANGER)
	assert_eq(l.choix, attendus, "les pages de M03 du carnet, la preuve en dernier")
	assert_false(Jeu.interagir_avec(tableau), "pas deux fois pendant la conversation")


func test_seules_les_pages_relevees_sont_proposees() -> void:
	_preuve()
	Jeu.etat.indices.erase("CL_NOTICE_ADMIN")
	Jeu.interagir_avec(tableau)
	assert_does_not_have(Jeu.ligne_courante().choix, _titre("CL_NOTICE_ADMIN"))
	assert_has(Jeu.ligne_courante().choix, _titre(QueteM03.PREUVE))


func test_une_autre_page_ada_explique_sans_penalite() -> void:
	_preuve()
	var avant := Jeu.etat.indices.duplicate()
	Jeu.interagir_avec(tableau)
	for p in ["CL_NOTICE_ADMIN", "CL_HN01_circular", "CL_HN01_registry"]:
		_repondre(_titre(p))
		var l := Jeu.ligne_courante()
		assert_eq(l.locuteur, "Ada")
		assert_eq(l.texte, QueteM03.remarque_page(p))
		assert_eq(l.choix, [FormulairePreuves.AUTRE, FormulairePreuves.RANGER])
		_repondre(FormulairePreuves.AUTRE)
		assert_eq(Jeu.ligne_courante().texte, FormulairePreuves.QUESTION)
	assert_false(QueteM03.epinglee(Jeu.etat))
	assert_eq(Jeu.etat.indices, avant, "aucune page perdue")
	_repondre(FormulairePreuves.RANGER)
	assert_false(Jeu.en_conversation())
	assert_eq(QueteM03.etape(Jeu.etat), "M03.40")
	assert_eq(messages, [])
	assert_true(Jeu.interagir_avec(tableau), "le tableau se rouvre")


func test_epingler_ne_vaut_que_pour_la_preuve() -> void:
	_preuve()
	for p in ["CL_NOTICE_ADMIN", "CL_HN01_circular", "CL_HN01_registry", "HN-01"]:
		assert_false(QueteM03.epingler(Jeu.etat, p), p)
	assert_true(QueteM03.epingler(Jeu.etat, QueteM03.PREUVE))
	assert_false(QueteM03.epingler(Jeu.etat, QueteM03.PREUVE), "une seule fois")


func test_avant_la_preuve_le_tableau_s_examine() -> void:
	Jeu.etat.definir_drapeau("entree_base")
	assert_eq(Jeu.libelle(tableau), "Examiner le tableau des preuves")
	assert_true(Jeu.interagir_avec(tableau))
	assert_true(Jeu.etat.a_indice("CL_EVIDENCE"))
	assert_false(Jeu.en_conversation())
	assert_false(QueteM03.epingler(Jeu.etat, QueteM03.PREUVE), "rien à épingler sans la preuve")


func test_dialogues_avant_d_epingler() -> void:
	_preuve()
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_preuve")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "olek_m03_preuve")
	assert_eq(Missions.dialogue_pour("npc_boulon", Jeu.etat), "boulon_m03")
	assert_true(Jeu.parler("npc_ada"))
	var vus := _avancer_tout()
	assert_string_contains(vus.back(), "tableau des preuves, sous ORIGINE")


func test_la_preuve_epinglee_puis_le_point_avec_ada_et_olek() -> void:
	_preuve()
	_epingler()
	assert_true(QueteM03.epinglee(Jeu.etat))
	assert_eq(Jeu.dialogues.id_actuel, "m03_point")
	assert_eq(Jeu.interlocuteur, "npc_ada")
	assert_eq(QueteM03.etape(Jeu.etat), "M03.45")
	var vus := _avancer_tout()
	assert_eq(vus[0], "|La fiche tamponnée par Pappel est épinglée sous ORIGINE.")
	assert_has(vus, "Ada|Un cadran noir, une circulaire, et quelqu'un de très pressé. C'est peu, mais c'est un début.")
	assert_has(vus, "Olek|Le prochain document devrait nous dire d'où elle vient.")
	assert_has(vus, "Ada|Il y a quelque chose derrière ce cadran. Et pour une fois, ce n'est pas Boulon.")
	assert_true(Jeu.etat.a_drapeau("M03_done"))
	assert_true(Jeu.etat.a_drapeau("C01_done"))
	assert_eq(Jeu.etat.valeur("mission_active"), "", "aucune mission C02 active")
	assert_eq(Jeu.etat.dernier_checkpoint, "CP03B")
	assert_eq(Jeu.etat.point_sur, QueteM03.POINT_TABLEAU)
	assert_eq(Missions.active(Jeu.etat), "")
	assert_eq(QueteM03.etape(Jeu.etat), "")
	assert_eq(Jeu.objectif(), Missions.OBJECTIF_LIBRE)
	assert_string_contains(Jeu.objectif(), "Chapitre 1 terminé")
	# Le bilan s'ouvre aussitôt ; le message de fin attend qu'on le quitte.
	assert_true(Jeu.bilan.en_cours())
	var l := Jeu.ligne_courante()
	assert_eq(l.locuteur, BilanC01.TITRE)
	var choix := BilanC01.RUBRIQUES.duplicate()
	choix.append(FormulaireBilan.FERMER)
	assert_eq(l.choix, choix)
	assert_eq(messages, [])


func test_le_bilan_se_lit_puis_boulon_et_ada() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	for nom: String in BilanC01.RUBRIQUES:
		_repondre(nom)
		var l := Jeu.ligne_courante()
		assert_string_contains(l.locuteur, nom)
		assert_eq(l.texte, BilanC01.rubrique(nom, Jeu.etat, Jeu.donnees, Jeu.dialogues))
		assert_ne(l.texte, "")
		assert_eq(l.choix, [])
		Jeu.conversation_avancer()
		assert_eq(Jeu.ligne_courante().locuteur, BilanC01.TITRE, "retour au sommaire")
	_repondre(FormulaireBilan.FERMER)
	assert_false(Jeu.bilan.en_cours())
	assert_eq(Jeu.dialogues.id_actuel, "c01_fin")
	assert_eq(Jeu.interlocuteur, "npc_boulon")
	var vus := _avancer_tout()
	assert_eq(vus, ["Boulon|Je peux nous fabriquer un lecteur de documents !", "Ada|Commencez par une lampe qui s'allume.",
		"Boulon|Une lampe. D'accord. Une lampe qui lit les documents, alors."])
	assert_false(Jeu.en_conversation(), "liberté de déplacement")
	assert_eq(messages, [QueteM03.FIN_CHAPITRE])
	assert_string_contains(QueteM03.FIN_CHAPITRE, "Chapitre 1 terminé")


func test_quitter_le_bilan_ne_retient_pas_le_joueur() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	assert_true(Jeu.bilan.en_cours())
	Jeu.conversation_interrompre()
	assert_false(Jeu.en_conversation())
	assert_eq(Jeu.dialogues.id_actuel, "", "Boulon ne s'impose pas")
	assert_eq(messages, [QueteM03.FIN_CHAPITRE])
	assert_true(Jeu.etat.a_drapeau("C01_done"))


func test_quitter_boulon_affiche_aussi_la_fin() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	_repondre(FormulaireBilan.FERMER)
	Jeu.conversation_interrompre()
	assert_false(Jeu.en_conversation())
	assert_eq(messages, [QueteM03.FIN_CHAPITRE])


func test_point_interrompu_avant_la_fin_se_reprend() -> void:
	_preuve()
	_epingler()
	Jeu.conversation_avancer()
	Jeu.conversation_interrompre()
	assert_false(Jeu.en_conversation())
	assert_false(QueteM03.terminee(Jeu.etat))
	assert_eq(QueteM03.etape(Jeu.etat), "M03.45")
	assert_eq(Jeu.objectif(), QueteM03.OBJECTIFS["M03.45"])
	assert_eq(messages, [])
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "m03_point")
	assert_eq(Missions.dialogue_pour("npc_olek", Jeu.etat), "m03_point")
	assert_eq(Jeu.libelle(tableau), "Faire le point avec Ada")
	assert_true(Jeu.interagir_avec(tableau), "le tableau reprend le point")
	assert_eq(Jeu.dialogues.id_actuel, "m03_point")
	Jeu.conversation_interrompre()
	assert_true(Jeu.parler("npc_ada"))
	assert_eq(Jeu.dialogues.id_actuel, "m03_point")
	_avancer_tout()
	assert_true(QueteM03.terminee(Jeu.etat))
	assert_true(Jeu.bilan.en_cours())


func test_point_quitte_a_sa_derniere_replique() -> void:
	_preuve()
	_epingler()
	for i in 5:
		Jeu.conversation_avancer()
	assert_true(QueteM03.terminee(Jeu.etat), "la dernière réplique est affichée")
	Jeu.conversation_interrompre()
	assert_false(Jeu.en_conversation(), "pas de bilan imposé")
	assert_eq(messages, [QueteM03.FIN_CHAPITRE])


func test_apres_le_chapitre() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	Jeu.conversation_interrompre()
	messages.clear()
	for p in [["npc_ada", "ada_c01_apres"], ["npc_olek", "olek_c01_apres"], ["npc_boulon", "boulon_c01_apres"],
			["npc_enzo", "enzo_m03_fin"], ["npc_pappel", "pappel_hn01"], ["npc_kessel", "kessel_m03"], ["npc_kranz", "kranz_m03"]]:
		assert_eq(Missions.dialogue_pour(p[0], Jeu.etat), p[1], p[0])
		assert_true(Jeu.dialogues.existe(p[1]), p[1])
	assert_eq(Jeu.libelle(tableau), "Relire le bilan du chapitre 1")
	assert_true(Jeu.interagir_avec(tableau))
	assert_true(Jeu.bilan.en_cours())
	_repondre(FormulaireBilan.FERMER)
	assert_false(Jeu.en_conversation(), "relu, le bilan n'enchaîne sur rien")
	assert_eq(messages, [])
	assert_eq(QueteM03.attendre(Jeu.etat), QueteM03.BANC)
	assert_eq(TableauMissions.statuts(Jeu.etat)[3], TableauMissions.REGLEE)


func test_rechargement_a_la_fin_du_chapitre() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "fin_c01"), OK)
	var r := s.charger("fin_c01")
	assert_true(r.a_drapeau("C01_done"))
	assert_true(QueteM03.epinglee(r))
	assert_eq(r.dernier_checkpoint, "CP03B")
	assert_eq(r.point_sur, QueteM03.POINT_TABLEAU)
	assert_eq(QueteM03.etape(r), "", "aucune étape ne se réactive")
	assert_eq(Missions.active(r), "")
	assert_eq(Missions.objectif(r), Missions.OBJECTIF_LIBRE)
	assert_false(QueteM03.peut_epingler(r))
	assert_false(QueteM03.peut_ouvrir_p03(r))
	s.supprimer("fin_c01")


func test_nouvelle_partie_ferme_le_bilan_sans_message() -> void:
	_preuve()
	_epingler()
	_avancer_tout()
	assert_true(Jeu.bilan.en_cours())
	Jeu.nouvelle_partie()
	assert_false(Jeu.en_conversation())
	assert_false(Jeu.bilan.en_cours())
	assert_eq(messages, [])


func test_bilan_sommaire_preuves_objectifs_aides() -> void:
	var e := EtatJeu.new()
	for d in ["M01_done", "M02_done", "M03_done", "HN01", "HN01_classee"]:
		e.definir_drapeau(d)
	for i in ["CL_BED", "CL_BOARD", QueteM03.PREUVE]:
		e.ajouter_indice(i)
	e.temps_de_jeu = 3900.0
	var accueil := BilanC01.accueil(e, Jeu.donnees)
	assert_string_contains(accueil, "Trois missions réglées, 3 pages au carnet, dont 1 preuve.")
	assert_string_contains(accueil, "1\u00a0h\u00a005")
	var preuves := BilanC01.preuves(e, Jeu.donnees)
	assert_string_contains(preuves, _titre(QueteM03.PREUVE))
	assert_string_contains(preuves, "Épinglée sous ORIGINE")
	assert_string_contains(preuves, "Au carnet : 1 indice, 1 note et 1 preuve.")
	var objectifs := BilanC01.objectifs(e)
	for m in BilanC01.MISSIONS:
		assert_string_contains(objectifs, m[1])
	var aides := BilanC01.aides(e)
	assert_string_contains(aides, "Affectation (P01) : non noté.")
	assert_string_contains(aides, "Cadrans de l'étagère (P02) : sans aide.")
	e.definir_valeur("aide_P01", 1)
	e.definir_valeur("aide_P02", 3)
	e.definir_valeur("aide_P03", 2)
	aides = BilanC01.aides(e)
	assert_string_contains(aides, "Affectation (P01) : un rappel de l'indice.")
	assert_string_contains(aides, "Cadrans de l'étagère (P02) : jusqu'à la solution d'Olek.")
	assert_string_contains(aides, "Fiche de comparaison (P03) : jusqu'aux lignes du carnet.")
	assert_string_contains(aides, BilanC01.FIN_AIDES)
	assert_eq(BilanC01.duree(20.0), "moins d'une minute")
	assert_eq(BilanC01.duree(754.0), "12\u00a0min")


func test_bilan_choix_voies_et_reponses() -> void:
	var e := EtatJeu.new()
	assert_eq(BilanC01.choix(e, Jeu.dialogues), "Aucun choix noté pour cette partie.")
	e.definir_valeur("voie_P01", "B")
	e.definir_valeur("voie_M03", "A")
	e.definir_valeur("choix_kessel_m03", "Félicitations, mon colonel.")
	var t := BilanC01.choix(e, Jeu.dialogues)
	assert_string_contains(t, BilanC01.VOIES[0][1]["B"])
	assert_string_contains(t, BilanC01.VOIES[1][1]["A"])
	assert_string_contains(t, "Au colonel von Kessel : « Félicitations, mon colonel. »")
	assert_string_contains(t, BilanC01.FIN_CHOIX)
	assert_false(t.contains("À Ada"), "aucune réponse inventée")


func test_les_reponses_des_dialogues_marques_bilan_sont_retenues() -> void:
	for id in ["kranz_accueil", "ada_m02_fin", "kessel_m03"]:
		assert_true(Jeu.dialogues.dialogues[id].has("bilan"), id)
	assert_true(Jeu.parler("npc_kranz"))
	assert_eq(Jeu.dialogues.id_actuel, "kranz_accueil")
	_repondre("Où puis-je vérifier mon affectation ?")
	assert_eq(Jeu.etat.valeur("choix_kranz_accueil"), "Où puis-je vérifier mon affectation ?")
	Jeu.conversation_interrompre()
	assert_true(Jeu.dialogues.demarrer("enzo_accueil", Jeu.etat))
	_repondre("Merci du conseil.")
	Jeu.conversation_interrompre()
	assert_null(Jeu.etat.valeur("choix_enzo_accueil"), "dialogue non marqué : rien de retenu")


func test_aide_p01_notee_pour_le_bilan() -> void:
	Jeu.etat.definir_drapeau("M01_lancee")
	var f := Interactif.new()
	f.id_entite = "counter_form"
	f.id_action = "p01"
	autofree(f)
	assert_true(Jeu.interagir_avec(f))
	_repondre(FormulaireP01.AIDE)
	Jeu.conversation_avancer()
	for v in ["6-2", "K-12", "P-3"]:
		_repondre(v)
	assert_eq(Jeu.etat.valeur("aide_P01"), 1)
	assert_eq(Jeu.dialogues.id_actuel, "p01_voie")


func test_donnees_de_la_partie_3() -> void:
	assert_eq(Jeu.dialogues.erreurs, [])
	for id in ["m03_point", "c01_fin", "olek_m03_preuve", "ada_c01_apres", "olek_c01_apres", "boulon_c01_apres"]:
		assert_true(Jeu.dialogues.existe(id), id)
	var fin: Dictionary = Jeu.dialogues.dialogues.m03_point.lignes.l6
	assert_eq(fin.effets.drapeaux, ["M03_done", "C01_done"])
	assert_eq(fin.effets.checkpoint, ["CP03B", QueteM03.POINT_TABLEAU])
	assert_false(fin.has("suivant"), "dernière réplique du point")
	for p in QueteM03.PAGES_ORIGINE:
		assert_true(Jeu.donnees.a_indice(p), p)
	assert_true(Jeu.donnees.est_preuve(QueteM03.PAGES_ORIGINE.back()), "la preuve est la seule à convenir")
