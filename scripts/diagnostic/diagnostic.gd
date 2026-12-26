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
## - « -- --parcours » : les trois parcours de mesure de 5 minutes (cour, base, passage : doc 05,
##   recette T29 à T32 ; voir ParcoursMesure et CoureurParcours), puis un dossier
##   user://diagnostic/parcours_<date>/ avec rapport.txt (à joindre au rapport de livraison),
##   parcours.csv, mesures_audit.csv (format du tableau de l'audit) et le détail image par image.
##   « --parcours=cour,base », « --duree=60 », « --hz=72 » (VR). « --mesure » l'emporte.
##   Sur PC, le parcours passe en plein écran (comme on joue) sans toucher aux options ;
##   « --fenetre » le garde dans la fenêtre.
##   « --vr » (mis par mesurer_vr.bat) : si le jeu n'est pas dans le casque (runtime OpenXR non
##   démarré), rien n'est mesuré ; un avertissement s'affiche, une note est écrite et le jeu se
##   ferme (v41 : le 26/12, une mesure VR avait tourné 17 minutes en mode PC sans le dire).
## Temps CPU d'une image (v38) : logique + rendu CPU, sans l'attente de l'écran.
## - logique : du signal process_frame (début du traitement de l'arbre) au début du rendu (signal
##   RenderingServer.frame_pre_draw) : scripts, animations, squelettes, minuteries, file de messages.
##   Sans rendu (mode sans fenêtre des tests), jusqu'au dernier nœud traité (FinImage).
## - rendu CPU : préparation de l'image (get_frame_setup_time_cpu) + dessin de la vue
##   (viewport_get_measured_render_time_cpu).
## - physique : Performance.TIME_PHYSICS_PROCESS, la pire valeur de la dernière seconde (à part).
## Avant la v38, « process » venait de Performance.TIME_PROCESS : la pire valeur de chaque seconde,
## qui couvre aussi le rendu et l'attente de l'écran (main.cpp de Godot 4.7.2) : faux comme temps CPU.
## Ce qui n'est pas disponible est écrit « indisponible », jamais estimé.

const DOSSIER := "user://diagnostic"
const ATTENTE_AVANT_MESURE := 5.0
## Mesure VR demandée sans casque détecté : temps laissé pour lire l'avertissement (s).
const ATTENTE_SANS_CASQUE := 30.0
const TEXTE_SANS_CASQUE := "MESURE VR ANNULÉE : le casque n'est pas détecté, rien n'a été mesuré.\n\nAvant de relancer mesurer_vr.bat :\n1. Casque allumé et sur la tête, Quest Link lancé\n    (dans le casque : Paramètres, Quest Link, Lancer Quest Link).\n2. Sur le PC, Meta Horizon Link défini comme runtime OpenXR actif\n    (application Meta Horizon Link : Paramètres, Général, Runtime OpenXR).\n3. Attendre d'être dans l'environnement Link, puis lancer mesurer_vr.bat.\n\nLe jeu se ferme tout seul dans %d secondes."
const ENTETE_RESUME := "Version;Commit;Mode;Zone;Profil;Runtime;Connexion;Hz;Resolution_par_oeil;Duree_s;FPS_moyen;CPU_p95_ms;GPU_p95_ms;Images_perdues;Reprojection_pct;Draw_calls;Triangles_rendus;VRAM_Mo;Observations"
const ENTETE_DETAIL := "t_s;image_ms;logique_ms;physique_pire_par_s_ms;rendu_cpu_ms;rendu_gpu_ms;draw_calls;primitives;vram_mo;ram_mo;evenement"
## Priorité de traitement de FinImage : le dernier nœud traité à chaque image.
const PRIORITE_FIN := 1073741823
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
## Parcours en cours (null sinon), ses passages marqués [{indice, nom}], ses chargements [{nom, duree}].
var coureur: CoureurParcours = null
var _evenements: Array[Dictionary] = []
var _chargements: Array[Dictionary] = []
var _pauses := 0.0
var _parcours_texte := ""
var _panneau_vr: PanneauTexteVR = null
## Heure de l'image précédente (µs) : le temps d'image est mesuré à l'horloge, pas par le delta de
## Godot, plafonné à 8 pas de physique (133 ms) : un chargement de 3 s compterait pour 133 ms.
var _image_precedente := 0
var _fin_image: FinImage
## Logique de la dernière image dessinée (ms, jusqu'au début du rendu ; -1 : pas encore de rendu).
var _logique_ms := -1.0


