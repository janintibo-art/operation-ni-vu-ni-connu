class_name VueMenu
extends Node
## Affiche un MenuListe : boutons au centre de l'écran sur PC (souris, clavier, manette),
## panneau de texte devant le regard en VR (stick de la main dominante haut/bas = choisir,
## gauche/droite = régler, gâchette ou poignée = valider, B / Y = retour). Fonctionne aussi pendant la
## pause du jeu. Un petit tic quand la sélection bouge ou qu'un réglage change, un « toc » quand on
## valide (bus des bruitages).
## Les options, leurs rubriques et l'écran des touches s'ouvrent ici (gerer), pour le menu principal
## comme pour la pause. Changer une touche : on choisit l'action, puis on appuie sur la nouvelle touche
## (ou le bouton de manette) ; Échap annule.

signal choisi(id: String)
signal retour

const SEUIL_STICK := 0.6
## Fond des menus : opacité normale et avec le réglage « textes sur fond sombre ».
const OPACITE_CADRE := 0.92
const OPACITE_CADRE_CONTRASTE := 1.0

var liste: MenuListe
var ouvert := false
## VR : caméra qui porte le panneau et manette (main dominante) qui le commande.
var camera_vr: Node3D = null
var manette_vr: XRController3D = null
## Réglages montrés par les options (Jeu.reglages) et ce qu'on appelle après un changement
## (Jeu.reglages_modifies : enregistre et applique).
var reglages: Reglages = null
var enregistrer := Callable()
## Action dont on attend la nouvelle touche (écran des touches), sinon « ».
var attente := ""

var _calque: CanvasLayer
var _boite: VBoxContainer
var _titre: Label
var _style_cadre: StyleBoxFlat
var _panneau_vr: PanneauTexteVR
var _boutons: Array[Button] = []
var _stick_arme := true
var _boutons_arme := true
var _son: AudioStreamPlayer


func _init() -> void:
	name = "VueMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_son = AudioStreamPlayer.new()
	_son.name = "Son"
	_son.bus = BanqueSons.BUS_EFFETS
	add_child(_son)
	_calque = CanvasLayer.new()
	_calque.layer = 50
	_calque.visible = false
	add_child(_calque)
	var voile := ColorRect.new()
	voile.color = Color(0.03, 0.04, 0.05, 0.55)
	voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(voile)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_calque.add_child(centre)
	var cadre := PanelContainer.new()
	_style_cadre = StyleBoxFlat.new()
	_style_cadre.bg_color = Color(0.11, 0.1, 0.08, OPACITE_CADRE)
	_style_cadre.border_color = Color(0.62, 0.52, 0.36)
	_style_cadre.set_border_width_all(2)
	_style_cadre.set_corner_radius_all(6)
	_style_cadre.set_content_margin_all(24)
	cadre.add_theme_stylebox_override("panel", _style_cadre)
	centre.add_child(cadre)
	_boite = VBoxContainer.new()
	_boite.add_theme_constant_override("separation", 6)
	_boite.custom_minimum_size = Vector2(560, 0)
	cadre.add_child(_boite)
	_titre = Label.new()
	_titre.name = "Titre"
	_titre.add_theme_font_size_override("font_size", 28)
	_titre.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_titre.custom_minimum_size = Vector2(560, 0)
	_boite.add_child(_titre)


func ouvrir(l: MenuListe) -> void:
	# Revenir d'un sous-menu remet la sélection sur l'entrée qui l'avait ouvert (pas en y entrant :
	# son « Retour » porte justement l'id du menu d'où l'on vient).
	if liste and liste != l and liste.id_menu != "" and l.id_retour != liste.id_menu:
		var i := l.indice(liste.id_menu)
		if i >= 0 and l.entrees[i].actif:
			l.selection = i
	liste = l
	ouvert = true
	attente = ""
	if not liste.change.is_connected(_rafraichir):
		liste.change.connect(_rafraichir)
	if camera_vr:
		_ouvrir_vr()
	else:
		_ouvrir_pc()


