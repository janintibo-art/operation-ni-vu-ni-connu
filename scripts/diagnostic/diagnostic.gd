extends CanvasLayer
## Autoload « Diagnostic » : mesures de performance, sans rien changer au jeu.
##
## - F3 (ou la ligne de commande « -- --diagnostic ») : affiche un panneau en haut à gauche
##   (version, commit, mode PC/VR, runtime, résolution, FPS, temps CPU/GPU, appels de dessin,
##   primitives, mémoire vidéo).
## - F4 : démarre ou arrête un enregistrement ; à l'arrêt, deux fichiers CSV horodatés sont écrits
##   dans user://diagnostic/ : le détail image par image et une ligne de résumé au format du tableau
##   de mesures de l'audit (03_Mesures_performances.csv).
## - « -- --mesure=30 » : parcourt les zones de ZONES (30 s chacune, 5 s d'attente avant chaque
##   mesure), écrit le résumé de toutes les zones puis quitte. « --zones=accueil,cour » en limite la
##   liste. Pendant une mesure, la sauvegarde est coupée (voir jeu.gd).
## Ce qui n'est pas disponible est écrit « indisponible », jamais estimé.

const DOSSIER := "user://diagnostic"
const ATTENTE_AVANT_MESURE := 5.0
const ENTETE_RESUME := "Version;Commit;Mode;Zone;Profil;Runtime;Connexion;Hz;Resolution_par_oeil;Duree_s;FPS_moyen;CPU_p95_ms;GPU_p95_ms;Images_perdues;Reprojection_pct;Draw_calls;Triangles_rendus;VRAM_Mo;Observations"
const ENTETE_DETAIL := "t_s;image_ms;process_ms;physique_ms;rendu_cpu_ms;rendu_gpu_ms;draw_calls;primitives;vram_mo"
## Zones du tableau de l'audit : position, lacet (degrés), PNJ à qui parler.
const ZONES := {
	"accueil": {"nom": "Accueil", "pos": Vector3(-6, 0, 21), "lacet": 90.0},
	"cour": {"nom": "Cour", "pos": Vector3(2, 0, 14), "lacet": 20.0},
	"baraquement_6": {"nom": "Baraquement 6", "pos": Vector3(-10, 0, 2), "lacet": 90.0},
	"magasin": {"nom": "Magasin", "pos": Vector3(13, 0, 7.4), "lacet": -118.0},
	"vue_foret": {"nom": "Vue forêt", "pos": Vector3(0, 0, 34), "lacet": 180.0},
	"dialogue_kranz": {"nom": "Dialogue Kranz", "pos": Vector3(-7.6, 0, 21), "lacet": 90.0, "parler": "npc_kranz"},
}

var panneau: Label
var enregistre := false
var _echantillons: Array[PackedFloat32Array] = []
var _debut := 0.0
var _zone := "libre"
var _resumes: PackedStringArray = []
var _commit := ""
var _mesure_rid := RID()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	panneau = Label.new()
	panneau.name = "Panneau"
	panneau.position = Vector2(12, 12)
	panneau.add_theme_font_size_override("font_size", 15)
	panneau.add_theme_constant_override("outline_size", 5)
	panneau.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	panneau.visible = OS.get_cmdline_user_args().has("--diagnostic")
	add_child(panneau)
	_commit = lire_commit()
	var duree := duree_demandee(OS.get_cmdline_user_args())
	if duree > 0.0:
		_parcourir_zones.call_deferred(duree, zones_demandees(OS.get_cmdline_user_args()))


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F3:
			panneau.visible = not panneau.visible
		elif e.keycode == KEY_F4:
			if enregistre:
				terminer()
			else:
				commencer("libre")


func _process(delta: float) -> void:
	_activer_mesure_rendu()
	var e := echantillon(delta)
	if enregistre:
		var t := Time.get_ticks_msec() / 1000.0 - _debut
		var ligne := PackedFloat32Array([t])
		ligne.append_array(e)
		_echantillons.append(ligne)
	if panneau.visible:
		panneau.text = _texte_panneau(e)


## Mesures de l'image : image, process, physique, rendu CPU, rendu GPU (ms), appels, primitives, VRAM (Mo).
func echantillon(delta: float) -> PackedFloat32Array:
	var cpu := -1.0
	var gpu := -1.0
	if _mesure_rid.is_valid():
		cpu = RenderingServer.viewport_get_measured_render_time_cpu(_mesure_rid)
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(_mesure_rid)
	return PackedFloat32Array([
		delta * 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		cpu, gpu,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
	])