## Dernier nœud traité à chaque image. debut : heure du signal process_frame de l'image (µs) ;
## logique_ms : de là jusqu'à ce nœud (sert quand rien n'est dessiné).
class FinImage extends Node:
	var debut := 0
	var logique_ms := -1.0

	func _init() -> void:
		name = "FinImage"
		process_priority = PRIORITE_FIN
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(_delta: float) -> void:
		if debut > 0:
			logique_ms = (Time.get_ticks_usec() - debut) / 1000.0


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
	_fin_image = FinImage.new()
	add_child(_fin_image)
	get_tree().process_frame.connect(_debut_logique)
	RenderingServer.frame_pre_draw.connect(_avant_rendu)
	_commit = lire_commit()
	var args := OS.get_cmdline_user_args()
	var duree := duree_demandee(args)
	if duree > 0.0:
		_parcourir_zones.call_deferred(duree, zones_demandees(args))
	elif not ParcoursMesure.demandes(args).is_empty():
		_parcourir.call_deferred(ParcoursMesure.demandes(args), ParcoursMesure.duree_demandee(args), ParcoursMesure.frequence_demandee(args))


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
	var maintenant := Time.get_ticks_usec()
	var duree_image := (maintenant - _image_precedente) / 1000000.0 if _image_precedente > 0 else delta
	_image_precedente = maintenant
	var e := echantillon(duree_image)
	# Pendant un parcours, les images d'une pause (casque retiré, menu) ne comptent pas.
	var exclue := coureur != null and get_tree().paused
	if exclue and enregistre:
		_pauses += delta
	if enregistre and not exclue:
		var t := Time.get_ticks_msec() / 1000.0 - _debut
		var ligne := PackedFloat32Array([t])
		ligne.append_array(e)
		_echantillons.append(ligne)
	if panneau.visible:
		panneau.text = _texte_panneau(e)
	if coureur != null:
		_maj_panneau_vr()


## Signal process_frame : début de la logique de l'image.
func _debut_logique() -> void:
	_fin_image.debut = Time.get_ticks_usec()


## Début du rendu (signal RenderingServer.frame_pre_draw) : fin de la logique de l'image.
func _avant_rendu() -> void:
	if _fin_image != null and _fin_image.debut > 0:
		_logique_ms = (Time.get_ticks_usec() - _fin_image.debut) / 1000.0


## Logique de la dernière image (ms) : jusqu'au début du rendu, sinon (rien de dessiné) jusqu'au
## dernier nœud traité ; -1 si rien n'est encore mesuré.
func logique_ms() -> float:
	if _logique_ms >= 0.0:
		return _logique_ms
	return _fin_image.logique_ms if _fin_image != null else -1.0


## Mesures de l'image (durée en s) : image, logique, physique (pire de la dernière seconde),
## rendu CPU, rendu GPU (ms), appels, primitives, VRAM, RAM (Mo ; RAM = mémoire allouée par Godot,
## sans les pilotes). Rendu CPU = préparation de l'image + dessin de la vue.
func echantillon(delta: float) -> PackedFloat32Array:
	var cpu := -1.0
	var gpu := -1.0
	if _mesure_rid.is_valid():
		var vue := RenderingServer.viewport_get_measured_render_time_cpu(_mesure_rid)
		if vue > 0.0:
			cpu = vue + RenderingServer.get_frame_setup_time_cpu()
		gpu = RenderingServer.viewport_get_measured_render_time_gpu(_mesure_rid)
	return PackedFloat32Array([
		delta * 1000.0,
		logique_ms(),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		cpu, gpu,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
	])


func _activer_mesure_rendu() -> void:
	var rid := get_viewport().get_viewport_rid()
	if rid != _mesure_rid:
		_mesure_rid = rid
		RenderingServer.viewport_set_measure_render_time(rid, true)


func commencer(zone: String) -> void:
	_zone = zone
	_echantillons.clear()
	_evenements.clear()
	_debut = Time.get_ticks_msec() / 1000.0
	enregistre = true


