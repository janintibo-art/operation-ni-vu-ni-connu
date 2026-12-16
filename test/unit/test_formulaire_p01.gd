extends GutTest
## P01 présenté en questions : erreurs, cases à vérifier, aides, reprise.

var f: FormulaireP01


func before_each() -> void:
	f = FormulaireP01.new()


func _repondre(valeur: String) -> void:
	f.choisir(f.ligne().choix.find(valeur))


func test_bonne_reponse_directe() -> void:
	watch_signals(f)
	f.demarrer()
	_repondre("6-2")
	_repondre("K-12")
	_repondre("P-3")
	assert_false(f.en_cours())
	assert_signal_emitted_with_parameters(f, "termine", [true])
	assert_true(f.puzzle.is_solved())


func test_erreur_ne_redemande_que_les_cases_a_verifier() -> void:
	f.demarrer()
	_repondre("K-12")
	_repondre("6-2")
	_repondre("P-3")
	assert_string_contains(f.ligne().texte, "lit, casier")
	assert_false(f.ligne().texte.contains("paquetage"), "la bonne case n'est pas signalée")
	f.choisir(0)
	assert_string_contains(f.ligne().texte, "Lit")
	_repondre("6-2")
	assert_string_contains(f.ligne().texte, "Casier")
	_repondre("K-12")
	assert_true(f.puzzle.is_solved())


func test_fermer_puis_reprendre_garde_les_reponses() -> void:
	watch_signals(f)
	f.demarrer()
	_repondre("6-2")
	f.interrompre()
	assert_signal_emitted_with_parameters(f, "termine", [false])
	f.demarrer()
	assert_string_contains(f.ligne().texte, "Casier", "le lit est déjà rempli")


func test_aides_graduelles() -> void:
	f.demarrer()
	_repondre(FormulaireP01.AIDE)
	assert_eq(f.niveau_aide, 1)
	assert_false(f.ligne().texte.contains("6-2"), "A1 ne donne pas la solution")
	f.avancer()
	_repondre(FormulaireP01.AIDE)
	f.avancer()
	_repondre(FormulaireP01.AIDE)
	assert_eq(f.niveau_aide, 3)
	assert_string_contains(f.ligne().texte, "Solution")
	f.avancer()
	assert_string_contains(f.ligne().texte, "Lit", "retour à la question")