func fermer() -> void:
	ouvert = false
	attente = ""
	_calque.visible = false
	if _panneau_vr:
		_panneau_vr.visible = false


## Ouvre ce qui ne regarde que les menus et les réglages : options, rubriques, touches. Renvoie faux
## si l'id ne s'en occupe pas (la scène s'en charge alors).
func gerer(id: String) -> bool:
	var sous := MenuListe.sous_menu(id, reglages, camera_vr != null) if reglages else null
	if sous:
		if sous.reglages and enregistrer.is_valid():
			sous.reglage_change.connect(enregistrer)
		ouvrir(sous)
		return true
	if id.begins_with("touche:") and reglages:
		attendre_touche(id.trim_prefix("touche:"))
		return true
	if id == "touches_origine" and reglages:
		reglages.touches = {}
		_appliquer_touches()
		_rouvrir_touches("Touches d'origine rétablies.")
		return true
	return false


## Écran des touches : la prochaine touche (ou le bouton de manette) ira à cette action.
func attendre_touche(action: String) -> void:
	attente = action
	liste.message = "Appuyez sur la nouvelle touche pour « %s ».\n(Échap : annuler)" % ControlesJeu.LIBELLES.get(action, action)
	_rafraichir()


## Nouvelle touche reçue (ou Échap) pendant l'attente : on l'enregistre, ou on dit pourquoi pas.
func recevoir_touche(e: InputEvent) -> void:
	var action := attente
	attente = ""
	if e is InputEventKey and ((e as InputEventKey).physical_keycode == KEY_ESCAPE or (e as InputEventKey).keycode == KEY_ESCAPE):
		_rouvrir_touches("Touche inchangée.")
		return
	var refus := ControlesJeu.motif_refus(action, e)
	if refus != "":
		_rouvrir_touches(refus)
		return
	reglages.touches = ControlesJeu.reaffecter(reglages.touches, action, e)
	_appliquer_touches()
	var quoi := ControlesJeu.nom_touche(ControlesJeu.touche_principale(action)) if e is InputEventKey \
		else ControlesJeu.nom_bouton(ControlesJeu.bouton(action))
	_rouvrir_touches("« %s » : %s." % [ControlesJeu.LIBELLES.get(action, action), quoi])


func _appliquer_touches() -> void:
	if enregistrer.is_valid():
		enregistrer.call()
	else:
		ControlesJeu.appliquer(reglages.touches)


func _rouvrir_touches(message: String) -> void:
	var selection := liste.selection if liste else 0
	var t := MenuListe.touches()
	t.id_menu = "touches"
	t.message = message
	t.selection = clampi(selection, 0, t.entrees.size() - 1)
	liste = null
	ouvrir(t)


func _input(e: InputEvent) -> void:
	if attente == "" or not ouvert:
		return
	# La souris (dont le clic qui a choisi l'action) et les sticks ne comptent pas.
	if not (e is InputEventKey or e is InputEventJoypadButton) or not e.is_pressed() or e.is_echo():
		return
	get_viewport().set_input_as_handled()
	recevoir_touche(e)


## Fond plus opaque (réglage « textes sur fond sombre ») et taille du panneau VR.
func appliquer_reglages(echelle: float, contraste: bool) -> void:
	if _style_cadre:
		_style_cadre.bg_color.a = OPACITE_CADRE_CONTRASTE if contraste else OPACITE_CADRE
	if _panneau_vr:
		_panneau_vr.echelle = echelle
		_panneau_vr.contraste = contraste


func _ouvrir_pc() -> void:
	for b in _boutons:
		b.queue_free()
	_boutons.clear()
	for i in liste.entrees.size():
		var b := Button.new()
		b.name = "Entree_%s" % liste.entrees[i].id.replace(":", "_")
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size = Vector2(0, 40)
		b.disabled = not liste.entrees[i].actif
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_sur_bouton.bind(i))
		b.gui_input.connect(_sur_entree_bouton.bind(i))
		b.focus_entered.connect(func() -> void:
			if liste.selection != i:
				_bip("ui_survol")
			liste.selection = i)
		_boite.add_child(b)
		_boutons.append(b)
	_calque.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rafraichir()
	if liste.selection < _boutons.size():
		_boutons[liste.selection].grab_focus.call_deferred()


