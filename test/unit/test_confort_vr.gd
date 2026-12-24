extends GutTest
## Le confort en VR (V0.5, partie 2) : téléportation sur surfaces valides (recette T03), réglages
## (déplacement, vitesse, vignette, jeu assis, main dominante), pause quand on retire le casque et rien
## qui bouge tout seul après (T35), et le camp joué en mode VR sans casque (ModeJeu.force).

const SCENE_VR := "res://scenes/joueur_vr.tscn"
const CAMP := "res://scenes/camp/camp_c01.tscn"
const FICHIER_OPTIONS := "user://test_options_vr.cfg"


## Faux OpenXRInterface : mêmes signaux, émis à la main.
class FauxXR:
	extends RefCounted
	signal session_focussed
	signal session_visible
	signal session_synchronized
	signal user_presence_changed(present: bool)
	signal session_loss_pending
	signal session_stopping
	signal instance_exiting
	signal pose_recentered


var salle: Node3D
var espace: PhysicsDirectSpaceState3D


func before_each() -> void:
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	Jeu.reglages = Reglages.new()


func after_each() -> void:
	ModeJeu.force = ""
	get_tree().paused = false


func after_all() -> void:
	Jeu.reglages = Reglages.new()
	Jeu.nouvelle_partie()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FICHIER_OPTIONS))


# --- Salle d'essai --------------------------------------------------------------------------

func _boite(parent: Node3D, nom: String, centre: Vector3, taille: Vector3, rot_x := 0.0) -> void:
	var corps := StaticBody3D.new()
	corps.name = nom
	var forme := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = taille
	forme.shape = b
	corps.add_child(forme)
	# Placée avant d'entrer dans l'arbre : jamais un instant à l'origine, où le joueur attend.
	corps.position = centre
	corps.rotation.x = rot_x
	parent.add_child(corps)


## Sol à y = 0 ; au nord un mur plein (z = -4) ; à l'est un mur percé d'une fenêtre (x = 3, appui à
## 1 m) ; au sud une table (z = 3) ; à l'ouest trois marches de 15 cm puis un palier à 45 cm ; au nord-
## ouest un plafond bas (1,2 m) ; au sud-est une estrade de 1 m ; au nord-est une pente de 60°.
func _construire_salle() -> void:
	salle = Node3D.new()
	salle.name = "SalleEssai"
	add_child_autofree(salle)
	_boite(salle, "Sol", Vector3(0, -0.1, 0), Vector3(40, 0.2, 40))
	_boite(salle, "Mur", Vector3(0, 1.5, -4), Vector3(10, 3, 0.2))
	_boite(salle, "MurAllege", Vector3(3, 0.5, 0), Vector3(0.2, 1.0, 2.0))
	_boite(salle, "MurLinteau", Vector3(3, 2.5, 0), Vector3(0.2, 1.0, 2.0))
	_boite(salle, "Table", Vector3(0, 0.375, 3), Vector3(1.0, 0.75, 1.0))
	_boite(salle, "Marche1", Vector3(-2.2, 0.075, 0), Vector3(0.4, 0.15, 2))
	_boite(salle, "Marche2", Vector3(-2.6, 0.15, 0), Vector3(0.4, 0.3, 2))
	_boite(salle, "Marche3", Vector3(-3.0, 0.225, 0), Vector3(0.4, 0.45, 2))
	_boite(salle, "Palier", Vector3(-4.6, 0.225, 0), Vector3(2.8, 0.45, 2))
	_boite(salle, "PlafondBas", Vector3(-3, 1.3, -2.5), Vector3(2, 0.2, 2))
	_boite(salle, "Estrade", Vector3(8, 0.5, 8), Vector3(4, 1, 4))
	_boite(salle, "Pente", Vector3(6, 0.5, -6), Vector3(3, 0.2, 4), deg_to_rad(60.0))
	espace = salle.get_world_3d().direct_space_state
	await wait_physics_frames(2)


func _raison(pieds: Vector3, arrivee: Vector3, n := Vector3.UP) -> String:
	return Teleportation.new().verifier(espace, pieds, arrivee, n)


func _joueur_vr(position := Vector3.ZERO) -> JoueurVR:
	var vr: JoueurVR = load(SCENE_VR).instantiate()
	add_child_autofree(vr)
	vr.global_position = position
	# Sans casque, les manettes restent où on les pose : main gauche à hauteur de taille, un peu baissée.
	vr.main_gauche.position = Vector3(-0.2, 1.1, -0.2)
	vr.main_gauche.rotation.x = deg_to_rad(-25.0)
	vr.main_droite.position = Vector3(0.2, 1.1, -0.2)
	return vr


