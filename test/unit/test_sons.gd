extends GutTest
## Le son (V0.5, partie 1) : catalogue des fichiers fabriqués par tools/sons/creer_sons.py, règles de
## choix (lieu, sol, objet), cadence des pas, réglages de volume, et le directeur du son dans le camp :
## ambiance selon le lieu, pas du joueur, objets, conversations, indices, fins, passages.

const CAMP := "res://scenes/camp/camp_c01.tscn"
var camp: Node3D
var joueur: JoueurPC
var son: DirecteurSon


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	Jeu.reglages = Reglages.new()
	camp = load(CAMP).instantiate()
	add_child_autofree(camp)
	joueur = camp.get_node("JoueurPC")
	son = camp.get_node("DirecteurSon")
	await wait_physics_frames(3)


func after_each() -> void:
	for a in ControlesJeu.TOUTES:
		Input.action_release(a)


func after_all() -> void:
	Jeu.reglages = Reglages.new()
	Jeu.nouvelle_partie()


func _poser_joueur(p: Vector3) -> void:
	joueur.global_position = p
	joueur.velocity = Vector3.ZERO
	await wait_physics_frames(3)


func _interactif(id: String) -> Interactif:
	for o in camp.find_children("*", "Interactif", true, false):
		if (o as Interactif).id_entite == id:
			return o
	return null


# --- Catalogue et règles -------------------------------------------------------------------------

func test_tous_les_sons_existent_et_se_chargent() -> void:
	var ids := BanqueSons.tous()
	assert_eq(ids.size(), 3 + 2 + BanqueSons.INTERFACE.size() + BanqueSons.OBJETS.size() + 12)
	for id in ids:
		var f := BanqueSons.flux(id)
		assert_not_null(f, id)
		assert_true(f is AudioStreamOggVorbis, id + " en Vorbis")
	assert_null(BanqueSons.flux("son_qui_n_existe_pas"))


func test_les_ambiances_bouclent_et_les_bruits_non() -> void:
	for id in BanqueSons.AMBIANCE_DU_LIEU.values() + BanqueSons.SOURCES:
		var f := BanqueSons.flux(id) as AudioStreamOggVorbis
		assert_true(f.loop, String(id) + " boucle")
		assert_gt(f.get_length(), 20.0, String(id) + " : boucle assez longue pour ne pas se remarquer")
	for id in BanqueSons.INTERFACE + BanqueSons.OBJETS + [BanqueSons.pas("bois", 0)]:
		var f := BanqueSons.flux(id) as AudioStreamOggVorbis
		assert_false(f.loop, String(id) + " ne boucle pas")
		assert_lt(f.get_length(), 7.0, String(id) + " reste court")


func test_lieu_sol_et_pas() -> void:
	assert_eq(BanqueSons.lieu(true, true), "base")
	assert_eq(BanqueSons.lieu(true, false), "base")
	assert_eq(BanqueSons.lieu(false, true), "dedans")
	assert_eq(BanqueSons.lieu(false, false), "dehors")
	assert_eq(BanqueSons.sol("dehors"), "gravier")
	assert_eq(BanqueSons.sol("dedans"), "bois")
	assert_eq(BanqueSons.sol("base"), "bois")
	assert_eq(BanqueSons.pas("bois", 0), "pas_bois_1")
	assert_eq(BanqueSons.pas("gravier", 7), "pas_gravier_2")
	assert_eq(BanqueSons.pas("gravier", -1), "pas_gravier_6")


