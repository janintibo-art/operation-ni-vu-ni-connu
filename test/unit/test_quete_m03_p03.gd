extends GutTest
## M03, partie 2 (S13), par le service de jeu (sans scène) : le registre public, gardé puis lu ; P03, la
## fiche de comparaison (identifiants de preuve, erreur et renvoi de Pappel vers le tableau des avis,
## réponses gardées, aides A1 à A3 avec validation explicite) ; P03 réussi : HN01, page « Preuve HN-01 »
## du carnet, CP03A, dialogues qui changent ; libre dès la consultation ouverte ; rechargement.

const DOSSIER := "user://tests_m03_p03"
const M02_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01",
	"M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02", "inspection_proposee", "range_service_book",
	"range_cup", "range_blanket", "inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02"]
const AVIS := {"notice_workshop": "CL_NOTICE_WORKSHOP", "notice_kitchen": "CL_NOTICE_KITCHEN", "notice_admin": "CL_NOTICE_ADMIN"}

var registre: Interactif


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	registre = Interactif.new()
	registre.id_entite = "public_registry"
	registre.id_action = "registre"
	registre.id_indice = QueteM03.REGISTRE
	registre.libelle = "défaut"
	autofree(registre)


func after_all() -> void:
	Jeu.nouvelle_partie()


## M03 lancée, consultation ouverte ; avec tout = true, les trois avis et la circulaire sont lus.
func _consultation(tout := true) -> void:
	for d in M02_FINIE + ["M03_lancee", "circulaire_annoncee", "circulaire_accessible"]:
		Jeu.etat.definir_drapeau(d)
	for i in QueteM02.LIEUX_BASE:
		Jeu.etat.ajouter_indice(i)
	Jeu.etat.definir_valeur("mission_active", "M03")
	if tout:
		for i in QueteM03.AVIS + [QueteM03.CIRCULAIRE]:
			Jeu.etat.ajouter_indice(i)


## Le registre lu, puis sa fiche ouverte.
func _ouvrir_fiche() -> void:
	if not Jeu.etat.a_indice(QueteM03.REGISTRE):
		assert_true(Jeu.interagir_avec(registre), "lire le registre")
	assert_true(Jeu.interagir_avec(registre), "ouvrir la fiche")
	assert_true(Jeu.en_conversation())


## Choisit la réponse dont le texte est donné, sur la ligne en cours.
func _repondre(texte: String) -> void:
	var l := Jeu.ligne_courante()
	assert_has(l.get("choix", []), texte, "réponse proposée")
	Jeu.conversation_choisir(l.choix.find(texte))


## Lit jusqu'au bout la conversation en cours (première réponse s'il y a un choix) ; rend les textes.
func _finir_conversation() -> Array:
	var textes := []
	var garde := 0
	while Jeu.en_conversation() and garde < 30:
		var l := Jeu.ligne_courante()
		textes.append("%s|%s" % [l.locuteur, l.texte])
		if l.choix.is_empty():
			Jeu.conversation_avancer()
		else:
			Jeu.conversation_choisir(0)
		garde += 1
	return textes


func test_p03_compare_des_identifiants() -> void:
	var p := PuzzleP03Comparaison.new()
	assert_false(p.place("avis", "Avis de l'administration"), "un libellé n'est pas une preuve")
	assert_false(p.place("registre", "HN-02"))
	assert_true(p.place("avis", "CL_NOTICE_KITCHEN"))
	assert_eq(p.validate(), ["avis", "registre"] as Array[String], "fiche incomplète")
	assert_true(p.place("registre", "HN-01"))
	assert_eq(p.validate(), ["avis"] as Array[String], "seule la case fausse est signalée")
	assert_eq(p.get_placement("registre"), "HN-01", "la bonne réponse reste en place")
	assert_true(p.place("avis", "CL_NOTICE_ADMIN"))
	assert_eq(p.validate(), [] as Array[String])
	assert_true(p.is_solved())
	assert_false(p.place("avis", "CL_NOTICE_WORKSHOP"), "plus rien ne bouge une fois résolu")


func test_hn00_meme_etoile_mauvais_code() -> void:
	var p := PuzzleP03Comparaison.new()
	p.place("avis", "CL_NOTICE_ADMIN")
	p.place("registre", "HN-00")
	assert_eq(p.validate(), ["registre"] as Array[String], "l'ancienne ligne barrée ne concorde pas")


func test_chaque_reponse_est_l_identifiant_de_son_rang() -> void:
	for c in PuzzleP03Comparaison.VALEURS:
		assert_eq(FormulaireP03.LIBELLES[c].size(), PuzzleP03Comparaison.VALEURS[c].size(), c)
	var f := FormulaireP03.new()
	f.demarrer()
	f.choisir(FormulaireP03.LIBELLES["avis"].find("Avis de l'administration"))
	assert_eq(f.puzzle.get_placement("avis"), "CL_NOTICE_ADMIN")
	f.choisir(FormulaireP03.LIBELLES["registre"].find("HN-01"))
	assert_true(f.puzzle.is_solved())