# --- Téléportation : règles --------------------------------------------------------------------

func test_arrivees_valides() -> void:
	await _construire_salle()
	assert_eq(_raison(Vector3.ZERO, Vector3(0, 0, -2.5)), "", "sol dégagé devant")
	assert_eq(_raison(Vector3.ZERO, Vector3(2, 0, 3)), "", "à côté de la table")
	assert_eq(_raison(Vector3.ZERO, Vector3(-4, 0.45, 0)), "", "en haut des marches de 15 cm")


func test_arrivees_refusees() -> void:
	await _construire_salle()
	assert_eq(_raison(Vector3.ZERO, Vector3(0, 0, -6)), "obstacle", "derrière le mur")
	assert_eq(_raison(Vector3.ZERO, Vector3(5, 0, 0)), "obstacle", "derrière le mur de la fenêtre")
	assert_ne(_raison(Vector3.ZERO, Vector3(0, 0.75, 3)), "", "pas sur la table")
	assert_eq(_raison(Vector3.ZERO, Vector3(0, 0, 5)), "obstacle", "pas à travers la table")
	assert_eq(_raison(Vector3.ZERO, Vector3(-3, 0, -2.5)), "obstacle", "pas sous un plafond à 1,2 m")
	assert_eq(_raison(Vector3.ZERO, Vector3(0, 0, -2), Vector3(0, 0, 1)), "pas un sol", "un mur n'est pas un sol")
	assert_eq(_raison(Vector3.ZERO, Vector3(9, 0, -9)), "trop loin")
	assert_ne(_raison(Vector3(8, 1, 8), Vector3(8, 0, 12)), "", "pas de saut d'1 m dans le vide")
	assert_ne(_raison(Vector3(8, 0, 4), Vector3(8, 1, 8)), "", "pas sur l'estrade d'1 m")
	assert_ne(_raison(Vector3(6, 0, -3), Vector3(6, 1.3, -6.5), Vector3(0, 0.5, 0.87)), "", "pas sur une pente de 60°")


func test_l_arc_retombe_sur_le_sol_ou_bute_sur_le_mur() -> void:
	await _construire_salle()
	var t := Teleportation.new()
	var main := Vector3(0, 1.2, 0)
	assert_true(t.viser(espace, main, Vector3(0, 0, -1), Vector3.ZERO), "tir à l'horizontale : sol à 3,5 m")
	assert_almost_eq(t.point.z, -3.5, 0.2)
	assert_almost_eq(t.point.y, 0.0, 0.01)
	assert_gt(t.points.size(), 3, "l'arc a des points à afficher")
	assert_false(t.viser(espace, main, Vector3(0, sin(deg_to_rad(20.0)), -cos(deg_to_rad(20.0))), Vector3.ZERO),
		"tir vers le haut : l'arc touche le mur")
	assert_true(t.touche)
	assert_eq(t.raison, "pas un sol")


# --- Téléportation : le joueur VR --------------------------------------------------------------

func test_viser_relacher_et_arriver() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	vr.teleportation = true
	watch_signals(vr)
	await wait_physics_frames(3)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(2)
	assert_true(vr.en_visee(), "stick poussé vers l'avant : on vise")
	assert_true(vr.visee.valide, "le sol devant est valide")
	assert_true(vr.get_node("ArcTeleportation").visible, "l'arc s'affiche")
	assert_true(vr.get_node("RepereTeleportation").visible, "le repère d'arrivée s'affiche")
	var cible := vr.visee.point
	vr.sticks_simules = {"MainGauche": Vector2.ZERO}
	await wait_physics_frames(2)
	assert_false(vr.en_visee())
	assert_false(vr.get_node("ArcTeleportation").visible)
	assert_signal_emitted(vr, "teleporte")
	assert_almost_eq(Vector2(vr.global_position.x, vr.global_position.z), Vector2(cible.x, cible.z), Vector2.ONE * 0.05,
		"arrivé au point visé")
	assert_lt(vr.global_position.z, -1.0, "on a avancé")


func test_viser_puis_annuler() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	vr.teleportation = true
	watch_signals(vr)
	await wait_physics_frames(3)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(2)
	vr.sticks_simules = {"MainGauche": Vector2(0, -1)}
	await wait_physics_frames(2)
	assert_false(vr.en_visee(), "stick tiré en arrière : annulé")
	vr.sticks_simules = {"MainGauche": Vector2.ZERO}
	await wait_physics_frames(2)
	assert_signal_not_emitted(vr, "teleporte")
	assert_almost_eq(vr.global_position.z, 0.0, 0.05, "pas bougé")