func test_bruit_des_objets() -> void:
	assert_eq(BanqueSons.son_objet("bed_6_2", "ranger", ""), "lit_grince", "le lit qui grince")
	assert_eq(BanqueSons.son_objet("locker_K12", "examiner", "CL_LOCKER"), "casier")
	assert_eq(BanqueSons.son_objet("porte_b3", "porte_fermee", ""), "porte_fermee")
	assert_eq(BanqueSons.son_objet("gate_main", "porte_fermee", ""), "porte_fermee")
	assert_eq(BanqueSons.son_objet("avis_x", "examiner", "CL_NOTICE_ADMIN"), "papier")
	assert_eq(BanqueSons.son_objet("photo_canteen", "examiner", "CL_PHOTO"), "", "une photo, on la regarde")
	assert_eq(BanqueSons.son_objet("npc_kranz", "parler", ""), "")
	# Chaque entité du catalogue existe dans le camp, chaque son du catalogue existe.
	for id in BanqueSons.SON_ENTITE:
		assert_not_null(_interactif(id), "entité " + id)
	for table in [BanqueSons.SON_ENTITE, BanqueSons.SON_ACTION, BanqueSons.SON_INDICE, BanqueSons.JINGLE]:
		for cle in table:
			assert_true(BanqueSons.existe(table[cle]), "%s -> %s" % [cle, table[cle]])


func test_cadence_des_pas() -> void:
	var f := Foulee.new(1.1)
	assert_false(f.avancer(Vector3.ZERO, true), "première position : rien")
	var pas := 0
	for i in range(1, 101):
		if f.avancer(Vector3(i * 0.1, 0, 0), true):
			pas += 1
	assert_eq(pas, 9, "10 m : un premier pas après 0,44 m, puis un tous les 1,1 m")
	assert_false(f.avancer(Vector3(20, 0, 0), true), "10 m d'un coup : un passage, pas un pas")
	var en_l_air := 0
	for i in range(1, 31):
		if f.avancer(Vector3(20 + i * 0.1, 0, 0), false):
			en_l_air += 1
	assert_eq(en_l_air, 0, "en l'air : aucun pas")
	var vertical := 0
	for i in range(1, 31):
		if f.avancer(Vector3(23, -i * 0.1, 0), true):
			vertical += 1
	assert_eq(vertical, 0, "seule la distance au sol compte")


func test_reglages_du_son() -> void:
	var r := Reglages.new()
	assert_eq(r.valeurs.volume_ambiance, 70)
	assert_eq(r.valeurs.volume_effets, 80)
	assert_true(r.valeurs.son_notifications)
	assert_eq(r.texte("volume"), "Volume général : 80 %")
	assert_eq(r.texte("volume_ambiance"), "Ambiance : 70 %")
	assert_eq(r.texte("son_notifications"), "Son des indices notés : oui")
	assert_almost_eq(Reglages.decibels(100), 0.0, 0.001)
	assert_lt(Reglages.decibels(0), -70.0, "0 % : silence")
	r.definir("volume_ambiance", 50)
	r.definir("volume_effets", 20)
	r.appliquer_systeme()
	var amb := AudioServer.get_bus_index(BanqueSons.BUS_AMBIANCE)
	var eff := AudioServer.get_bus_index(BanqueSons.BUS_EFFETS)
	assert_gt(amb, 0, "bus Ambiance (default_bus_layout.tres)")
	assert_gt(eff, 0, "bus Effets")
	assert_almost_eq(AudioServer.get_bus_volume_db(amb), linear_to_db(0.5), 0.01)
	assert_almost_eq(AudioServer.get_bus_volume_db(eff), linear_to_db(0.2), 0.01)
	Reglages.new().appliquer_systeme()
	var chemin := "user://test_options_son.cfg"
	r.sauver(chemin)
	var relu := Reglages.charger(chemin)
	assert_eq(relu.valeurs.volume_ambiance, 50, "préférences gardées")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	for vr in [false, true]:
		var ids := MenuListe.sous_menu("options_son", Reglages.new(), vr).entrees.map(func(e: Dictionary) -> String: return e.id)
		for cle in ["volume", "volume_ambiance", "volume_effets", "son_notifications"]:
			assert_has(ids, "reglage:" + cle, "%s (VR : %s)" % [cle, vr])


func test_les_repliques_qui_demandent_un_son() -> void:
	var avec := 0
	for id in Jeu.dialogues.dialogues:
		if String(id).begins_with("_"):
			continue
		for l in Jeu.dialogues.dialogues[id].lignes.values():
			if l.has("son"):
				avec += 1
				assert_true(BanqueSons.existe(String(l.son)), "%s : son %s" % [id, l.son])
	assert_eq(avec, 8)
	Jeu.dialogues.demarrer("m03_point", Jeu.etat)
	assert_eq(Jeu.dialogues.ligne().get("son"), "punaise", "la ligne affichée porte son bruit")
	Jeu.conversation_interrompre()
	Jeu.dialogues.demarrer("ada_m03_preuve", Jeu.etat)
	assert_false(Jeu.dialogues.ligne().has("son"))
	Jeu.conversation_interrompre()