## Marque l'image en cours (passage, chargement) dans le détail d'un enregistrement.
func marquer(nom: String) -> void:
	if enregistre:
		_evenements.append({"indice": _echantillons.size(), "nom": nom})


## Arrête l'enregistrement, écrit le détail et le résumé ; renvoie la ligne de résumé.
func terminer() -> String:
	enregistre = false
	var infos := infos_systeme()
	var hz: float = infos.hz
	var ligne := ligne_resume(infos, _zone, resumer(_echantillons, hz))
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var horo := Time.get_datetime_string_from_system().replace(":", "-")
	_ecrire_detail("%s/detail_%s_%s.csv" % [DOSSIER, horo, _zone.validate_filename()])
	_resumes.append(ligne)
	var resume := FileAccess.open("%s/resume_%s.csv" % [DOSSIER, horo], FileAccess.WRITE)
	if resume:
		resume.store_line(ENTETE_RESUME)
		resume.store_line(ligne)
	print("Diagnostic : ", ligne)
	return ligne


## Détail image par image de l'enregistrement en cours (une colonne pour les passages marqués).
func _ecrire_detail(chemin: String) -> void:
	var detail := FileAccess.open(chemin, FileAccess.WRITE)
	if detail == null:
		return
	var marques := {}
	for ev in _evenements:
		marques[ev.indice] = (String(marques.get(ev.indice, "")) + " " + String(ev.nom)).strip_edges()
	detail.store_line(ENTETE_DETAIL)
	for i in _echantillons.size():
		var champs: PackedStringArray = []
		for v in _echantillons[i]:
			champs.append("%.3f" % v)
		champs.append(String(marques.get(i, "")))
		detail.store_line(";".join(champs))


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
	t += "FPS %d  image %.1f ms  logique %s  physique (pire/s) %s\n" % [Engine.get_frames_per_second(), e[0], _ms(e[1]), _ms(e[2])]
	t += "Rendu CPU %s  GPU %s\n" % [_ms(e[3]), _ms(e[4])]
	t += "Appels de dessin %d  primitives %d  VRAM %.0f Mo\n" % [e[5], e[6], e[7]]
	t += "F4 : %s" % ("ENREGISTREMENT… (F4 pour arrêter)" if enregistre else "enregistrer une mesure (CSV)")
	if coureur != null or _parcours_texte != "":
		t += "\n" + _texte_parcours()
	return t


static func _ms(v: float) -> String:
	return "indisponible" if v <= 0.0 else "%.2f ms" % v


