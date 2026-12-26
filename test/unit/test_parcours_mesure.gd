extends GutTest
## Parcours de mesure (doc 05, recette T29 à T32) : programme minuté et reproductible, tracés
## praticables dans le décor (ni mur ni obstacle traversé), passages pris par le code du jeu, pause
## exclue, résumé (p50/p95/p99, images longues, pics), rapport et fichiers.

const CAMP := "res://scenes/camp/camp_c01.tscn"
## Corps du joueur pour vérifier un tracé : un peu plus mince que le vrai (rayon 0,3 m).
const RAYON := 0.25
const HAUTEUR := 1.6


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	Jeu.reglages = Reglages.new()


func after_each() -> void:
	ModeJeu.force = ""
	get_tree().paused = false


func after_all() -> void:
	Jeu.nouvelle_partie()


func _etat_de_mesure() -> void:
	for d in ParcoursMesure.DRAPEAUX:
		Jeu.etat.definir_drapeau(d)
	for i in ParcoursMesure.INDICES:
		Jeu.etat.ajouter_indice(i)


func _camp(vr := false) -> Node3D:
	_etat_de_mesure()
	if vr:
		ModeJeu.force = ModeJeu.VR
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(3)
	return camp


func _coureur(camp: Node3D, id: String, duree: float) -> CoureurParcours:
	var c := CoureurParcours.new()
	c.manuel = true
	add_child_autofree(c)
	c.preparer(camp, id, duree)
	c.lancer()
	return c


# --- Arguments et programme ---------------------------------------------------------------------

func test_arguments() -> void:
	assert_eq(ParcoursMesure.demandes(PackedStringArray(["--pc"])), PackedStringArray())
	assert_eq(ParcoursMesure.demandes(PackedStringArray(["--parcours"])), PackedStringArray(["cour", "base", "passage"]))
	assert_eq(ParcoursMesure.demandes(PackedStringArray(["--parcours=base,cour"])), PackedStringArray(["base", "cour"]))
	assert_eq(ParcoursMesure.demandes(PackedStringArray(["--parcours=base,lune"])), PackedStringArray(["base"]), "parcours inconnu ignoré")
	assert_eq(ParcoursMesure.demandes(PackedStringArray(["--parcours", "--parcours=cour"])), PackedStringArray(["cour"]), "mesurer_pc --parcours=cour")
	assert_eq(ParcoursMesure.duree_demandee(PackedStringArray()), 300.0, "5 minutes par défaut (doc 05)")
	assert_eq(ParcoursMesure.duree_demandee(PackedStringArray(["--duree=60"])), 60.0)
	assert_eq(ParcoursMesure.frequence_demandee(PackedStringArray(["--hz=72"])), 72.0)
	assert_eq(ParcoursMesure.frequence_demandee(PackedStringArray()), 0.0)


## v41 : mesurer_vr.bat passe « --vr » ; sans casque détecté, rien n'est mesuré (le 26/12, une mesure
## VR avait tourné 17 minutes en mode PC) : avertissement, note pour le diagnostic, sortie.
func test_mesure_vr_sans_casque() -> void:
	assert_true(Diagnostic.mesure_vr_impossible(PackedStringArray(["--vr", "--parcours"]), false), "--vr sans casque : rien n'est mesuré")
	assert_false(Diagnostic.mesure_vr_impossible(PackedStringArray(["--vr", "--parcours"]), true), "--vr dans le casque : la mesure a lieu")
	assert_false(Diagnostic.mesure_vr_impossible(PackedStringArray(["--pc", "--parcours"]), false), "mesure PC : pas concernée")
	assert_false(Diagnostic.mesure_vr_impossible(PackedStringArray(["--parcours"]), false), "ancien mesurer_vr.bat : comme avant")
	var chemin: String = await Diagnostic._renoncer_sans_casque(0.1, false)
	assert_true(chemin.begins_with(Diagnostic.DOSSIER + "/vr_non_detecte_"), "note à part, hors des dossiers parcours_<date>")
	assert_true(FileAccess.file_exists(chemin), "note écrite")
	var note := FileAccess.get_file_as_string(chemin)
	assert_string_contains(note, "casque non détecté (mode PC, runtime aucun)")
	assert_string_contains(note, "Lancer Quest Link")
	assert_string_contains(note, "Runtime OpenXR")
	await wait_process_frames(2)
	assert_null(Diagnostic.get_node_or_null("AvisSansCasque"), "avertissement retiré après l'attente")
	DirAccess.remove_absolute(chemin)