func test_refus_des_formulaires() -> void:
	assert_eq(FormulaireP03.new().ligne().get("son", ""), "", "rien avant de commencer")
	var p01 := FormulaireP01.new()
	p01.demarrer()
	for i in 3:
		p01.choisir(0)
		if p01.ligne().has("son"):
			break
	assert_eq(p01.ligne().get("son", ""), "refus", "P01 refusé : coups de tampon")


# --- Dans le camp ---------------------------------------------------------------------------------

func test_le_niveau_a_son_directeur_et_ses_sources() -> void:
	assert_not_null(son)
	for nom in ["SonDrapeau", "SonAtelier"]:
		var s := camp.find_child(nom, true, false) as AudioStreamPlayer3D
		assert_not_null(s, nom)
		assert_true(s.autoplay, nom + " joue tout seul")
		assert_eq(s.bus, BanqueSons.BUS_AMBIANCE)
		assert_true((s.stream as AudioStreamOggVorbis).loop, nom + " boucle")
	for id in ["npc_kranz", "npc_enzo", "npc_storekeeper", "npc_pappel", "npc_olek", "npc_ada", "npc_boulon", "npc_kessel"]:
		var pnj := camp.find_child(id, true, false)
		assert_true(pnj.get_node_or_null("Pas") is PasPnj, id + " a des pas")
	assert_not_null(camp.find_child("cabinet_pivot", true, false).get_node_or_null("Son"), "le meuble gronde")
	assert_not_null(camp.find_child("cadran_1", true, false), "cadrans présents")


func test_ambiance_selon_le_lieu() -> void:
	assert_eq(son.lieu, "dehors", "départ dans la cour")
	assert_almost_eq(son.gain_ambiance("dehors"), 1.0, 0.01)
	assert_almost_eq(son.gain_ambiance("dedans"), 0.0, 0.01)
	await _poser_joueur(Vector3(-16, 0.1, 2))
	assert_eq(son.lieu_actuel(), "dedans", "baraquement 6 : sous un toit")
	await _poser_joueur((camp.find_child("safe_spawn_base", true, false) as Node3D).global_position)
	assert_eq(son.lieu_actuel(), "base", "la Taupinière")
	son.changer_de_lieu("base", true)
	assert_almost_eq(son.gain_ambiance("base"), 1.0, 0.01)
	assert_almost_eq(son.gain_ambiance("dehors"), 0.0, 0.01)
	await _poser_joueur(Vector3(0, 0.1, 12))
	assert_eq(son.lieu_actuel(), "dehors")
	son.changer_de_lieu("dehors")
	await wait_seconds(DirecteurSon.FONDU + 0.3)
	assert_almost_eq(son.gain_ambiance("dehors"), 1.0, 0.02, "fondu enchaîné fini")
	assert_almost_eq(son.gain_ambiance("base"), 0.0, 0.02)


func test_pas_du_joueur() -> void:
	son.historique.clear()
	Input.action_press(ControlesJeu.AVANCER)
	await wait_physics_frames(90)
	Input.action_release(ControlesJeu.AVANCER)
	var pas := son.historique.filter(func(s: String) -> bool: return s.begins_with("pas_gravier_"))
	assert_gt(pas.size(), 2, "dehors, des pas sur le gravier : %s" % [son.historique])
	son.historique.clear()
	await wait_physics_frames(30)
	assert_eq(son.historique.size(), 0, "immobile : silence")