## Commit : fichier res://commit.txt (écrit par la CI avant l'export), sinon git s'il est là, sinon « inconnu ».
## Mesure par parcours (« -- --parcours ») : depuis le menu, chargement du camp dans l'état de
## mesure, chaque parcours (attente, ATTENTE_AVANT, puis la durée demandée), fichiers, sortie du jeu.
func _parcourir(ids: PackedStringArray, duree: float, hz: float) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if mesure_vr_impossible(OS.get_cmdline_user_args(), infos_systeme().mode == "VR"):
		await _renoncer_sans_casque()
		return
	var demarrage := Time.get_ticks_msec() / 1000.0
	passer_en_plein_ecran(OS.get_cmdline_user_args())
	Jeu.nouvelle_partie()
	Jeu.sauvegarde_active = false
	for d in ParcoursMesure.DRAPEAUX:
		Jeu.etat.definir_drapeau(d)
	for i in ParcoursMesure.INDICES:
		Jeu.etat.ajouter_indice(i)
	var chargement_camp := -1.0
	var scene := get_tree().current_scene
	if scene == null or scene.get("joueur") == null:
		# Comme « Continuer » au menu principal ; à défaut (scène inattendue), chargement direct.
		var t0 := Time.get_ticks_usec()
		if scene != null and scene.has_method("_lancer"):
			scene.call("_lancer")
		else:
			get_tree().change_scene_to_file("res://scenes/camp/camp_c01.tscn")
		scene = await _nouvelle_scene(scene.get_instance_id() if scene else 0)
		chargement_camp = (Time.get_ticks_usec() - t0) / 1000000.0
	var note_hz := _regler_frequence(hz)
	panneau.visible = true
	var resultats: Array[Dictionary] = []
	var lignes := PackedStringArray()
	var lignes_audit := PackedStringArray()
	var horo := Time.get_datetime_string_from_system().replace(":", "-")
	var dossier := "%s/parcours_%s" % [DOSSIER, horo]
	DirAccess.make_dir_recursive_absolute(dossier)
	for n in ids.size():
		var id := ids[n]
		var nom: String = ParcoursMesure.PARCOURS[id].nom
		coureur = CoureurParcours.new()
		coureur.recharger = _recharger_camp
		coureur.passage.connect(marquer)
		add_child(coureur)
		coureur.preparer(get_tree().current_scene, id, duree)
		_parcours_texte = "Parcours « %s » (%d sur %d)" % [nom, n + 1, ids.size()]
		await _attendre_hors_pause(ParcoursMesure.ATTENTE_AVANT)
		_chargements.clear()
		_pauses = 0.0
		commencer("Parcours " + nom)
		coureur.lancer()
		await coureur.termine
		enregistre = false
		var infos := infos_systeme()
		var r := ParcoursMesure.resumer(_echantillons, infos.hz)
		var p := ParcoursMesure.passages(_echantillons, _evenements)
		var c := ParcoursMesure.chargements(_chargements)
		resultats.append({"nom": nom, "resume": r, "pauses": _pauses, "passages": p, "chargements": c})
		lignes.append(ParcoursMesure.ligne(infos, nom, r, _pauses, p, c))
		lignes_audit.append(ligne_resume(infos, "Parcours " + nom, resumer(_echantillons, infos.hz)))
		_ecrire_detail("%s/detail_%s.csv" % [dossier, id])
		print("Diagnostic : ", lignes[-1])
		coureur.queue_free()
		coureur = null
	var infos := infos_systeme()
	infos.merge(materiel())
	infos.date = Time.get_datetime_string_from_system(false, true)
	infos.demarrage = demarrage
	infos.chargement_camp = chargement_camp
	infos.frequence_note = note_hz
	_ecrire_texte("%s/parcours.csv" % dossier, ParcoursMesure.ENTETE + "\n" + "\n".join(lignes))
	_ecrire_texte("%s/mesures_audit.csv" % dossier, ENTETE_RESUME + "\n" + "\n".join(lignes_audit))
	_ecrire_texte("%s/rapport.txt" % dossier, ParcoursMesure.rapport(infos, resultats))
	print("Diagnostic : parcours écrits dans ", ProjectSettings.globalize_path(dossier))
	_parcours_texte = "Mesure terminée : le jeu se ferme."
	_maj_panneau_vr(true)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()


## Vrai si la mesure VR est demandée (« --vr ») alors que le jeu n'est pas dans le casque : runtime
## OpenXR absent ou non démarré (Link coupé, casque en veille, autre runtime actif).
static func mesure_vr_impossible(args: PackedStringArray, en_vr: bool) -> bool:
	return args.has("--vr") and not en_vr


## Mesure VR impossible : avertissement à l'écran et dans la console, note dans user://diagnostic/
## (vr_non_detecte_<date>.txt, avec le matériel et le mode vus par le jeu), puis sortie du jeu.
## Rien n'est écrit dans un dossier parcours_<date> : aucun chiffre ne peut passer pour une mesure VR.
func _renoncer_sans_casque(attente := ATTENTE_SANS_CASQUE, quitter := true) -> String:
	var texte := TEXTE_SANS_CASQUE % roundi(attente)
	# Voile sombre sur tout l'écran (le menu reste derrière), texte centré par-dessus.
	var avis := ColorRect.new()
	avis.name = "AvisSansCasque"
	avis.color = Color(0.0, 0.0, 0.0, 0.85)
	avis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avis.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var etiquette := Label.new()
	etiquette.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	etiquette.grow_horizontal = Control.GROW_DIRECTION_BOTH
	etiquette.grow_vertical = Control.GROW_DIRECTION_BOTH
	etiquette.add_theme_font_size_override("font_size", 26)
	etiquette.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	etiquette.text = texte
	avis.add_child(etiquette)
	add_child(avis)
	var infos := infos_systeme()
	infos.merge(materiel())
	var note := "Mesure VR annulée le %s : casque non détecté (mode %s, runtime %s).\nMatériel : GPU %s ; CPU %s ; %s\nMoteur : %s, %s\n\n%s" % [
		Time.get_datetime_string_from_system(false, true), infos.mode, infos.runtime, infos.gpu, infos.cpu,
		infos.os, infos.godot, infos.api, texte]
	DirAccess.make_dir_recursive_absolute(DOSSIER)
	var chemin := "%s/vr_non_detecte_%s.txt" % [DOSSIER, Time.get_datetime_string_from_system().replace(":", "-")]
	_ecrire_texte(chemin, note)
	print("Diagnostic : ", texte.replace("\n\n", "\n"))
	await get_tree().create_timer(attente, true).timeout
	avis.queue_free()
	if quitter:
		get_tree().quit()
	return chemin