func test_programme_minute_et_reproductible() -> void:
	for id in ParcoursMesure.ORDRE:
		var p := ParcoursMesure.programme(id)
		var q := ParcoursMesure.programme(id)
		var evts: Array = p.evenements
		assert_eq(evts.size(), q.evenements.size(), id + " : même programme à chaque mesure")
		assert_between(float(p.duree_boucle), 30.0, ParcoursMesure.DUREE, id + " : au moins une boucle complète en 5 minutes")
		var avant: Dictionary = evts[0]
		for i in range(1, evts.size()):
			var e: Dictionary = evts[i]
			assert_eq(e.t, q.evenements[i].t)
			assert_eq(e.pos, q.evenements[i].pos)
			assert_gt(e.t, avant.t, "%s : événement %d après le précédent" % [id, i])
			if e.type == "poser" and e.saut:
				var d := Vector2(e.pos.x - avant.pos.x, e.pos.z - avant.pos.z).length()
				assert_lt(d, ParcoursMesure.PAS_SAUT + 0.01, "%s : saut %d de %.2f m" % [id, i, d])
			avant = e
		var depart: Vector3 = evts[0].pos
		assert_almost_eq(avant.pos.distance_to(depart), 0.0, 0.01, id + " : la boucle revient à son départ")
	var noms := []
	for e: Dictionary in ParcoursMesure.programme("passage").evenements:
		if e.type == "action":
			noms.append(e.nom)
	assert_eq(noms, ["sortie", "trappe", "point_sur", "menu"], "le passage prend les passages du jeu et recharge")
	for e: Dictionary in ParcoursMesure.programme("base").evenements:
		assert_lt(e.pos.y, -3.0, "la base reste sous terre")
	for e: Dictionary in ParcoursMesure.programme("cour").evenements:
		assert_eq(e.pos.y, 0.0, "la cour reste en surface")


func test_lacet_vers() -> void:
	assert_almost_eq(ParcoursMesure.lacet_vers(Vector3(0, 0, -1)), 0.0, 0.01, "vers -Z")
	assert_almost_eq(ParcoursMesure.lacet_vers(Vector3(-1, 0, 0)), 90.0, 0.01, "vers -X")
	assert_almost_eq(absf(ParcoursMesure.lacet_vers(Vector3(0, 0, 1))), 180.0, 0.01, "vers +Z")
	assert_almost_eq(ParcoursMesure.lacet_vers(Vector3(1, 0, 0)), -90.0, 0.01, "vers +X")


# --- Tracés dans le décor -----------------------------------------------------------------------