func test_objets_indices_et_reglage_des_notifications() -> void:
	son.historique.clear()
	Jeu.interagir_avec(_interactif("locker_K12"))
	assert_has(son.historique, "casier")
	assert_has(son.historique, "indice", "indice noté : petit son")
	son.historique.clear()
	Jeu.reglages.definir("son_notifications", false)
	Jeu.interagir_avec(_interactif("registry_equipment"))
	assert_has(son.historique, "papier")
	assert_does_not_have(son.historique, "indice", "son des indices coupé au menu Options")
	son.historique.clear()
	Jeu.reglages.definir("son_notifications", true)
	Jeu.interagir_avec(_interactif("bed_6_2"))
	assert_has(son.historique, "lit_grince")
	son.historique.clear()
	Jeu.indice_note.emit(QueteM03.PREUVE)
	assert_eq(son.historique, ["preuve"] as Array[String])


func test_pas_de_bruit_d_objet_pendant_une_conversation() -> void:
	watch_signals(Jeu)
	Jeu.parler("npc_kranz")
	assert_true(Jeu.en_conversation())
	Jeu.interagir_avec(_interactif("locker_K12"))
	assert_signal_not_emitted(Jeu, "interaction")
	Jeu.conversation_interrompre()
	Jeu.interagir_avec(_interactif("locker_K12"))
	assert_signal_emitted(Jeu, "interaction")


func test_conversation() -> void:
	son.historique.clear()
	assert_true(Jeu.parler("npc_kranz"))
	assert_eq(son.historique.back(), "ui_suite", "première réplique")
	while Jeu.en_conversation() and Jeu.ligne_courante().get("choix", []).is_empty():
		Jeu.conversation_avancer()
	assert_true(Jeu.en_conversation(), "l'accueil de Kranz propose des réponses")
	son.historique.clear()
	Jeu.conversation_deplacer(1)
	assert_eq(son.historique, ["ui_survol"] as Array[String], "autre réponse surlignée")
	Jeu.conversation_valider()
	assert_has(son.historique, "ui_valider", "réponse choisie")
	Jeu.conversation_interrompre()
	son.historique.clear()
	Jeu.interlocuteur = "npc_ada"
	Jeu.dialogues.demarrer("m03_point", Jeu.etat)
	assert_has(son.historique, "punaise", "la réplique demande son bruit")
	Jeu.conversation_interrompre()


func test_passages_objets_tenus_et_fins() -> void:
	son.historique.clear()
	Jeu.passage_demande.emit(QueteM03.POINT_BANC)
	Jeu.passage_demande.emit(QueteM02.POINT_SERVICE_BASE)
	assert_eq(son.historique, ["banc", "passage_service"] as Array[String])
	son.historique.clear()
	Jeu.en_main = "cup"
	Jeu.en_main_change.emit("cup")
	Jeu.en_main = ""
	Jeu.en_main_change.emit("")
	Jeu.en_main_change.emit("")
	assert_eq(son.historique, ["prendre", "poser"] as Array[String], "poser seulement si on tenait quelque chose")
	son.historique.clear()
	Jeu.fin_annoncee.emit("M01")
	Jeu.fin_annoncee.emit("C01")
	assert_eq(son.historique, ["mission", "chapitre"] as Array[String])


func test_fins_annoncees_par_le_jeu() -> void:
	watch_signals(Jeu)
	for d in ["M01_done", "M02_done", "HN01", "HN01_classee", "M03_done", "C01_done"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.interlocuteur = "npc_boulon"
	Jeu.dialogues.demarrer("c01_fin", Jeu.etat)
	while Jeu.dialogues.en_cours():
		Jeu.conversation_avancer()
	assert_signal_emitted_with_parameters(Jeu, "fin_annoncee", ["C01"])
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.FIN_CHAPITRE])


func test_pas_des_personnages() -> void:
	var pappel := camp.find_child("npc_pappel", true, false) as Node3D
	var pas := pappel.get_node("Pas") as PasPnj
	var voix := pas.get_node("Voix") as AudioStreamPlayer3D
	assert_null(voix.stream, "immobile : aucun pas")
	var depart := pappel.global_position
	for i in 40:
		pappel.global_position = depart + Vector3(0, 0, -i * 0.05)
		await wait_physics_frames(1)
	assert_not_null(voix.stream, "il marche : on l'entend")
	assert_true(String(voix.stream.resource_path).contains("pas_gravier_"), "dehors : gravier")
	pappel.global_position = depart
