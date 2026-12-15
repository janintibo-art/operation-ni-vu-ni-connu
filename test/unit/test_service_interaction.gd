extends GutTest

var s: ServiceInteraction
var e: EtatJeu


func before_each() -> void:
	s = ServiceInteraction.new()
	e = EtatJeu.new()


func test_nouvel_indice_note() -> void:
	watch_signals(s)
	assert_true(s.interagir("notice_assignment", "examiner", "CL_BED", e))
	assert_true(e.a_indice("CL_BED"))
	assert_signal_emitted_with_parameters(s, "indice_note", ["CL_BED"])
	assert_signal_emitted_with_parameters(s, "interagi", ["notice_assignment", "examiner"])


func test_deuxieme_fois_ne_duplique_pas() -> void:
	s.interagir("notice_assignment", "examiner", "CL_BED", e)
	watch_signals(s)
	assert_false(s.interagir("notice_assignment", "examiner", "CL_BED", e))
	assert_signal_not_emitted(s, "indice_note")
	assert_eq(e.indices.size(), 1)


func test_objet_sans_indice() -> void:
	assert_false(s.interagir("bench_wait", "s_asseoir", "", e))
	assert_eq(e.indices.size(), 0)


func test_ordre_des_indices_libre() -> void:
	for id in ["CL_PACK", "CL_BED", "CL_LOCKER"]:
		s.interagir("x", "examiner", id, e)
	assert_eq(e.indices.size(), 3)