## Chaque point a un sol, le corps y tient, et rien ne coupe le trajet depuis le point précédent
## (sauf à travers un passage du jeu). Les échecs disent où, pour corriger les données.
func test_traces_praticables() -> void:
	var camp := await _camp()
	var espace := camp.get_world_3d().direct_space_state
	var joueur: CollisionObject3D = camp.joueur
	var coureur := CoureurParcours.new()
	coureur.scene = camp
	add_child_autofree(coureur)
	var forme := CapsuleShape3D.new()
	forme.radius = RAYON
	forme.height = HAUTEUR
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collide_with_areas = false
	q.exclude = [joueur.get_rid()]
	var echecs := PackedStringArray()
	for id in ParcoursMesure.ORDRE:
		var precedent := Vector3.INF
		for e: Dictionary in ParcoursMesure.programme(id).evenements:
			var sol := coureur.sol_sous(e.pos, joueur)
			if absf(sol.y - e.pos.y) > 0.6:
				echecs.append("%s t=%.2f : pas de sol sous %s (trouvé %.2f)" % [id, e.t, e.pos, sol.y])
				continue
			q.transform = Transform3D(Basis(), sol + Vector3.UP * (0.1 + HAUTEUR / 2.0))
			for h in espace.intersect_shape(q, 4):
				echecs.append("%s t=%.2f : corps dans %s en %s" % [id, e.t, h.collider.get_path(), e.pos])
			if e.type == "action":
				precedent = sol
				continue
			if precedent != Vector3.INF and precedent.distance_to(sol) > 0.01:
				var de := precedent
				var vers := sol
				var cote := Vector3(vers.z - de.z, 0, de.x - vers.x).normalized() * RAYON
				for decalage in [Vector3(0, 0.45, 0), Vector3(0, 1.0, 0) + cote, Vector3(0, 1.0, 0) - cote, Vector3(0, 1.5, 0)]:
					var r := PhysicsRayQueryParameters3D.create(de + decalage, vers + decalage)
					r.collide_with_areas = false
					r.exclude = [joueur.get_rid()]
					var hit := espace.intersect_ray(r)
					if not hit.is_empty():
						echecs.append("%s t=%.2f : trajet %s -> %s coupé par %s en %s" % [id, e.t, de, vers, hit.collider.get_path(), hit.position])
						break
			precedent = sol
	assert_eq(echecs.size(), 0, "\n".join(echecs))


# --- Le coureur ----------------------------------------------------------------------------------

func test_le_coureur_suit_le_programme_et_prend_les_passages() -> void:
	var camp := await _camp()
	var joueur: Node3D = camp.joueur
	var prog := ParcoursMesure.programme("passage")
	var c := _coureur(camp, "passage", prog.duree_boucle + 0.5)
	var recharges := [0]
	c.recharger = func() -> void: recharges[0] += 1
	# Où le jeu lui-même pose le joueur à chaque passage (avant que le coureur ne le recale).
	var poses_du_jeu: Array[Vector3] = []
	var noter := func(_point: String) -> void: poses_du_jeu.append(joueur.global_position)
	Jeu.passage_demande.connect(noter)
	watch_signals(Jeu)
	watch_signals(c)
	assert_false(joueur.is_physics_processing(), "pendant le parcours, le joueur ne répond plus aux commandes")
	var depart: Dictionary = prog.evenements[0]
	assert_almost_eq(Vector2(joueur.global_position.x, joueur.global_position.z), Vector2(depart.pos.x, depart.pos.z), Vector2(0.01, 0.01))
	assert_almost_eq(rad_to_deg(joueur.rotation.y), 90.0, 0.01, "regard vers l'ouest, dans la chambrée")
	c.avancer(ParcoursMesure.DUREE_SAUT + 0.01)
	var premier: Dictionary = prog.evenements[1]
	assert_almost_eq(joueur.global_position.x, premier.pos.x, 0.01, "premier saut à l'heure")
	assert_almost_eq(joueur.global_position.z, premier.pos.z, 0.01)
	var vus := {}
	while c.en_cours:
		c.avancer(0.25)
		for e: Dictionary in prog.evenements:
			if e.type == "action" and absf(c.temps - e.t) < 0.13 and not vus.has(e.nom):
				vus[e.nom] = true
				assert_almost_eq(joueur.global_position.distance_to(c.sol_sous(e.pos, joueur)), 0.0, 0.05, "arrivée de « %s »" % e.nom)
	Jeu.passage_demande.disconnect(noter)
	assert_eq(vus.keys().size(), 4, "les quatre passages pris")
	assert_eq(poses_du_jeu.size(), 2, "sortie et trappe passent par Jeu.passage_demande")
	if poses_du_jeu.size() == 2:
		var sortie := camp.find_child(QueteM02.POINT_SERVICE_SURFACE, true, false) as Node3D
		var trappe := camp.find_child(QueteM02.POINT_SERVICE_BASE, true, false) as Node3D
		assert_almost_eq(poses_du_jeu[0].distance_to(sortie.global_position), 0.0, 0.05, "le jeu pose le joueur au repère de la sortie")
		assert_almost_eq(poses_du_jeu[1].distance_to(trappe.global_position), 0.0, 0.05, "et à celui de la trappe")
		assert_almost_eq(Vector2(sortie.global_position.x, sortie.global_position.z).distance_to(Vector2(-15.95, 7.26)), 0.0, 0.05, "même arrivée que le programme")
		assert_almost_eq(Vector2(trappe.global_position.x, trappe.global_position.z).distance_to(Vector2(-17.1, 7.9)), 0.0, 0.05)
	assert_signal_emitted_with_parameters(Jeu, "passage_demande", [QueteM02.POINT_SERVICE_SURFACE], 0)
	assert_signal_emitted_with_parameters(Jeu, "passage_demande", [QueteM02.POINT_SERVICE_BASE], 1)
	assert_eq(recharges[0], 1, "menu puis reprise : une fois par boucle")
	assert_signal_emit_count(c, "passage", 4)
	assert_signal_emitted(c, "termine")
	assert_true(joueur.is_physics_processing(), "fin du parcours : le joueur reprend la main")