func test_arrivee_invalide_on_reste() -> void:
	await _construire_salle()
	var vr := _joueur_vr(Vector3(0, 0, -3.2))
	vr.teleportation = true
	vr.main_gauche.rotation.x = deg_to_rad(15.0)
	watch_signals(vr)
	await wait_physics_frames(3)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(2)
	assert_true(vr.en_visee())
	assert_false(vr.visee.valide, "visé dans le mur")
	assert_false(vr.get_node("RepereTeleportation").visible, "pas de repère")
	vr.sticks_simules = {"MainGauche": Vector2.ZERO}
	await wait_physics_frames(2)
	assert_signal_not_emitted(vr, "teleporte")


# --- Marche, vignette, jeu assis, main dominante ------------------------------------------------

func test_marche_au_stick_a_la_vitesse_reglee() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	vr.vitesse_marche = 1.5
	await wait_physics_frames(3)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(40)
	assert_almost_eq(Vector2(vr.velocity.x, vr.velocity.z).length(), 1.5, 0.05, "vitesse réglée")
	assert_lt(vr.global_position.z, -0.5, "vers le regard (-Z)")
	assert_false(vr.en_visee(), "pas de visée en marche au stick")


func test_vignette_pendant_la_marche() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	var vignette: MeshInstance3D = vr.camera.get_node("Vignette")
	await wait_physics_frames(3)
	assert_false(vignette.visible, "immobile : pas de vignette")
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(30)
	assert_true(vignette.visible, "en marchant : vignette")
	assert_gt(vr.force_vignette, 0.9)
	vr.sticks_simules = {}
	await wait_physics_frames(60)
	assert_false(vignette.visible, "arrêté : elle disparaît")
	vr.niveau_vignette = 0
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(30)
	assert_false(vignette.visible, "réglage « non » : jamais de vignette")
	vr.niveau_vignette = 2
	await wait_physics_frames(2)
	var m := vignette.material_override as ShaderMaterial
	assert_almost_eq(float(m.get_shader_parameter("angle_interieur")), 0.559, 0.001, "forte : commence plus près du centre")


func test_jeu_assis_recale_la_hauteur_des_yeux() -> void:
	var vr := _joueur_vr()
	vr.set_physics_process(false)
	vr.camera.position = Vector3(0, 0.2, 0)
	vr.assis = true
	vr._maj_hauteur()
	assert_eq(vr.origine.position.y, 0.0, "tête pas encore suivie : on attend")
	vr.camera.position = Vector3(0, 1.1, 0)
	vr._maj_hauteur()
	assert_almost_eq(vr.origine.position.y, 0.5, 0.001, "assis à 1,1 m : les yeux remontent à 1,6 m")
	vr.camera.position = Vector3(0, 0.9, 0)
	vr._maj_hauteur()
	assert_almost_eq(vr.origine.position.y, 0.5, 0.001, "se pencher ne recale pas")
	vr.calibrer_hauteur()
	vr._maj_hauteur()
	assert_almost_eq(vr.origine.position.y, 0.7, 0.001, "recentrage : recalé")
	vr.assis = false
	vr._maj_hauteur()
	assert_eq(vr.origine.position.y, 0.0, "debout : la vraie hauteur")


func test_main_dominante_gauche() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	await wait_physics_frames(3)
	assert_eq(vr.rayon.get_parent(), vr.main_droite, "droitier : rayon à droite")
	vr.gaucher = true
	assert_eq(vr.rayon.get_parent(), vr.main_gauche, "gaucher : rayon à gauche")
	assert_eq(vr.main_deplacement(), vr.main_droite)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(20)
	assert_almost_eq(vr.global_position.z, 0.0, 0.01, "le stick gauche ne fait plus marcher")
	vr.sticks_simules = {"MainDroite": Vector2(0, 1)}
	await wait_physics_frames(20)
	assert_lt(vr.global_position.z, -0.2, "c'est le stick droit qui fait marcher")


# --- Pause, sticks au repos, gâchette ----------------------------------------------------------

func test_apres_une_pause_rien_ne_bouge_tant_que_le_stick_reste_pousse() -> void:
	await _construire_salle()
	var vr := _joueur_vr()
	await wait_physics_frames(3)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(10)
	get_tree().paused = true
	assert_false(vr.camera.get_node("Vignette").visible, "pas de vignette sur le menu de pause")
	await wait_process_frames(3)
	get_tree().paused = false
	var z := vr.global_position.z
	await wait_physics_frames(20)
	assert_almost_eq(vr.global_position.z, z, 0.02, "stick resté poussé pendant la pause : on ne repart pas")
	vr.sticks_simules = {}
	await wait_physics_frames(2)
	vr.sticks_simules = {"MainGauche": Vector2(0, 1)}
	await wait_physics_frames(20)
	assert_lt(vr.global_position.z, z - 0.2, "stick relâché puis repoussé : on repart")


