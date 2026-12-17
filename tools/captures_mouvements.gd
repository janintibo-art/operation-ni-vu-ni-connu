extends SceneTree
## Captures des mouvements des PNJ dans le camp (v24) : regard, gestes, parole, marche.
## Usage : godot --path . --resolution 1280x720 -s tools/captures_mouvements.gd -- --sortie=DOSSIER

var _sortie := "user://captures"
var scene: Node
var jeu: Node
var joueur: Node3D
var tete: Node3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sortie="):
			_sortie = a.trim_prefix("--sortie=")
	DirAccess.make_dir_recursive_absolute(_sortie)
	_lancer.call_deferred()


func _lancer() -> void:
	jeu = root.get_node("Jeu")
	jeu.nouvelle_partie()
	jeu.sauvegarde_active = false
	scene = load("res://scenes/camp/camp_c01.tscn").instantiate()
	root.add_child(scene)
	joueur = scene.get_node("JoueurPC")
	tete = joueur.get_node("Tete")
	joueur.set_physics_process(false)
	# Comme captures.gd : le niveau ne réaffiche pas l'aide (souris non capturée).
	scene.set_process(false)
	scene.get_node("Interface/Aide").visible = false
	var kranz := _vie("npc_kranz")
	var enzo := _vie("npc_enzo")
	var mag := _vie("npc_storekeeper")
	for v in [kranz, enzo, mag]:
		v.attente_gestes = Vector2(999, 999)
		v._prochain_geste = 999.0
		v._pause = 999.0

	# 53 : la tête de Kranz suit le joueur, arrivé de côté.
	_placer(Vector3(-8.1, 0, 22.9), 47.0, -6.0)
	await _attendre(1.6)
	await _photo("53_kranz_suit_du_regard")

	# 54 : Kranz attend, mains dans le dos.
	_placer(Vector3(-7.0, 0, 21.4), 95.0, -4.0)
	kranz._poids_regard = 0.0
	kranz.jouer_geste("mains_dans_le_dos")
	await _attendre_geste(kranz, 0.5)
	await _photo("54_kranz_mains_dans_le_dos")
	await _attendre_fin(kranz)
	kranz.jouer_geste("regarder_montre")
	await _attendre_geste(kranz, 0.5)
	await _photo("55_kranz_regarde_sa_montre")
	await _attendre_fin(kranz)

	# 56 : en conversation, il ponctue sa réplique (et se tourne vers le joueur).
	_placer(Vector3(-7.4, 0, 22.2), 60.0, -4.0)
	jeu.parler("npc_kranz")
	await _attendre(1.5)
	kranz.jouer_geste("montrer_du_doigt")
	await _attendre_geste(kranz, 0.45)
	# Vue de côté, sans le panneau de dialogue qui le cacherait.
	var cote := Camera3D.new()
	scene.add_child(cote)
	var k: Node3D = kranz.get_parent()
	cote.global_position = k.global_position + Vector3(1.7, 1.55, -2.1)
	cote.look_at(k.global_position + Vector3(0.3, 1.25, 0))
	cote.make_current()
	scene.get_node("Interface").visible = false
	await _photo("56_kranz_parle")
	tete.get_node("Camera3D").make_current()
	scene.get_node("Interface").visible = true
	jeu.conversation_interrompre()
	await _attendre(1.0)

	# 57 : Enzo fait les cent pas entre le tableau et la cour.
	enzo._pause = 0.0
	await _attendre(2.2)
	var e: Node3D = enzo.get_parent()
	var cam := Camera3D.new()
	scene.add_child(cam)
	var devant := -e.global_transform.basis.z
	cam.global_position = e.global_position + e.global_transform.basis.x * 3.2 + devant * 1.6 + Vector3(0, 1.5, 0)
	cam.look_at(e.global_position + Vector3(0, 1.0, 0))
	cam.make_current()
	scene.get_node("Interface").visible = false
	await _photo("57_enzo_marche")
	enzo._pause = 999.0
	# 58 : Enzo se frotte les mains (il fait frais).
	await _attendre_etat(enzo, AnimationRepos.Etat.REPOS, 12.0)
	cam.global_position = e.global_position + (-e.global_transform.basis.z) * 2.4 + Vector3(0.6, 1.55, 0)
	cam.look_at(e.global_position + Vector3(0, 1.25, 0))
	enzo.jouer_geste("se_frotter_mains")
	await _attendre_geste(enzo, 0.45)
	await _photo("58_enzo_se_frotte_les_mains")
	await _attendre_fin(enzo)
	enzo.jouer_geste("gratter_tete")
	await _attendre_geste(enzo, 0.5)
	await _photo("59_enzo_se_gratte_la_tete")

	# 60 : le magasinier est allé aux rayonnages ; il croise les bras.
	tete.get_node("Camera3D").make_current()
	scene.get_node("Interface").visible = true
	var m: Node3D = mag.get_parent()
	m.position = Vector3(20.3, 0, 8.2)
	m.rotation.y = deg_to_rad(-90.0)
	mag._point = 1
	_placer(Vector3(14.2, 0, 9.6), -100.0, -4.0)
	await _attendre(0.5)
	mag.jouer_geste("croiser_bras")
	await _attendre_geste(mag, 0.5)
	await _photo("60_magasinier_aux_rayonnages")
	quit(0)


func _vie(id: String) -> AnimationRepos:
	return scene.find_child(id, true, false).get_node("AnimationRepos")


func _placer(pos: Vector3, lacet: float, tangage: float) -> void:
	joueur.global_position = pos
	joueur.rotation.y = deg_to_rad(lacet)
	tete.rotation.x = deg_to_rad(tangage)


func _attendre(secondes: float) -> void:
	var fin := Time.get_ticks_msec() + int(secondes * 1000.0)
	while Time.get_ticks_msec() < fin:
		await process_frame


func _attendre_geste(vie: AnimationRepos, fraction: float) -> void:
	var l := vie.lecteur
	var limite := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < limite and l.current_animation_position < l.current_animation_length * fraction:
		await process_frame
	l.pause()


func _attendre_fin(vie: AnimationRepos) -> void:
	vie.lecteur.play()
	await _attendre_etat(vie, AnimationRepos.Etat.REPOS, 15.0)


func _attendre_etat(vie: AnimationRepos, etat: int, max_s: float) -> void:
	var limite := Time.get_ticks_msec() + int(max_s * 1000.0)
	while vie.etat != etat and Time.get_ticks_msec() < limite:
		await process_frame


func _photo(nom: String) -> void:
	scene.get_node("Interface/Aide").visible = false
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var chemin := _sortie.path_join(nom + ".png")
	root.get_texture().get_image().save_png(chemin)
	print("Capture ", chemin)