func test_le_registre_est_garde_puis_se_lit() -> void:
	for d in M02_FINIE + ["M03_lancee"]:
		Jeu.etat.definir_drapeau(d)
	watch_signals(Jeu)
	assert_false(Jeu.interagir_avec(registre))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.REGISTRE_GARDE])
	assert_false(Jeu.etat.a_indice(QueteM03.REGISTRE))
	assert_eq(Jeu.libelle(registre), "défaut")
	Jeu.etat.definir_drapeau("circulaire_accessible")
	assert_eq(Jeu.libelle(registre), "Consulter le registre public")
	assert_true(Jeu.interagir_avec(registre))
	assert_signal_emitted_with_parameters(Jeu, "indice_note", [QueteM03.REGISTRE])
	assert_false(Jeu.en_conversation(), "on le lit d'abord")
	assert_string_contains(Jeu.donnees.texte_indice(QueteM03.REGISTRE), "HN-01, Étoile, Administration")
	assert_eq(Jeu.libelle(registre), "Comparer la circulaire au registre (P03)")
	assert_true(Jeu.interagir_avec(registre))
	assert_eq(Jeu.ligne_courante().locuteur, FormulaireP03.LOCUTEUR)
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["avis"])


func test_erreur_pappel_renvoie_au_tableau_puis_reussite() -> void:
	_consultation()
	_ouvrir_fiche()
	_repondre("Avis de la cuisine")
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["registre"])
	_repondre("HN-01")
	var l := Jeu.ligne_courante()
	assert_eq(l.locuteur, "Cpl Pappel")
	assert_string_contains(l.texte, "Refusé")
	assert_string_contains(l.texte, "tableau des avis", "Pappel renvoie au tableau des avis")
	assert_eq(l.choix, [FormulaireP03.CORRIGER, FormulaireP03.AIDE, FormulaireP03.RENDRE])
	assert_false(QueteM03.hn01(Jeu.etat), "une erreur n'efface ni ne donne rien")
	_repondre(FormulaireP03.CORRIGER)
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["avis"], "seul l'avis est redemandé")
	watch_signals(Jeu)
	_repondre("Avis de l'administration")
	assert_true(QueteM03.hn01(Jeu.etat))
	assert_true(Jeu.etat.a_indice(QueteM03.PREUVE), "page « Preuve HN-01 » au carnet")
	assert_true(Jeu.donnees.est_preuve(QueteM03.PREUVE))
	assert_signal_emitted_with_parameters(Jeu, "indice_note", [QueteM03.PREUVE])
	assert_signal_emitted_with_parameters(Jeu, "checkpoint_atteint", ["CP03A"])
	assert_eq(Jeu.etat.point_sur, QueteM03.POINT_BANC)
	assert_eq(Jeu.etat.valeur("aide_P03"), 0)
	assert_eq(Jeu.interlocuteur, "npc_pappel")
	var textes := _finir_conversation()
	assert_eq(textes[0], "Cpl Pappel|Avis de l'administration, ligne HN-01... Ça concorde ! Ça concorde de partout !")
	assert_has(textes, "|Pappel tamponne la fiche. Puis le registre. Puis, dans l'élan, la table.")
	assert_eq(QueteM03.etape(Jeu.etat), "M03.40")
	assert_eq(Jeu.objectif(), "Rapporter la preuve HN-01 à la Taupinière et l'épingler sous ORIGINE, au tableau des preuves.")


func test_rendre_la_fiche_garde_les_bonnes_reponses() -> void:
	_consultation()
	_ouvrir_fiche()
	_repondre("Avis de l'administration")
	_repondre("HN-00")
	assert_string_contains(Jeu.ligne_courante().texte, "Regardez bien le code")
	_repondre(FormulaireP03.RENDRE)
	assert_false(Jeu.en_conversation())
	assert_false(QueteM03.hn01(Jeu.etat))
	_ouvrir_fiche()
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["registre"], "l'avis juste est resté")
	_repondre("HN-01")
	assert_true(QueteM03.hn01(Jeu.etat))


func test_aides_a1_a2_puis_a3_a_valider() -> void:
	_consultation()
	_ouvrir_fiche()
	_repondre(FormulaireP03.AIDE)
	assert_eq(Jeu.ligne_courante().locuteur, "Aide")
	assert_eq(Jeu.ligne_courante().texte, QueteM03.aide_p03(1))
	assert_string_contains(QueteM03.aide_p03(1), "HN-01")
	Jeu.conversation_avancer()
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["avis"], "retour à la question")
	_repondre(FormulaireP03.AIDE)
	assert_string_starts_with(Jeu.ligne_courante().texte, "Carnet :")
	Jeu.conversation_avancer()
	_repondre(FormulaireP03.AIDE)
	var l := Jeu.ligne_courante()
	assert_string_starts_with(l.texte, "Solution :")
	assert_eq(l.choix, [FormulaireP03.REMPLIR, FormulaireP03.CONTINUER], "la solution se valide explicitement")
	_repondre(FormulaireP03.CONTINUER)
	assert_false(QueteM03.hn01(Jeu.etat), "rien n'est rempli sans le demander")
	assert_eq(Jeu.ligne_courante().texte, FormulaireP03.QUESTIONS["avis"])
	_repondre(FormulaireP03.AIDE)
	_repondre(FormulaireP03.REMPLIR)
	assert_true(QueteM03.hn01(Jeu.etat))
	assert_eq(Jeu.etat.valeur("aide_P03"), 3, "aide la plus forte notée pour le bilan")


