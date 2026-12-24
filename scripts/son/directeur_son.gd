class_name DirecteurSon
extends Node
## Le son d'un niveau jouable (créé par niveau.gd, qui lui donne le joueur et la zone de la base) :
## - l'ambiance du lieu (dehors, sous un toit, la Taupinière), en fondu enchaîné quand on change de lieu ;
## - les pas du joueur (corps déplacé au clavier, à la manette ou au stick de la VR), plancher ou gravier ;
## - le bruit des objets qu'il utilise (Jeu.interaction), de ce qu'il prend et pose, des passages ;
## - les conversations : petit son à chaque réplique et à chaque réponse surlignée, et le bruit qu'une
##   réplique demande (clé « son » des dialogues : tampon, punaise...) ;
## - les indices notés (désactivable : réglage « son des notifications ») et les fins de mission.
## Rien n'est indispensable : tout ce que le son signale est aussi écrit à l'écran.

## Tous les combien (s) on regarde où est le joueur.
const PERIODE_LIEU := 0.3
## Durée du fondu enchaîné entre deux ambiances (s).
const FONDU := 1.5
## Un plafond à moins de HAUTEUR_TOIT au-dessus du joueur : il est sous un toit.
const HAUTEUR_TOIT := 8.0
const VOIX_2D := 6
const VOIX_3D := 6
## Sons joués récemment (tests et diagnostic), du plus ancien au plus récent.
const TAILLE_HISTORIQUE := 24

var joueur: Node3D
## Zone de la Taupinière (même zone que l'éclairage de la base).
var zone_base: Area3D
## Lieu d'écoute courant (« dehors », « dedans », « base »).
var lieu := ""
var historique: Array[String] = []

var _ambiances := {}
var _gains := {}
var _fondu: Tween
var _voix_2d: Array[AudioStreamPlayer] = []
var _voix_3d: Array[AudioStreamPlayer3D] = []
var _prochaine_2d := 0
var _prochaine_3d := 0
var _foulee := Foulee.new(1.1)
var _hasard := RandomNumberGenerator.new()
var _minuteur := 0.0
var _ligne := ""
var _ligne_avait_des_choix := false
var _selection := 0
var _en_main := ""


func _init() -> void:
	name = "DirecteurSon"
	# L'ambiance continue pendant la pause.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_hasard.seed = 47
	for l: String in BanqueSons.AMBIANCE_DU_LIEU:
		var a := AudioStreamPlayer.new()
		a.name = "Ambiance_" + l
		a.stream = BanqueSons.flux(BanqueSons.AMBIANCE_DU_LIEU[l])
		a.bus = BanqueSons.BUS_AMBIANCE
		a.volume_db = linear_to_db(0.0001)
		add_child(a)
		_ambiances[l] = a
		_gains[l] = 0.0
	for i in VOIX_2D:
		var v := AudioStreamPlayer.new()
		v.name = "Voix2D_%d" % i
		v.bus = BanqueSons.BUS_EFFETS
		add_child(v)
		_voix_2d.append(v)
	for i in VOIX_3D:
		var v := AudioStreamPlayer3D.new()
		v.name = "Voix3D_%d" % i
		v.bus = BanqueSons.BUS_EFFETS
		# 0 dB à 1,5 m, puis l'inverse de la distance ; jamais plus fort que 0 dB tout près.
		v.unit_size = 1.5
		v.max_db = 0.0
		v.max_distance = 30.0
		add_child(v)
		_voix_3d.append(v)
	Jeu.indice_note.connect(_sur_indice)
	Jeu.conversation_change.connect(_sur_conversation)
	Jeu.interaction.connect(_sur_interaction)
	Jeu.en_main_change.connect(_sur_en_main)
	Jeu.passage_demande.connect(_sur_passage)
	Jeu.fin_annoncee.connect(_sur_fin)
	_en_main = Jeu.en_main
	changer_de_lieu(lieu_actuel(), true)
	for l: String in _ambiances:
		if _ambiances[l].stream != null:
			_ambiances[l].play()


func _process(delta: float) -> void:
	_minuteur -= delta
	if _minuteur <= 0.0:
		_minuteur = PERIODE_LIEU
		var l := lieu_actuel()
		if l != lieu:
			changer_de_lieu(l)


func _physics_process(_delta: float) -> void:
	if joueur == null or not is_instance_valid(joueur) or get_tree().paused:
		return
	var corps := joueur as CharacterBody3D
	if _foulee.avancer(joueur.global_position, corps == null or corps.is_on_floor()):
		var sol := BanqueSons.sol(lieu if lieu != "" else "dehors")
		jouer(BanqueSons.pas(sol, _hasard.randi()), _hasard.randf_range(-2.0, 0.0), _hasard.randf_range(0.93, 1.07))