func _ouvrir_vr() -> void:
	if _panneau_vr == null:
		# Aligné à gauche, centré sur le regard ; plaque sombre derrière (PanneauTexteVR).
		_panneau_vr = PanneauTexteVR.new().preparer("MenuVR", 44, 1100, 0.0012, 10, true)
		_panneau_vr.position = Vector3(0, -0.1, -1.2)
		if reglages:
			_panneau_vr.echelle = Reglages.echelle_vr(reglages.valeurs.taille_textes)
			_panneau_vr.contraste = reglages.valeurs.contraste
		camera_vr.add_child(_panneau_vr)
	_panneau_vr.visible = true
	_stick_arme = false
	_boutons_arme = false
	_rafraichir()


func _rafraichir() -> void:
	if liste == null:
		return
	if _panneau_vr and _panneau_vr.visible:
		# Le bouton du haut s'appelle B à droite et Y à gauche (main dominante gauche).
		var retour_vr := "Y" if manette_vr and manette_vr.tracker == &"left_hand" else "B"
		var valider := "gâchette"
		if reglages and reglages.valeurs.get("vr_bouton", "") == "grip":
			valider = "poignée"
		_panneau_vr.text = PanneauTexteVR.garder_lignes_vides(liste.en_texte()
			+ "\n\n(stick : choisir et régler,\n%s : valider, %s : retour)" % [valider, retour_vr])
	if _calque.visible:
		_titre.text = liste.titre_complet()
		for i in _boutons.size():
			_boutons[i].text = liste.texte(i)


func _bip(id: String) -> void:
	if _son and _son.is_inside_tree():
		_son.stream = BanqueSons.flux(id)
		_son.play()


func _sur_bouton(i: int) -> void:
	if attente != "":
		return
	liste.selection = i
	_bip("ui_valider")
	var id := liste.valider()
	_rafraichir()
	if id != "":
		choisi.emit(id)


func _sur_entree_bouton(e: InputEvent, i: int) -> void:
	if not liste.entrees[i].has("reglage"):
		return
	var sens := 0
	if e.is_action_pressed("ui_left"):
		sens = -1
	elif e.is_action_pressed("ui_right"):
		sens = 1
	if sens != 0:
		liste.selection = i
		liste.changer_valeur(sens)
		_bip("ui_survol")
		_boutons[i].accept_event()


## Retour en arrière (Échap, B / Y) : l'id de retour du menu, sinon le signal retour.
func revenir() -> void:
	if liste and liste.id_retour != "":
		choisi.emit(liste.id_retour)
	else:
		retour.emit()


func _unhandled_input(e: InputEvent) -> void:
	if ouvert and camera_vr == null and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		revenir()


func _process(_delta: float) -> void:
	if not ouvert or manette_vr == null:
		return
	var s := manette_vr.get_vector2("primary")
	if _stick_arme:
		if absf(s.y) > SEUIL_STICK:
			liste.deplacer(-1 if s.y > 0.0 else 1)
			_bip("ui_survol")
			_stick_arme = false
		elif absf(s.x) > SEUIL_STICK:
			liste.changer_valeur(1 if s.x > 0.0 else -1)
			_bip("ui_survol")
			_stick_arme = false
	elif s.length() < 0.3:
		_stick_arme = true
	# Valider : gâchette ou poignée (au choix du joueur pour examiner ; le menu prend les deux).
	var valider := manette_vr.is_button_pressed("trigger_click") or manette_vr.is_button_pressed("grip_click")
	var b := manette_vr.is_button_pressed("by_button")
	if _boutons_arme:
		if valider:
			_boutons_arme = false
			_bip("ui_valider")
			var id := liste.valider()
			_rafraichir()
			if id != "":
				choisi.emit(id)
		elif b:
			_boutons_arme = false
			revenir()
	elif not valider and not b:
		_boutons_arme = true