func test_gachette_ignoree_en_pause_et_de_l_autre_main() -> void:
	var vr := _joueur_vr()
	await wait_physics_frames(2)
	var objet := Interactif.new()
	objet.id_entite = "test_objet"
	objet.id_action = "examiner"
	add_child_autofree(objet)
	vr.set_physics_process(false)
	vr.cible = objet
	watch_signals(Jeu)
	get_tree().paused = true
	vr._sur_bouton("trigger_click", vr.main_droite)
	get_tree().paused = false
	assert_signal_not_emitted(Jeu, "interaction", "en pause, la gâchette est pour le menu")
	vr._sur_bouton("trigger_click", vr.main_gauche)
	assert_signal_not_emitted(Jeu, "interaction", "la main non dominante n'interagit pas")
	vr._sur_bouton("trigger_click", vr.main_droite)
	assert_signal_emitted(Jeu, "interaction", "main dominante, hors pause : on interagit")


# --- Casque retiré, fin de session, recentrage -------------------------------------------------

func test_surveillance_du_casque() -> void:
	var s := SurveillanceCasque.new()
	add_child_autofree(s)
	var xr := FauxXR.new()
	s.surveiller(xr)
	watch_signals(s)
	xr.session_visible.emit()
	assert_signal_not_emitted(s, "casque_quitte", "au démarrage, « visible » avant d'avoir la main : rien")
	xr.session_focussed.emit()
	xr.session_visible.emit()
	assert_signal_emit_count(s, "casque_quitte", 1, "la main perdue : pause")
	xr.session_synchronized.emit()
	assert_signal_emit_count(s, "casque_quitte", 1, "une seule fois")
	xr.user_presence_changed.emit(false)
	assert_signal_emit_count(s, "casque_quitte", 2, "capteur de présence : casque retiré")
	xr.user_presence_changed.emit(true)
	assert_signal_emit_count(s, "casque_quitte", 2, "casque remis : on reste en pause")
	xr.pose_recentered.emit()
	assert_signal_emitted(s, "recentrage")
	xr.session_stopping.emit()
	xr.instance_exiting.emit()
	assert_signal_emit_count(s, "fin_de_session", 1, "fin de session : une seule sortie")


# --- Réglages ----------------------------------------------------------------------------------

func test_reglages_vr() -> void:
	var r := Reglages.new()
	assert_eq(r.valeurs.vr_deplacement, "stick")
	assert_eq(r.valeurs.vr_vitesse, 2.5)
	assert_eq(r.valeurs.vr_vignette, "legere")
	assert_eq(r.valeurs.vr_position, "debout")
	assert_eq(r.valeurs.vr_main, "droite")
	assert_eq(r.texte("vr_deplacement"), "VR : déplacement : au stick")
	assert_eq(r.texte("vr_vitesse"), "VR : vitesse de marche : 2,5 m/s")
	assert_eq(r.texte("vr_vignette"), "VR : vignette en mouvement : légère")
	assert_eq(r.texte("vr_position"), "VR : mode de jeu : debout")
	assert_eq(r.texte("vr_main"), "VR : main dominante : droite")
	r.faire_defiler("vr_deplacement", 1)
	assert_eq(r.texte("vr_deplacement"), "VR : déplacement : téléportation")
	r.faire_defiler("vr_vitesse", -1)
	assert_eq(r.valeurs.vr_vitesse, 2.0)
	r.faire_defiler("vr_vignette", -1)
	assert_eq(r.texte("vr_vignette"), "VR : vignette en mouvement : non")
	r.faire_defiler("vr_position", 1)
	r.faire_defiler("vr_main", 1)
	assert_eq(r.sauver(FICHIER_OPTIONS), OK)
	var relu := Reglages.charger(FICHIER_OPTIONS)
	for cle in ["vr_deplacement", "vr_vitesse", "vr_vignette", "vr_position", "vr_main"]:
		assert_eq(relu.valeurs[cle], r.valeurs[cle], "%s relu" % cle)
	r.definir("vr_vitesse", 9.0)
	assert_eq(r.valeurs.vr_vitesse, 2.0, "valeur hors liste refusée")