## Mesure PC en plein écran, comme on joue (les options enregistrées ne changent pas) ; pas en VR,
## ni sans fenêtre, ni avec « --fenetre ». Vrai si la fenêtre est passée en plein écran.
func passer_en_plein_ecran(args: PackedStringArray) -> bool:
	if args.has("--fenetre") or get_viewport().use_xr or DisplayServer.get_name() == "headless":
		return false
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	return true


## Attend dt secondes de jeu non mis en pause (le casque retiré suspend l'attente).
func _attendre_hors_pause(dt: float) -> void:
	var reste := dt
	while reste > 0.0:
		await get_tree().process_frame
		if not get_tree().paused:
			reste -= get_process_delta_time()


## Attend qu'une autre scène que celle d'identifiant id_avant soit prête ; la renvoie.
func _nouvelle_scene(id_avant: int) -> Node:
	for i in 3600:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s != null and s.get_instance_id() != id_avant and s.is_node_ready():
			return s
	return get_tree().current_scene


## « Sauvegarder et revenir au menu » puis « Continuer » (le code du jeu), chargements chronométrés.
func _recharger_camp() -> void:
	var camp := get_tree().current_scene
	var t0 := Time.get_ticks_usec()
	camp.call("_sur_choix_menu", "menu")
	var menu := await _nouvelle_scene(camp.get_instance_id())
	_chargements.append({"nom": "menu principal", "duree": (Time.get_ticks_usec() - t0) / 1000000.0})
	await get_tree().create_timer(ParcoursMesure.ATTENTE_MENU).timeout
	var t1 := Time.get_ticks_usec()
	if menu.has_method("_lancer"):
		menu.call("_lancer")
	else:
		get_tree().change_scene_to_file("res://scenes/camp/camp_c01.tscn")
	await _nouvelle_scene(menu.get_instance_id())
	_chargements.append({"nom": "camp", "duree": (Time.get_ticks_usec() - t1) / 1000000.0})


## « --hz=72 » : demande cette fréquence au casque si le runtime la propose ; note pour le rapport.
func _regler_frequence(hz: float) -> String:
	if hz <= 0.0:
		return ""
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr == null or not xr.is_initialized():
		return " (%d Hz demandés : pas de casque)" % roundi(hz)
	var dispo: Array = xr.get_available_display_refresh_rates()
	for f in dispo:
		if absf(float(f) - hz) < 0.5:
			xr.display_refresh_rate = float(f)
			return " (%d Hz demandés)" % roundi(hz)
	return " (%d Hz demandés, non proposés par le runtime : %s)" % [roundi(hz), str(dispo)]


