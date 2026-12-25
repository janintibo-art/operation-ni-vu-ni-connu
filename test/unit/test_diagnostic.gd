extends GutTest
## Mode diagnostic (scripts/diagnostic/diagnostic.gd) : calculs du résumé et format CSV, temps CPU
## mesuré sans l'attente de l'écran (v38).


## Nœud qui occupe le processeur pendant `ms` millisecondes à chaque image (logique « lourde »).
class Lourd extends Node:
	var ms := 4.0

	func _process(_delta: float) -> void:
		var fin := Time.get_ticks_usec() + int(ms * 1000.0)
		while Time.get_ticks_usec() < fin:
			pass


func test_centile() -> void:
	var v := PackedFloat32Array()
	for i in range(1, 101):
		v.append(float(i))
	assert_eq(Diagnostic.centile(v, 95.0), 95.0)
	assert_eq(Diagnostic.centile(v, 100.0), 100.0)
	assert_eq(Diagnostic.centile(PackedFloat32Array(), 95.0), -1.0, "vide : indisponible")


func test_resume_sans_temps_gpu_dit_indisponible() -> void:
	var serie: Array[PackedFloat32Array] = []
	for i in 90:
		var image := 11.0 if i % 30 else 25.0
		serie.append(PackedFloat32Array([i / 90.0, image, 2.0, 0.5, -1.0, -1.0, 400.0, 250000.0, 900.0]))
	var r := Diagnostic.resumer(serie, 90.0)
	assert_eq(r.longues, 3, "3 images au-delà de 1,5 période à 90 Hz")
	assert_eq(r.gpu_p95, -1.0)
	assert_eq(r.vram, 900.0)
	var infos := {"version": "0.3.0", "commit": "abc1234", "mode": "PC", "runtime": "aucun", "hz": 90.0, "resolution": "1920x1080", "rendu": "forward_plus"}
	var ligne := Diagnostic.ligne_resume(infos, "Cour", r)
	var champs := ligne.split(";")
	assert_eq(champs.size(), Diagnostic.ENTETE_RESUME.split(";").size(), "même nombre de colonnes que le tableau de l'audit")
	assert_eq(champs[12], "indisponible", "GPU_p95 jamais inventé")
	assert_eq(champs[14], "indisponible", "reprojection : seul le runtime la connaît")


func test_arguments_de_mesure() -> void:
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--pc"])), 0.0)
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--mesure=45"])), 45.0)
	assert_eq(Diagnostic.duree_demandee(PackedStringArray(["--mesure"])), 30.0)
	assert_eq(Diagnostic.zones_demandees(PackedStringArray(["--zones=cour,magasin"])), PackedStringArray(["cour", "magasin"]))
	assert_eq(Diagnostic.zones_demandees(PackedStringArray()).size(), Diagnostic.ZONES.size())


func test_enregistrement_ecrit_un_csv() -> void:
	Diagnostic.commencer("Test")
	for i in 3:
		await get_tree().process_frame
	var ligne := Diagnostic.terminer()
	assert_true(ligne.begins_with(str(ProjectSettings.get_setting("application/config/version"))))
	assert_true(DirAccess.dir_exists_absolute(Diagnostic.DOSSIER))


func test_la_logique_compte_le_travail_des_noeuds() -> void:
	var lourd := Lourd.new()
	add_child_autofree(lourd)
	await wait_process_frames(4)
	var logique := Diagnostic.logique_ms()
	assert_gt(logique, 3.9, "les 4 ms d'un nœud lourd sont dans la logique")
	assert_lt(logique, 200.0)
	var e := Diagnostic.echantillon(0.016)
	assert_almost_eq(e[1], logique, 0.01, "colonne logique de l'échantillon")


func test_la_logique_s_arrete_au_debut_du_rendu() -> void:
	# Ce qui suit le début du rendu (dessin, attente de l'écran) n'est pas compté : avant la v38,
	# Performance.TIME_PROCESS le comptait (main.cpp de Godot 4.7.2).
	assert_true(get_tree().process_frame.is_connected(Diagnostic._debut_logique), "début : signal process_frame")
	assert_true(RenderingServer.frame_pre_draw.is_connected(Diagnostic._avant_rendu), "fin : signal frame_pre_draw")
	var avant: float = Diagnostic._logique_ms
	var debut: int = Diagnostic._fin_image.debut
	Diagnostic._fin_image.debut = Time.get_ticks_usec() - 3000
	Diagnostic._avant_rendu()
	assert_between(Diagnostic.logique_ms(), 3.0, 50.0, "du début de l'image au début du rendu")
	Diagnostic._logique_ms = avant
	Diagnostic._fin_image.debut = debut


func test_la_sentinelle_de_fin_passe_en_dernier() -> void:
	var fin: Node = Diagnostic.get_node("FinImage")
	assert_eq(fin.process_priority, Diagnostic.PRIORITE_FIN)
	assert_eq(fin.process_mode, Node.PROCESS_MODE_ALWAYS, "mesure aussi pendant une pause")


func test_plein_ecran_seulement_pour_une_vraie_fenetre() -> void:
	assert_false(Diagnostic.passer_en_plein_ecran(PackedStringArray(["--fenetre"])), "« --fenetre » garde la fenêtre")
	if DisplayServer.get_name() == "headless":
		assert_false(Diagnostic.passer_en_plein_ecran(PackedStringArray()), "sans fenêtre : rien à faire")