func test_en_vr_les_sauts_font_le_fondu_de_la_teleportation() -> void:
	var camp := await _camp(true)
	var vr := camp.joueur as JoueurVR
	var c := _coureur(camp, "cour", 60.0)
	watch_signals(vr)
	# Huit crans de regard (sans saut), puis le premier saut.
	c.avancer(8 * ParcoursMesure.DUREE_CRAN + 0.05)
	assert_signal_emit_count(vr, "teleporte", 0, "tourner sur place n'est pas un saut")
	c.avancer(ParcoursMesure.DUREE_SAUT)
	assert_signal_emit_count(vr, "teleporte", 1, "un saut = une téléportation du jeu")
	assert_gt(camp.voile.opacite, 0.5, "avec son bref fondu")
	c.arreter()


func test_l_horloge_s_arrete_pendant_une_pause() -> void:
	var camp := await _camp()
	var c := CoureurParcours.new()
	add_child_autofree(c)
	c.preparer(camp, "cour", 60.0)
	c.lancer()
	await wait_process_frames(5)
	assert_gt(c.temps, 0.0, "l'horloge avance")
	get_tree().paused = true
	var t := c.temps
	await wait_process_frames(5)
	assert_eq(c.temps, t, "casque retiré ou menu : le parcours attend")
	get_tree().paused = false
	await wait_process_frames(3)
	assert_gt(c.temps, t)
	c.arreter()


func test_les_images_d_une_pause_ne_comptent_pas() -> void:
	var camp := await _camp()
	var c := CoureurParcours.new()
	add_child_autofree(c)
	c.preparer(camp, "cour", 60.0)
	Diagnostic.coureur = c
	Diagnostic.commencer("Test pause")
	Diagnostic._pauses = 0.0
	await wait_process_frames(3)
	var n := Diagnostic._echantillons.size()
	assert_gt(n, 0)
	get_tree().paused = true
	await wait_process_frames(4)
	assert_eq(Diagnostic._echantillons.size(), n, "pas d'échantillon pendant la pause")
	assert_gt(Diagnostic._pauses, 0.0, "durée de pause comptée pour le rapport")
	get_tree().paused = false
	await wait_process_frames(3)
	assert_gt(Diagnostic._echantillons.size(), n)
	Diagnostic.enregistre = false
	Diagnostic.coureur = null
	Diagnostic._parcours_texte = ""
	c.arreter()


