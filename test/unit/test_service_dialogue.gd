extends GutTest
## Dialogues : données valides, choix, effets, interruption.

var d: ServiceDialogue
var etat: EtatJeu


func before_each() -> void:
	d = ServiceDialogue.charger()
	etat = EtatJeu.new()


func test_donnees_sans_erreur() -> void:
	assert_eq(d.erreurs, [] as Array[String])
	for id in ["kranz_accueil", "enzo_accueil", "p01_voie", "olek_m01", "ada_m01", "enzo_secret"]:
		assert_true(d.existe(id), id)


func test_kranz_choix_puis_effets_et_checkpoint() -> void:
	watch_signals(d)
	assert_true(d.demarrer("kranz_accueil", etat))
	assert_eq(d.ligne().choix.size(), 2)
	assert_false(d.avancer(etat), "un choix est attendu")
	assert_true(d.choisir(1, etat))
	assert_string_contains(d.ligne().texte, "tableau d'affectation")
	d.avancer(etat)
	assert_true(etat.a_drapeau("M01_lancee"))
	assert_eq(etat.valeur("mission_active"), "M01")
	assert_signal_emitted_with_parameters(d, "checkpoint_demande", ["CP01A", "spawn_arrival"])
	d.avancer(etat)
	assert_false(d.en_cours())
	assert_signal_emitted_with_parameters(d, "termine", ["kranz_accueil"])


func test_voie_b_ajoute_la_suspicion() -> void:
	d.demarrer("p01_voie", etat)
	d.choisir(1, etat)
	assert_eq(etat.valeur("voie_P01"), "B")
	assert_eq(float(etat.valeur("suspicion_camp")), 10.0)
	while d.en_cours():
		d.avancer(etat)
	assert_true(etat.a_drapeau("assignment_valid"))


func test_interrompre_garde_les_effets_deja_appliques() -> void:
	d.demarrer("enzo_accueil", etat)
	d.choisir(0, etat)
	d.interrompre()
	assert_false(d.en_cours())
	assert_true(etat.a_drapeau("aide_enzo_M01"))


func test_dialogue_inconnu_refuse() -> void:
	assert_false(d.demarrer("n_existe_pas", etat))
	assert_false(d.en_cours())