func _activer_mesure_rendu() -> void:
	var rid := get_viewport().get_viewport_rid()
	if rid != _mesure_rid:
		_mesure_rid = rid
		RenderingServer.viewport_set_measure_render_time(rid, true)


func commencer(zone: String) -> void:
	_zone = zone
	_echantillons.clear()
	_debut = Time.get_ticks_msec() / 1000.0
	enregistre = true


## Arrête l'enregistrement, écrit le détail et le résumé ; renvoie la ligne de résumé.
func terminer() -> String:
	enregistre = false
	var infos := infos_systeme()
	var hz: float = infos.hz
	var ligne := ligne_resume(infos, _zone, resumer(_echantillons, hz))
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var horo := Time.get_datetime_string_from_system().replace(":", "-")
	var detail := FileAccess.open("%s/detail_%s_%s.csv" % [DOSSIER, horo, _zone.validate_filename()], FileAccess.WRITE)
	if detail:
		detail.store_line(ENTETE_DETAIL)
		for s in _echantillons:
			var champs: PackedStringArray = []
			for v in s:
				champs.append("%.3f" % v)
			detail.store_line(";".join(champs))
	_resumes.append(ligne)
	var resume := FileAccess.open("%s/resume_%s.csv" % [DOSSIER, horo], FileAccess.WRITE)
	if resume:
		resume.store_line(ENTETE_RESUME)
		resume.store_line(ligne)
	print("Diagnostic : ", ligne)
	return ligne


func _parcourir_zones(duree: float, ids: PackedStringArray) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# Lancé depuis le menu principal : on passe directement au camp.
	if get_tree().current_scene == null or get_tree().current_scene.get("joueur") == null:
		get_tree().change_scene_to_file("res://scenes/camp/camp_c01.tscn")
		for i in 10:
			await get_tree().process_frame
	panneau.visible = true
	for id in ids:
		if not ZONES.has(id):
			push_warning("Diagnostic : zone inconnue " + id)
			continue
		_aller(ZONES[id])
		await get_tree().create_timer(ATTENTE_AVANT_MESURE).timeout
		commencer(ZONES[id].nom)
		await get_tree().create_timer(duree).timeout
		terminer()
		if Jeu.en_conversation():
			Jeu.conversation_interrompre()
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var horo := Time.get_datetime_string_from_system().replace(":", "-")
	var f := FileAccess.open("%s/mesures_%s.csv" % [DOSSIER, horo], FileAccess.WRITE)
	if f:
		f.store_line(ENTETE_RESUME)
		for l in _resumes:
			f.store_line(l)
		print("Diagnostic : mesures écrites dans ", ProjectSettings.globalize_path(f.get_path()))
	get_tree().quit()


func _aller(zone: Dictionary) -> void:
	var scene := get_tree().current_scene
	var joueur: Node3D = scene.get("joueur") if scene else null
	if joueur == null:
		return
	joueur.global_position = zone.pos
	joueur.rotation.y = deg_to_rad(zone.lacet)
	if zone.has("parler"):
		Jeu.parler(zone.parler)


## Version, commit, mode, runtime, fréquence et résolution (par œil en VR).
func infos_systeme() -> Dictionary:
	var xr := XRServer.find_interface("OpenXR")
	var vr := xr != null and xr.is_initialized() and get_viewport().use_xr
	var i := {
		"version": str(ProjectSettings.get_setting("application/config/version", "?")),
		"commit": _commit,
		"mode": "VR" if vr else "PC",
		"runtime": "aucun",
		"hz": float(DisplayServer.screen_get_refresh_rate()),
		"resolution": "%dx%d" % [get_viewport().size.x, get_viewport().size.y],
		"rendu": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
	}
	if vr:
		var sys: Dictionary = xr.get_system_info()
		i.runtime = "%s %s" % [sys.get("XRRuntimeName", "OpenXR"), sys.get("XRRuntimeVersion", "")]
		var taille: Vector2 = xr.get_render_target_size()
		i.resolution = "%dx%d" % [taille.x, taille.y]
		if xr is OpenXRInterface and (xr as OpenXRInterface).display_refresh_rate > 0.0:
			i.hz = (xr as OpenXRInterface).display_refresh_rate
	return i