func test_le_rechargement_passe_par_le_code_du_jeu() -> void:
	var camp := await _camp()
	assert_true(camp.has_method("_sur_choix_menu"), "« Sauvegarder et revenir au menu » du menu de pause")
	var menu: Node = load("res://scripts/ui/menu_principal.gd").new()
	assert_true(menu.has_method("_lancer"), "« Continuer » du menu principal")
	menu.free()


# --- Résumé, rapport, fichiers --------------------------------------------------------------------

func _serie() -> Array[PackedFloat32Array]:
	var serie: Array[PackedFloat32Array] = []
	for i in 200:
		var image := 11.0
		if i % 50 == 10:
			image = 25.0
		if i == 120:
			image = 60.0
		serie.append(PackedFloat32Array([i * 0.011, image, 3.0, 0.4, 2.0, -1.0, 800.0, 900000.0, 2100.0, 812.0]))
	return serie


func test_resume_d_un_parcours() -> void:
	var r := ParcoursMesure.resumer(_serie(), 90.0)
	assert_eq(r.images, 200)
	assert_eq(r.image_p50, 11.0)
	assert_eq(r.image_max, 60.0)
	assert_eq(r.longues, 5, "4 images de 25 ms et une de 60 ms au-delà de 16,7 ms (90 Hz)")
	assert_eq(r.pics, 1, "une seule au-delà de 50 ms")
	assert_eq(r.cpu_p95, 5.0, "CPU = logique + rendu CPU")
	assert_eq(r.logique_p95, 3.0)
	assert_eq(r.rendu_cpu_p95, 2.0)
	assert_almost_eq(float(r.physique_p95), 0.4, 0.001, "physique à part, pas dans le CPU par image")
	assert_eq(r.gpu_p95, -1.0, "temps GPU indisponible : jamais inventé")
	assert_eq(r.ram, 812.0)
	assert_eq(r.vram, 2100.0)


func test_cpu_sans_logique_connue_reste_indisponible() -> void:
	var serie: Array[PackedFloat32Array] = []
	for i in 30:
		serie.append(PackedFloat32Array([i * 0.011, 11.0, -1.0, 0.4, 2.0, 6.0, 800.0, 900000.0, 2100.0, 812.0]))
	var r := ParcoursMesure.resumer(serie, 90.0)
	assert_eq(r.cpu_p95, -1.0, "logique inconnue : pas de CPU par image inventé")
	assert_eq(r.logique_p95, -1.0)
	assert_eq(r.rendu_cpu_p95, 2.0, "le rendu CPU seul reste donné")


func test_passages_et_chargements_regroupes() -> void:
	var serie := _serie()
	var p := ParcoursMesure.passages(serie, [{"indice": 115, "nom": "sortie"}, {"indice": 10, "nom": "sortie"}, {"indice": 180, "nom": "trappe"}])
	assert_eq(p.sortie.n, 2)
	assert_eq(p.sortie.pire, 60.0, "pire image dans la seconde qui suit")
	assert_eq(p.trappe.pire, 11.0)
	var c := ParcoursMesure.chargements([{"nom": "camp", "duree": 2.0}, {"nom": "camp", "duree": 3.0}, {"nom": "menu principal", "duree": 1.0}])
	assert_eq(c.camp.n, 2)
	assert_almost_eq(float(c.camp.moyenne), 2.5, 0.001)
	assert_eq(c.camp.max, 3.0)


