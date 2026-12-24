extends GutTest
## M03, parties 1 et 2, dans la scène du camp : la zone d'affichage devant l'administration (tableau des
## avis en trois secteurs, table de Pappel, circulaire, registre public, banc d'attente), Pappel qui s'y
## poste avec M03, la circulaire et le registre qui n'apparaissent qu'avec M03, le fondu du banc,
## l'annonce en approchant, la quatrième fiche du tableau des missions, et le passage du colonel von
## Kessel après P03 (caché avant, sans bloquer le joueur, à son poste au rechargement).

const CAMP := "res://scenes/camp/camp_c01.tscn"
const M02_FINIE := ["M01_done", "M02_lancee", "base_open", "entree_base", "parle_boulon_M02", "inspection_proposee",
	"inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02"]
var camp: Node3D
var joueur: JoueurPC
var zone: Node3D


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	camp = load(CAMP).instantiate()
	add_child_autofree(camp)
	joueur = camp.get_node("JoueurPC")
	zone = camp.find_child("camp_notice_zone", true, false)
	await wait_physics_frames(2)


func after_all() -> void:
	Jeu.nouvelle_partie()


func _lancer() -> void:
	for d in M02_FINIE + ["M03_lancee"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.objectif_change.emit(Jeu.objectif())


static func _interactif(n: Node) -> Interactif:
	for c in n.get_children():
		if c is Interactif:
			return c
	return null


## Le joueur debout en pos, regard au lacet et au tangage donnés (degrés) ; rend l'objet visé.
func _viser(pos: Vector3, lacet_deg: float, tangage_deg: float) -> Interactif:
	joueur.global_position = pos
	joueur.velocity = Vector3.ZERO
	joueur._lacet = deg_to_rad(lacet_deg)
	joueur.rotation.y = joueur._lacet
	joueur._tangage = deg_to_rad(tangage_deg)
	joueur.tete.rotation.x = joueur._tangage
	await wait_physics_frames(3)
	joueur.mettre_a_jour_cible()
	return joueur.cible


func test_la_zone_d_affichage_est_en_place() -> void:
	assert_not_null(zone)
	assert_not_null(zone.get_node("PanneauAvis/Modele"))
	var attendus := [["notice_workshop", "CL_NOTICE_WORKSHOP", "ATELIER"], ["notice_kitchen", "CL_NOTICE_KITCHEN", "CUISINE"],
		["notice_admin", "CL_NOTICE_ADMIN", "ADMINISTRATION"]]
	var x_avant := -INF
	for i in attendus.size():
		var a: Array = attendus[i]
		var avis := zone.get_node(String(a[0])) as Interactif
		assert_eq([avis.id_action, avis.id_indice], ["examiner", a[1]], String(a[0]))
		assert_eq((zone.get_node("Secteur_%d" % (i + 1)) as Label3D).text, a[2])
		assert_not_null(zone.get_node("Avis_%d/Modele" % (i + 1)), "avis imprimé %d" % (i + 1))
		assert_gt(avis.global_position.x, x_avant, "de gauche à droite : Atelier, Cuisine, Administration")
		x_avant = avis.global_position.x
	assert_not_null(zone.get_node("TablePappel/Modele"))
	assert_true(zone.get_node("circular_HN01") is VisibleSelonEtat)
	var lire := zone.get_node("circular_HN01/Lire") as Interactif
	assert_eq([lire.id_entite, lire.id_action, lire.id_indice], ["circular_HN01", "circulaire", "CL_HN01_circular"])
	var attendre := zone.get_node("bench_wait/Attendre") as Interactif
	assert_eq([attendre.id_entite, attendre.id_action], ["bench_wait", "banc"])
	assert_not_null(zone.get_node(QueteM03.POINT_BANC))
	assert_eq((zone.get_node("zone_tableau_public") as ZoneJeu).id_zone, "tableau_public")
	var poste := zone.get_node("poste_pappel_avis") as PostePnj
	assert_eq(poste.drapeau, "M03_lancee")
	assert_not_null(camp.find_child("BancCour", true, false), "la cour garde un banc")


func test_la_circulaire_n_apparait_qu_avec_m03() -> void:
	var circ := zone.get_node("circular_HN01") as Node3D
	var lire := zone.get_node("circular_HN01/Lire") as Interactif
	assert_false(circ.visible)
	assert_eq(lire.collision_layer, 0, "elle ne se vise pas avant M03")
	_lancer()
	assert_true(circ.visible)
	assert_ne(lire.collision_layer, 0)
	Jeu.nouvelle_partie()
	assert_false(circ.visible, "nouvelle partie : la table est vide")


func test_pappel_va_a_sa_table_avec_m03() -> void:
	var pappel := camp.find_child("npc_pappel", true, false) as Node3D
	var cour := pappel.global_position
	assert_almost_eq(cour, Vector3(3, 0, 8), Vector3.ONE * 0.05, "dans la cour avant M03")
	_lancer()
	var poste := zone.get_node("poste_pappel_avis") as Node3D
	assert_almost_eq(pappel.global_position, poste.global_position, Vector3.ONE * 0.05)
	var devant := -pappel.global_transform.basis.z
	assert_gt(devant.dot(Vector3(0, 0, 1)), 0.9, "tourné vers la cour, derrière sa table")
	var table := (zone.get_node("TablePappel") as Node3D).global_position
	assert_lt(Vector2(table.x - pappel.global_position.x, table.z - pappel.global_position.z).length(), 0.8, "juste derrière la table")


func test_on_vise_les_avis_la_circulaire_et_le_banc() -> void:
	_lancer()
	for a in [[-3.8, "notice_workshop"], [-3.0, "notice_kitchen"], [-2.2, "notice_admin"]]:
		var cible := await _viser(Vector3(float(a[0]), 0, -12.7), 0.0, -8.0)
		assert_not_null(cible, String(a[1]))
		if cible:
			assert_eq(cible.id_entite, a[1])
	var circ := await _viser(Vector3(-0.78, 0, -12.6), 0.0, -50.0)
	assert_not_null(circ, "circulaire")
	if circ:
		assert_eq(circ.id_entite, "circular_HN01")
	var banc := await _viser(Vector3(-3.4, 0, -9.6), 0.0, -40.0)
	assert_not_null(banc, "banc")
	if banc:
		assert_eq(banc.id_entite, "bench_wait")
		assert_eq(Jeu.libelle(banc), "Attendre le créneau public")


func test_le_banc_fondu_et_le_joueur_face_a_pappel() -> void:
	_lancer()
	var attendre := zone.get_node("bench_wait/Attendre") as Interactif
	assert_true(Jeu.interagir_avec(attendre))
	var point := zone.get_node(QueteM03.POINT_BANC) as Node3D
	assert_almost_eq(joueur.global_position, point.global_position, Vector3.ONE * 0.05)
	var table := (zone.get_node("TablePappel") as Node3D).global_position
	var vers := Vector3(table.x - joueur.global_position.x, 0, table.z - joueur.global_position.z).normalized()
	var devant := -joueur.global_transform.basis.z
	assert_gt(Vector3(devant.x, 0, devant.z).normalized().dot(vers), 0.95, "face à la table de Pappel")
	assert_true(QueteM03.circulaire_accessible(Jeu.etat))
	await wait_physics_frames(2)
	assert_true(joueur.is_on_floor() or joueur.global_position.y > -0.2, "debout, pas dans le sol")


func test_en_approchant_on_entend_pappel() -> void:
	_lancer()
	watch_signals(Jeu)
	joueur.global_position = Vector3(-2.0, 0.1, -9.0)
	await wait_physics_frames(3)
	assert_signal_not_emitted(Jeu, "message", "encore hors de la zone")
	joueur.global_position = Vector3(-2.0, 0.1, -12.0)
	await wait_physics_frames(4)
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.ANNONCE_PAPPEL])
	assert_true(Jeu.etat.a_drapeau("circulaire_annoncee"))


