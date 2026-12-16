extends GutTest
## M01 de bout en bout par le service de jeu (sans scène) : voies A et B,
## objectifs, checkpoints et rechargement.

const DOSSIER := "user://tests_m01"


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false


func after_all() -> void:
	Jeu.nouvelle_partie()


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


func _remplir_p01(valeurs: Array) -> void:
	for v in valeurs:
		var l := Jeu.ligne_courante()
		Jeu.conversation_choisir(l.choix.find(v))


func _jouer_m01(voie: int) -> void:
	assert_eq(QueteM01.etape(Jeu.etat), "M01.10")
	assert_true(Jeu.parler("npc_kranz"))
	_finir_conversation()
	assert_eq(Jeu.etat.dernier_checkpoint, "CP01A")
	assert_eq(QueteM01.etape(Jeu.etat), "M01.20")
	for i in [["notice_assignment", "CL_BED"], ["locker_K12", "CL_LOCKER"], ["registry_equipment", "CL_PACK"]]:
		Jeu.interagir_avec(_interactif(i[0], "examiner", i[1]))
	assert_eq(QueteM01.etape(Jeu.etat), "M01.30")
	assert_true(Jeu.interagir_avec(_interactif("counter_form", "p01")))
	_remplir_p01(["6-2", "K-12", "P-3"])
	assert_eq(Jeu.ligne_courante().locuteur, "Sgt Kranz", "Kranz arrive après le formulaire")
	_finir_conversation(voie)
	assert_true(Jeu.etat.a_drapeau("assignment_valid"))
	assert_eq(Jeu.etat.dernier_checkpoint, "CP01B")
	assert_eq(QueteM01.etape(Jeu.etat), "M01.40")
	Jeu.parler("npc_olek")
	assert_eq(Jeu.dialogues.id_actuel, "olek_avant", "Olek attend le paquetage")
	_finir_conversation()
	Jeu.entrer_zone("barracks_06")
	Jeu.interagir_avec(_interactif("bed_6_2", "ranger"))
	Jeu.parler("npc_olek")
	_finir_conversation()
	Jeu.parler("npc_ada")
	_finir_conversation()
	assert_true(Jeu.etat.a_drapeau("M01_done"))
	assert_eq(Jeu.etat.dernier_checkpoint, "CP01C")
	assert_eq(Jeu.etat.point_sur, "spawn_barracks_06")
	assert_eq(QueteM01.etape(Jeu.etat), "M01.fin")


func test_m01_voie_a() -> void:
	_jouer_m01(0)
	assert_eq(Jeu.etat.valeur("voie_P01"), "A")
	assert_eq(float(Jeu.etat.valeur("suspicion_camp", 0)), 0.0)


func test_m01_voie_b() -> void:
	_jouer_m01(1)
	assert_eq(Jeu.etat.valeur("voie_P01"), "B")
	assert_eq(float(Jeu.etat.valeur("suspicion_camp")), 10.0)


func test_indices_avant_kranz_sont_repris() -> void:
	for i in ["CL_BED", "CL_LOCKER", "CL_PACK"]:
		Jeu.interagir_avec(_interactif("x_" + i, "examiner", i))
	assert_eq(QueteM01.etape(Jeu.etat), "M01.10")
	Jeu.parler("npc_kranz")
	_finir_conversation()
	assert_eq(QueteM01.etape(Jeu.etat), "M01.30", "les indices déjà relevés comptent")


func test_formulaire_ferme_avant_la_mission() -> void:
	assert_false(Jeu.interagir_avec(_interactif("counter_form", "p01")))
	assert_false(Jeu.en_conversation())


func test_ranger_refuse_avant_correction() -> void:
	Jeu.interagir_avec(_interactif("bed_6_2", "ranger"))
	assert_false(Jeu.etat.a_drapeau("paquetage_range"))


func test_rechargement_etat_unique_apres_voie_a_puis_b() -> void:
	_jouer_m01(0)
	var s := ServiceSauvegarde.new(DOSSIER)
	assert_eq(s.sauver(Jeu.etat, "m01"), OK)
	var recharge := s.charger("m01")
	assert_eq(QueteM01.etape(recharge), "M01.fin")
	assert_eq(recharge.valeur("voie_P01"), "A")
	Jeu.etat = recharge
	# Tenter la voie B après coup : le formulaire est fermé, rien ne change.
	assert_false(Jeu.interagir_avec(_interactif("counter_form", "p01")))
	Jeu._sur_formulaire_termine(true)
	assert_false(Jeu.en_conversation(), "pas de second choix de voie")
	assert_eq(Jeu.etat.valeur("voie_P01"), "A")
	assert_eq(QueteM01.dialogue_pour("npc_enzo", Jeu.etat), "enzo_secret")
	s.supprimer("m01")


func test_objectif_suit_les_indices() -> void:
	Jeu.parler("npc_kranz")
	_finir_conversation()
	assert_string_contains(Jeu.objectif(), "(0/3)")
	Jeu.interagir_avec(_interactif("notice_assignment", "examiner", "CL_BED"))
	assert_string_contains(Jeu.objectif(), "(1/3)")


## Choix de Tibo (16/12, audit v18) : le guichet P01 est libre dès la mission lancée, même sans
## aucun indice noté. Le formulaire signale les erreurs sans donner la solution.
func test_p01_ouvert_sans_indice_une_fois_la_mission_lancee() -> void:
	Jeu.etat.definir_drapeau("M01_lancee")
	assert_eq(Jeu.etat.indices.size(), 0)
	assert_true(QueteM01.peut_ouvrir_p01(Jeu.etat), "pas d'exploration obligatoire")
	assert_true(Jeu.interagir_avec(_interactif("counter_form", "p01")), "le formulaire s'ouvre")
	assert_true(Jeu.en_conversation())