## Comme P01 (D08) : la fiche s'ouvre dès la consultation ouverte, sans avoir tout lu ; la preuve
## suffit ensuite à passer à l'étape suivante.
func test_p03_libre_des_la_consultation() -> void:
	_consultation(false)
	assert_eq(QueteM03.etape(Jeu.etat), "M03.20")
	_ouvrir_fiche()
	_repondre("Avis de l'administration")
	_repondre("HN-01")
	assert_true(QueteM03.hn01(Jeu.etat))
	assert_eq(QueteM03.etape(Jeu.etat), "M03.40")


func test_pas_de_recompense_en_double() -> void:
	_consultation()
	assert_true(QueteM03.valider_p03(Jeu.etat, 1))
	assert_false(QueteM03.valider_p03(Jeu.etat, 3))
	assert_eq(Jeu.etat.valeur("aide_P03"), 1)
	Jeu.etat.ajouter_indice(QueteM03.REGISTRE)
	watch_signals(Jeu)
	assert_false(Jeu.interagir_avec(registre))
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.REGISTRE_TAMPONNE])
	assert_false(Jeu.en_conversation(), "plus de fiche à remplir")
	assert_eq(Jeu.libelle(registre), "défaut")


func test_la_fiche_se_ferme_avec_une_nouvelle_partie() -> void:
	_consultation()
	_ouvrir_fiche()
	Jeu.nouvelle_partie()
	assert_false(Jeu.en_conversation())
	assert_eq(Jeu.formulaire_p03.puzzle.get_placement("avis"), "")


func test_dialogues_apres_la_preuve() -> void:
	_consultation()
	assert_eq(Missions.dialogue_pour("npc_kessel", Jeu.etat), "", "le colonel n'est pas encore sorti")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_consultation")
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_circulaire")
	QueteM03.valider_p03(Jeu.etat, 0)
	assert_eq(Missions.dialogue_pour("npc_ada", Jeu.etat), "ada_m03_preuve")
	assert_eq(Missions.dialogue_pour("npc_pappel", Jeu.etat), "pappel_hn01")
	assert_eq(Missions.dialogue_pour("npc_enzo", Jeu.etat), "enzo_m03_fin")
	assert_eq(Missions.dialogue_pour("npc_kessel", Jeu.etat), "kessel_m03")
	assert_true(Jeu.parler("npc_kessel"))
	var textes := _finir_conversation()
	assert_has(textes, "Col von Kessel|Pourquoi ? Parce que c'est écrit. Et c'est écrit parce que... c'est une initiative de mon initiative !")


func test_rechargement_apres_p03() -> void:
	_consultation()
	Jeu.etat.ajouter_indice(QueteM03.REGISTRE)
	QueteM03.valider_p03(Jeu.etat, 2)
	Jeu.etat.checkpoint("CP03A", QueteM03.POINT_BANC)
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "p03"), OK)
	var recharge := s.charger("p03")
	assert_eq(QueteM03.etape(recharge), "M03.40")
	assert_true(recharge.a_indice(QueteM03.PREUVE))
	assert_eq(recharge.valeur("aide_P03"), 2)
	assert_eq(recharge.dernier_checkpoint, "CP03A")
	assert_eq(recharge.point_sur, QueteM03.POINT_BANC)
	assert_false(QueteM03.peut_ouvrir_p03(recharge), "P03 ne se rejoue pas")
	s.supprimer("p03")


func test_donnees_de_la_partie_2() -> void:
	assert_eq(Jeu.dialogues.erreurs, [])
	assert_eq(Jeu.donnees.erreurs, [])
	for id in ["p03_tampon", "pappel_hn01", "kessel_m03", "enzo_m03_fin", "ada_m03_preuve"]:
		assert_true(Jeu.dialogues.dialogues.has(id), id)
	assert_true(Jeu.donnees.a_indice(QueteM03.REGISTRE))
	assert_false(Jeu.donnees.est_note(QueteM03.REGISTRE), "le registre est un indice")
	assert_false(Jeu.donnees.est_preuve(QueteM03.REGISTRE))
	assert_true(Jeu.donnees.est_preuve(QueteM03.PREUVE))
	assert_eq(Jeu.donnees.mission_indice(QueteM03.PREUVE), "M03")
	assert_eq(FabriquePersonnage.profils().kessel.nom, "Col von Kessel")