func _texte_panneau(e: PackedFloat32Array) -> String:
	var i := infos_systeme()
	var t := "Opération ni vu ni connu %s (%s)\nMode %s, %s, %s, rendu %s\n" % [i.version, i.commit, i.mode, i.runtime, i.resolution, i.rendu]
	t += "FPS %d  image %.1f ms  process %.1f ms\n" % [Engine.get_frames_per_second(), e[0], e[1]]
	t += "Rendu CPU %s  GPU %s\n" % [_ms(e[3]), _ms(e[4])]
	t += "Appels de dessin %d  primitives %d  VRAM %.0f Mo\n" % [e[5], e[6], e[7]]
	t += "F4 : %s" % ("ENREGISTREMENT… (F4 pour arrêter)" if enregistre else "enregistrer une mesure (CSV)")
	return t


static func _ms(v: float) -> String:
	return "indisponible" if v <= 0.0 else "%.2f ms" % v


## Commit : fichier res://commit.txt (écrit par la CI avant l'export), sinon git s'il est là, sinon « inconnu ».
static func lire_commit() -> String:
	if FileAccess.file_exists("res://commit.txt"):
		var c := FileAccess.get_file_as_string("res://commit.txt").strip_edges()
		if c != "":
			return c.left(7)
	if OS.has_feature("editor") or not OS.has_feature("template"):
		var sortie: Array = []
		if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://"), "rev-parse", "--short", "HEAD"], sortie) == 0 and sortie.size() > 0:
			return String(sortie[0]).strip_edges()
	return "inconnu"


static func duree_demandee(args: PackedStringArray) -> float:
	for a in args:
		if a.begins_with("--mesure"):
			return float(a.get_slice("=", 1)) if a.contains("=") else 30.0
	return 0.0


static func zones_demandees(args: PackedStringArray) -> PackedStringArray:
	for a in args:
		if a.begins_with("--zones="):
			return a.trim_prefix("--zones=").split(",", false)
	return PackedStringArray(ZONES.keys())


## Centile (0-100) d'une liste de valeurs, par rang le plus proche.
static func centile(valeurs: PackedFloat32Array, p: float) -> float:
	if valeurs.is_empty():
		return -1.0
	var v := valeurs.duplicate()
	v.sort()
	var rang := clampi(int(ceil(p / 100.0 * v.size())) - 1, 0, v.size() - 1)
	return v[rang]


## Résumé d'une série d'échantillons [t, image, process, physique, rendu_cpu, rendu_gpu, appels, primitives, vram].
## Une image est comptée « longue » si elle dure plus de 1,5 période de l'écran (vu par le jeu,
## pas par le compositeur du casque).
static func resumer(echantillons: Array[PackedFloat32Array], hz: float) -> Dictionary:
	var images := PackedFloat32Array()
	var cpu := PackedFloat32Array()
	var gpu := PackedFloat32Array()
	var appels := PackedFloat32Array()
	var prims := PackedFloat32Array()
	var vram := 0.0
	var longues := 0
	var periode := 1000.0 / hz if hz > 0.0 else 1000.0 / 60.0
	for s in echantillons:
		images.append(s[1])
		if s[4] > 0.0:
			cpu.append(s[2] + s[4])
		if s[5] > 0.0:
			gpu.append(s[5])
		appels.append(s[6])
		prims.append(s[7])
		vram = maxf(vram, s[8])
		if s[1] > periode * 1.5:
			longues += 1
	var duree := 0.0
	var total := 0.0
	for x in images:
		total += x
	if echantillons.size() > 1:
		duree = echantillons[-1][0] - echantillons[0][0]
	return {
		"duree": duree,
		"fps": images.size() / (total / 1000.0) if total > 0.0 else 0.0,
		"cpu_p95": centile(cpu, 95.0),
		"gpu_p95": centile(gpu, 95.0),
		"longues": longues,
		"appels_p95": centile(appels, 95.0),
		"prims_p95": centile(prims, 95.0),
		"vram": vram,
		"images": images.size(),
	}


static func ligne_resume(i: Dictionary, zone: String, r: Dictionary) -> String:
	var champs := PackedStringArray([
		i.version, i.commit, i.mode, zone, "par défaut", i.runtime,
		"indisponible" if i.mode == "VR" else "sans objet", "%.0f" % i.hz if i.hz > 0.0 else "indisponible", i.resolution,
		"%.1f" % r.duree, "%.1f" % r.fps, _val(r.cpu_p95), _val(r.gpu_p95), str(r.longues), "indisponible",
		"%.0f" % r.appels_p95, "%.0f" % r.prims_p95, "%.0f" % r.vram,
		"%d images, CPU = process + rendu CPU, images perdues = images > 1,5 période vues par le jeu, rendu %s" % [r.images, i.rendu],
	])
	return ";".join(champs)


static func _val(v: float) -> String:
	return "indisponible" if v < 0.0 else "%.2f" % v