func test_ligne_et_rapport() -> void:
	var infos := {"version": "0.5.0", "commit": "abc1234", "mode": "VR", "runtime": "Oculus 1.0", "hz": 90.0,
		"resolution": "2064x2208", "rendu": "forward_plus", "date": "2026-12-24 18:00:00", "demarrage": 4.2,
		"chargement_camp": -1.0, "gpu": "Carte (Fabricant)", "cpu": "Processeur (16 fils)", "ram_totale": "31,9 Go",
		"os": "Windows 10.0", "godot": "4.7.2", "api": "vulkan 1.3", "fenetre": "casque", "reglages": "MSAA 3D non"}
	var r := ParcoursMesure.resumer(_serie(), 90.0)
	var p := ParcoursMesure.passages(_serie(), [{"indice": 115, "nom": "sortie"}])
	var c := ParcoursMesure.chargements([{"nom": "camp", "duree": 2.5}])
	var champs := ParcoursMesure.ligne(infos, "Cour", r, 12.0, p, c).split(";")
	var entete := ParcoursMesure.ENTETE.split(";")
	assert_eq(champs.size(), entete.size(), "autant de colonnes que l'en-tête")
	assert_eq(champs[entete.find("GPU_p95_ms")], "indisponible")
	assert_eq(champs[entete.find("Reprojection")], "indisponible", "seul le runtime la connaît")
	assert_eq(champs[entete.find("Image_p99_ms")], "25.00")
	assert_eq(champs[entete.find("CPU_logique_p95_ms")], "3.00")
	assert_eq(champs[entete.find("CPU_rendu_p95_ms")], "2.00")
	assert_eq(champs[entete.find("Passages")], "sortie de service 1 fois (pire image 60,0 ms)")
	var texte := ParcoursMesure.rapport(infos, [{"nom": "Cour", "resume": r, "pauses": 12.0, "passages": p, "chargements": c}])
	assert_string_contains(texte, "Parcours Cour : 2 s, 200 images, 12 s de pause exclues")
	assert_string_contains(texte, "p50 11,0 ms, p95 11,0 ms, p99 25,0 ms, pire 60,0 ms")
	assert_string_contains(texte, "GPU : p50 indisponible")
	assert_string_contains(texte, "CPU par image (logique + rendu, sans l'attente de l'écran) : p50 5,0 ms, p95 5,0 ms")
	assert_string_contains(texte, "dont logique p95 3,0 ms, rendu p95 2,0 ms ; physique à part (pire valeur de chaque seconde) p95 0,4 ms")
	assert_string_contains(texte, "Chargement du camp depuis le menu : non mesuré")
	assert_string_contains(texte, "Démarrage jusqu'au menu (depuis le lancement du moteur) : 4,20 s")
	assert_string_contains(texte, "sortie de service 1 fois (pire image 60,0 ms)")
	assert_string_contains(texte, "camp 2,50 s")
	assert_string_contains(texte, "Liaison (Link, Air Link, Virtual Desktop...) : non mesurée")
	assert_string_contains(texte, "Non mesuré par le jeu : images perdues et reprojection")
	assert_string_contains(texte, "RAM allouée par Godot au plus 812 Mo ; VRAM au plus 2100 Mo")


func test_le_detail_marque_les_passages() -> void:
	Diagnostic.commencer("Test détail")
	await wait_process_frames(2)
	Diagnostic.marquer("sortie")
	await wait_process_frames(2)
	Diagnostic.enregistre = false
	var chemin := "user://test_detail_parcours.csv"
	Diagnostic._ecrire_detail(chemin)
	var lignes := FileAccess.get_file_as_string(chemin).strip_edges().split("\n")
	assert_eq(lignes[0], Diagnostic.ENTETE_DETAIL)
	assert_true(lignes[0].ends_with(";ram_mo;evenement"))
	var marquees := Array(lignes).filter(func(l: String) -> bool: return l.ends_with(";sortie"))
	assert_eq(marquees.size(), 1, "l'image du passage est marquée")
	DirAccess.remove_absolute(chemin)


func test_materiel_et_reglages_pour_le_rapport() -> void:
	var m := Diagnostic.materiel()
	for k in ["gpu", "cpu", "ram_totale", "os", "godot", "api", "fenetre", "reglages"]:
		assert_true(m.has(k), "rapport : " + k)
	assert_string_contains(m.reglages, "taille des textes 100 %")
	assert_string_contains(m.reglages, "forêt en cellules de 64 m")