func test_options_vr_seulement_en_vr() -> void:
	var vr := MenuListe.options(Reglages.new(), true)
	var pc := MenuListe.options(Reglages.new(), false)
	var ids_vr := vr.entrees.map(func(e: Dictionary) -> String: return e.id)
	var ids_pc := pc.entrees.map(func(e: Dictionary) -> String: return e.id)
	for cle in ["vr_deplacement", "vr_vitesse", "vr_rotation", "vr_vignette", "vr_position", "vr_main"]:
		assert_has(ids_vr, "reglage:" + cle)
		assert_does_not_have(ids_pc, "reglage:" + cle)


# --- Le camp en mode VR, sans casque -----------------------------------------------------------

func _camp_vr() -> Node3D:
	ModeJeu.force = ModeJeu.VR
	var camp: Node3D = load(CAMP).instantiate()
	add_child_autofree(camp)
	await wait_physics_frames(3)
	return camp


func test_camp_en_vr_sans_casque() -> void:
	var camp := await _camp_vr()
	assert_eq(camp.mode, ModeJeu.VR)
	var vr := camp.joueur as JoueurVR
	assert_not_null(vr, "joueur VR")
	assert_null(camp.get_node_or_null("JoueurPC"))
	assert_not_null(camp.get_node_or_null("SurveillanceCasque"))
	assert_not_null(vr.camera.get_node_or_null("Voile"), "voile des fondus devant les yeux")
	assert_not_null(vr.camera.get_node_or_null("Vignette"))
	assert_eq(camp.objet_en_main.get_parent(), vr.main_droite, "objet tenu dans la main droite")
	assert_false(get_viewport().use_xr, "sans casque, pas d'OpenXR")


func test_reglages_vr_appliques_au_joueur() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	Jeu.reglages.definir("vr_deplacement", "teleportation")
	Jeu.reglages.definir("vr_vitesse", 1.5)
	Jeu.reglages.definir("vr_vignette", "forte")
	Jeu.reglages.definir("vr_position", "assis")
	Jeu.reglages.definir("vr_main", "gauche")
	Jeu.reglages.definir("vr_rotation", 45)
	Jeu.reglages_modifies()
	assert_true(vr.teleportation)
	assert_eq(vr.vitesse_marche, 1.5)
	assert_eq(vr.niveau_vignette, 2)
	assert_true(vr.assis)
	assert_true(vr.gaucher)
	assert_eq(vr.angle_cran_degres, 45.0)
	assert_eq(vr.rayon.get_parent(), vr.main_gauche, "rayon à gauche")
	assert_eq(camp.objet_en_main.get_parent(), vr.main_gauche, "objet tenu à gauche")
	assert_eq(camp.menu.manette_vr, vr.main_gauche, "menu piloté de la main gauche")


func test_casque_retire_met_en_pause_et_fin_de_session_quitte() -> void:
	var camp := await _camp_vr()
	camp.casque.casque_quitte.emit()
	assert_true(get_tree().paused, "casque retiré : pause")
	assert_true(camp.menu.ouvert)
	camp.casque.casque_quitte.emit()
	assert_true(camp.menu.ouvert, "un second signal ne referme pas le menu")
	camp.reprendre()
	var quitte := [false]
	camp.quitter_le_jeu = func() -> void: quitte[0] = true
	camp.casque.fin_de_session.emit()
	assert_true(quitte[0], "fin de session : sortie propre")


func test_teleportation_dans_le_camp_fait_un_fondu() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	vr.teleporter_vers(vr.global_position + Vector3(1, 0, 0))
	assert_eq(camp.voile.opacite, 1.0, "noir d'un coup pendant le saut")
	await wait_seconds(0.5)
	assert_eq(camp.voile.opacite, 0.0, "puis l'image revient")


func test_teleportation_dans_le_camp() -> void:
	var camp := await _camp_vr()
	var vr := camp.joueur as JoueurVR
	var e := vr.get_world_3d().direct_space_state
	var t := Teleportation.new()
	var soi: Array[RID] = [vr.get_rid()]
	# Dans la cour, en terrain dégagé.
	var depart := _sol(e, Vector3(0, 0, 12))
	var arrivee := _sol(e, Vector3(2.5, 0, 12))
	assert_eq(t.verifier(e, depart, arrivee, Vector3.UP, soi), "", "cour dégagée")
	# De la chambrée du B6 vers l'extérieur, à travers le mur.
	var dedans := _sol(e, Vector3(-16, 0, 2))
	var dehors := _sol(e, Vector3(-16, 0, -2.5))
	assert_ne(t.verifier(e, dedans, dehors, Vector3.UP, soi), "", "pas à travers le mur du B6")


func _sol(e: PhysicsDirectSpaceState3D, p: Vector3) -> Vector3:
	var r := e.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 2.0, 1))
	return r.position if not r.is_empty() else p