## Matériel et réglages, pour le rapport (rien n'est deviné : ce que Godot ne donne pas est « ? »).
func materiel() -> Dictionary:
	var m := {}
	m.gpu = "%s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()]
	var pilote := OS.get_video_adapter_driver_info()
	if not pilote.is_empty():
		m.gpu += ", pilote " + " ".join(pilote)
	m.api = "%s %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()]
	m.cpu = "%s (%d fils)" % [OS.get_processor_name(), OS.get_processor_count()]
	var memoire := OS.get_memory_info()
	m.ram_totale = ("%.1f Go" % (float(memoire.get("physical", -1)) / 1073741824.0)).replace(".", ",") if memoire.get("physical", -1) > 0 else "?"
	m.os = "%s %s" % [OS.get_name(), OS.get_version()]
	m.godot = Engine.get_version_info().string
	var xr := XRServer.find_interface("OpenXR")
	if xr != null and xr.is_initialized() and get_viewport().use_xr:
		m.fenetre = "casque"
		var sys: Dictionary = xr.get_system_info()
		var champs := PackedStringArray()
		for k in sys:
			champs.append("%s = %s" % [k, sys[k]])
		m.casque = ", ".join(champs) if not champs.is_empty() else "non communiqué par le runtime"
	else:
		var plein := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		var synchro := {DisplayServer.VSYNC_DISABLED: "désactivée", DisplayServer.VSYNC_ENABLED: "activée",
			DisplayServer.VSYNC_ADAPTIVE: "adaptative", DisplayServer.VSYNC_MAILBOX: "boîte aux lettres"}
		m.fenetre = "%s, écran %s, synchro verticale %s" % ["plein écran" if plein else "fenêtre",
			"%dx%d" % [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
			synchro.get(DisplayServer.window_get_vsync_mode(), "?")]
	var vp := get_viewport()
	var msaa := ["non", "2x", "4x", "8x"]
	var r: Reglages = Jeu.reglages
	m.reglages = "MSAA 3D %s, anticrénelage d'écran %s, échelle 3D %.2f (mode %d), forêt %s, taille des textes %d %%" % [
		msaa[clampi(vp.msaa_3d, 0, 3)], "oui" if vp.screen_space_aa != Viewport.SCREEN_SPACE_AA_DISABLED else "non",
		vp.scaling_3d_scale, vp.scaling_3d_mode,
		"en un seul bloc" if OS.get_cmdline_user_args().has("--foret=bloc") else "en cellules de 64 m",
		int(r.valeurs.get("taille_textes", 100))]
	if m.fenetre == "casque":
		m.reglages += ", déplacement %s, vignette %s, jeu %s" % [r.valeurs.get("vr_deplacement", "?"),
			str(r.valeurs.get("vr_vignette", "?")), r.valeurs.get("vr_position", "?")]
	return m


static func _ecrire_texte(chemin: String, texte: String) -> void:
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f:
		f.store_string(texte + "\n")


## Panneau dans le casque pendant un parcours (l'interface 2D n'y apparaît pas) : parcours, temps
## restant, consigne. Recréé après un rechargement (il part avec l'ancienne caméra).
func _maj_panneau_vr(forcer := false) -> void:
	if not forcer and Engine.get_process_frames() % 15 != 0:
		return
	var scene := get_tree().current_scene
	var joueur: Node = scene.get("joueur") if scene else null
	var camera: Node3D = joueur.get_node_or_null("XROrigin3D/XRCamera3D") as Node3D if joueur else null
	if camera != null:
		afficher_dans_le_casque(camera, _texte_parcours())


## Texte de mesure sous le regard, sur la caméra du casque donnée (bas du champ, petit, sur plaque).
func afficher_dans_le_casque(camera: Node3D, texte: String) -> void:
	if not is_instance_valid(_panneau_vr) or _panneau_vr.get_parent() != camera:
		_panneau_vr = PanneauTexteVR.new()
		_panneau_vr.preparer("MesureVR", 28, 1000, 0.0012, 20)
		_panneau_vr.position = Vector3(0, -0.5, -1.4)
		camera.add_child(_panneau_vr)
	_panneau_vr.text = texte


func _texte_parcours() -> String:
	if coureur == null or not coureur.en_cours:
		return _parcours_texte
	var reste := maxi(0, ceili(coureur.duree - coureur.temps))
	var vr := coureur.scene != null and coureur.scene.get("joueur") is JoueurVR
	return "%s : encore %d min %02d s\nNe touchez à rien ; %s met la mesure en pause." % [_parcours_texte, reste / 60, reste % 60,
		"retirer le casque" if vr else "Échap"]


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
	return ParcoursMesure.centile(valeurs, p)


## Résumé d'une série d'échantillons [t, image, logique, physique, rendu_cpu, rendu_gpu, appels, primitives, vram].
## CPU = logique + rendu CPU, quand les deux sont connus.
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
		if s[4] > 0.0 and s[2] >= 0.0:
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
		"%d images, CPU = logique + rendu CPU sans l'attente de l'écran (v38), images perdues = images > 1,5 période vues par le jeu, rendu %s" % [r.images, i.rendu],
	])
	return ";".join(champs)


static func _val(v: float) -> String:
	return "indisponible" if v < 0.0 else "%.2f" % v