func test_quatrieme_fiche_punaisee_sur_le_poteau() -> void:
	var tableau := camp.find_child("TableauMissions", true, false) as TableauMissions
	var carte := tableau.get_node("Carte_4") as Node3D
	for d in M02_FINIE:
		Jeu.etat.definir_drapeau(d)
	Jeu.objectif_change.emit(Jeu.objectif())
	assert_false(carte.visible, "pas de quatrième affaire avant le briefing d'Ada")
	assert_eq((tableau.get_node("Fiche_4") as Label3D).text, "")
	_lancer()
	assert_true(carte.visible)
	assert_eq((tableau.get_node("Fiche_4") as Label3D).text, "Premier renseignement")
	assert_eq((tableau.get_node("Statut_4") as Label3D).text, "EN COURS")
	assert_almost_eq(carte.global_position.x, -19.65, 0.01, "sur le poteau voisin du tableau")


func test_le_registre_sur_la_table_avec_m03() -> void:
	var reg := zone.get_node("public_registry") as Node3D
	assert_true(reg is VisibleSelonEtat)
	assert_not_null(reg.get_node("RegistrePublic/Modele"))
	var consulter := reg.get_node("Consulter") as Interactif
	assert_eq([consulter.id_entite, consulter.id_action, consulter.id_indice], ["public_registry", "registre", "CL_HN01_registry"])
	assert_false(reg.visible)
	assert_eq(consulter.collision_layer, 0, "il ne se vise pas avant M03")
	_lancer()
	assert_true(reg.visible)
	assert_ne(consulter.collision_layer, 0)
	var table := (zone.get_node("TablePappel") as Node3D).global_position
	assert_almost_eq(reg.global_position.y, 0.761, 0.01, "posé sur la table")
	assert_lt(absf(reg.global_position.x - table.x), 0.55)
	assert_lt(absf(reg.global_position.z - table.z), 0.275)


func test_on_vise_le_registre_a_cote_de_la_circulaire() -> void:
	_lancer()
	Jeu.etat.definir_drapeau("circulaire_accessible")
	var cible := await _viser(Vector3(-0.33, 0, -12.6), 0.0, -50.0)
	assert_not_null(cible, "registre")
	if cible:
		assert_eq(cible.id_entite, "public_registry")
		assert_eq(Jeu.libelle(cible), "Consulter le registre public")
	var circ := await _viser(Vector3(-0.78, 0, -12.6), 0.0, -50.0)
	assert_not_null(circ, "la circulaire se vise toujours")
	if circ:
		assert_eq(circ.id_entite, "circular_HN01")