## Où est le joueur : dans la Taupinière, sous un toit, ou dehors.
func lieu_actuel() -> String:
	if joueur == null or not is_instance_valid(joueur) or not joueur.is_inside_tree():
		return "dehors"
	var dans_la_base := zone_base != null and is_instance_valid(zone_base) and zone_base.overlaps_body(joueur)
	return BanqueSons.lieu(dans_la_base, sous_un_toit(joueur.global_position))


func sous_un_toit(p: Vector3) -> bool:
	var espace := joueur.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.UP * HAUTEUR_TOIT)
	if joueur is CollisionObject3D:
		q.exclude = [(joueur as CollisionObject3D).get_rid()]
	return not espace.intersect_ray(q).is_empty()


## Passe à l'ambiance d'un lieu (fondu enchaîné, ou tout de suite).
func changer_de_lieu(nouveau: String, tout_de_suite := false) -> void:
	lieu = nouveau
	if _fondu and _fondu.is_valid():
		_fondu.kill()
	_fondu = null if tout_de_suite else create_tween().set_parallel()
	for l: String in _ambiances:
		var cible := 1.0 if l == nouveau else 0.0
		if tout_de_suite:
			_regler_gain(cible, l)
		else:
			_fondu.tween_method(_regler_gain.bind(l), float(_gains[l]), cible, FONDU)


func _regler_gain(g: float, l: String) -> void:
	_gains[l] = g
	_ambiances[l].volume_db = linear_to_db(maxf(g, 0.0001))


func gain_ambiance(l: String) -> float:
	return float(_gains.get(l, 0.0))


## Joue un son sans position (interface, pas du joueur, jingles). Rien si le son n'existe pas.
func jouer(id: String, volume_db := 0.0, hauteur := 1.0) -> void:
	var f := BanqueSons.flux(id)
	if f == null or _voix_2d.is_empty():
		return
	var v := _voix_2d[_prochaine_2d]
	_prochaine_2d = (_prochaine_2d + 1) % _voix_2d.size()
	v.stream = f
	v.volume_db = volume_db
	v.pitch_scale = hauteur
	v.play()
	_noter(id)


## Joue un son à un endroit du monde (objets du décor).
func jouer_a(id: String, position: Vector3) -> void:
	var f := BanqueSons.flux(id)
	if f == null or _voix_3d.is_empty():
		return
	var v := _voix_3d[_prochaine_3d]
	_prochaine_3d = (_prochaine_3d + 1) % _voix_3d.size()
	v.stream = f
	v.global_position = position
	v.pitch_scale = _hasard.randf_range(0.97, 1.03)
	v.play()
	_noter(id)


func _noter(id: String) -> void:
	historique.append(id)
	if historique.size() > TAILLE_HISTORIQUE:
		historique.remove_at(0)


func _sur_indice(id: String) -> void:
	if not Jeu.reglages.valeurs.get("son_notifications", true):
		return
	jouer("preuve" if Jeu.donnees.est_preuve(id) else "indice")


## Une nouvelle réplique : petit son (plus marqué après une réponse choisie) et le bruit qu'elle demande.
## Même réplique, autre réponse surlignée : léger tic.
func _sur_conversation(ligne: Dictionary) -> void:
	if ligne.is_empty():
		_ligne = ""
		_ligne_avait_des_choix = false
		return
	var cle := "%s|%s" % [ligne.get("locuteur", ""), ligne.get("texte", "")]
	if cle == _ligne:
		if Jeu.choix_selectionne != _selection:
			_selection = Jeu.choix_selectionne
			jouer("ui_survol")
		return
	var apres_un_choix := _ligne_avait_des_choix
	_ligne = cle
	_selection = Jeu.choix_selectionne
	_ligne_avait_des_choix = not (ligne.get("choix", []) as Array).is_empty()
	var son := String(ligne.get("son", ""))
	if son != "":
		jouer(son)
	jouer("ui_valider" if apres_un_choix else "ui_suite")


func _sur_interaction(objet: Interactif) -> void:
	var son := BanqueSons.son_objet(objet.id_entite, objet.id_action, objet.id_indice)
	if son != "":
		jouer_a(son, objet.global_position)


func _sur_en_main(id: String) -> void:
	if id != "":
		jouer("prendre")
	elif _en_main != "":
		jouer("poser")
	_en_main = id


func _sur_passage(point: String) -> void:
	jouer("banc" if point == QueteM03.POINT_BANC else "passage_service")


func _sur_fin(id: String) -> void:
	jouer(String(BanqueSons.JINGLE.get(id, "")))