func _passage() -> PassagePnj:
	return zone.get_node("passage_kessel") as PassagePnj


## Fait avancer la scène du passage par pas de 0,1 s.
func _avancer(p: PassagePnj, secondes: float) -> void:
	for i in int(round(secondes * 10.0)):
		p.avancer_temps(0.1)


func test_kessel_cache_avant_p03() -> void:
	var kessel := zone.get_node("npc_kessel") as StaticBody3D
	_lancer()
	Jeu.etat.definir_drapeau("circulaire_accessible")
	Jeu.objectif_change.emit(Jeu.objectif())
	_avancer(_passage(), 3.0)
	assert_false(kessel.visible)
	assert_eq(kessel.collision_layer, 0, "il ne bloque pas le passage devant l'administration")
	assert_eq((kessel.get_node("Parler") as Interactif).collision_layer, 0)


func test_kessel_passe_se_vante_puis_se_poste() -> void:
	var kessel := zone.get_node("npc_kessel") as StaticBody3D
	var p := _passage()
	_lancer()
	Jeu.etat.definir_drapeau("circulaire_annoncee")
	joueur.global_position = Vector3(-0.6, 0.1, -12.2)
	await wait_physics_frames(2)
	watch_signals(Jeu)
	Jeu.etat.definir_drapeau("HN01")
	Jeu.objectif_change.emit(Jeu.objectif())
	_avancer(p, 0.1)
	assert_true(kessel.visible, "il sort de l'administration")
	assert_true(Jeu.etat.a_drapeau("kessel_passe"))
	assert_almost_eq(kessel.position.z, -15.3, 0.2)
	assert_eq((kessel.get_node("Parler") as Interactif).collision_layer, 0, "on ne lui parle pas pendant qu'il marche")
	_avancer(p, 5.0)
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.KESSEL_PASSE])
	assert_almost_eq(Vector2(kessel.position.x, kessel.position.z), Vector2(0.9, -12.9), Vector2.ONE * 0.05, "arrêté près de la table de Pappel")
	_avancer(p, 4.0)
	assert_signal_emitted_with_parameters(Jeu, "message", [QueteM03.PAPPEL_REPOND])
	assert_false(Jeu.en_conversation(), "le joueur garde la main")
	_avancer(p, 8.0)
	assert_eq(p.phase, PassagePnj.Phase.POSTE)
	assert_almost_eq(kessel.global_position, Vector3(2.6, 0, -15.3), Vector3.ONE * 0.05)
	var devant := -kessel.global_transform.basis.z
	assert_gt(devant.dot(Vector3(0, 0, 1)), 0.95, "tourné vers la cour, devant l'administration")
	assert_ne((kessel.get_node("Parler") as Interactif).collision_layer, 0, "on peut lui parler à son poste")
	assert_ne(kessel.collision_layer, 0)
	assert_signal_emit_count(Jeu, "message", 2, "deux répliques, une seule fois")


func test_kessel_attend_la_fin_de_la_conversation() -> void:
	var kessel := zone.get_node("npc_kessel") as Node3D
	var p := _passage()
	_lancer()
	Jeu.etat.definir_drapeau("circulaire_accessible")
	Jeu.etat.definir_drapeau("HN01")
	assert_true(Jeu.parler("npc_pappel"))
	Jeu.objectif_change.emit(Jeu.objectif())
	_avancer(p, 2.0)
	assert_false(kessel.visible, "pas pendant la conversation")
	Jeu.conversation_interrompre()
	_avancer(p, 0.1)
	assert_true(kessel.visible)


func test_trop_loin_on_n_entend_pas_kessel() -> void:
	var p := _passage()
	_lancer()
	joueur.global_position = Vector3(0, 0.1, 22)
	await wait_physics_frames(2)
	watch_signals(Jeu)
	Jeu.etat.definir_drapeau("HN01")
	Jeu.objectif_change.emit(Jeu.objectif())
	_avancer(p, 16.0)
	assert_eq(p.phase, PassagePnj.Phase.POSTE, "la scène se joue quand même")
	assert_signal_not_emitted(Jeu, "message")


func test_kessel_deja_passe_au_rechargement() -> void:
	var kessel := zone.get_node("npc_kessel") as Node3D
	for d in M02_FINIE + ["M03_lancee", "circulaire_accessible", "HN01", "kessel_passe"]:
		Jeu.etat.definir_drapeau(d)
	Jeu.etat_remplace.emit()
	assert_true(kessel.visible)
	assert_almost_eq(kessel.global_position, Vector3(2.6, 0, -15.3), Vector3.ONE * 0.05, "directement à son poste")
	assert_eq(_passage().phase, PassagePnj.Phase.POSTE)
	Jeu.nouvelle_partie()
	assert_false(kessel.visible, "nouvelle partie : il est rentré")
