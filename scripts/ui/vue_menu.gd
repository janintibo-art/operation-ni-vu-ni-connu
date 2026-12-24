class_name VueMenu
extends Node
## Affiche un MenuListe : boutons au centre de l'écran sur PC (souris, clavier, manette),
## panneau de texte devant le regard en VR (stick droit haut/bas = choisir, gauche/droite = régler,
## gâchette = valider, B / Y = retour). Fonctionne aussi pendant la pause du jeu. Un petit tic quand la
## sélection bouge ou qu'un réglage change, un « toc » quand on valide (bus des bruitages).

signal choisi(id: String)
signal retour

const SEUIL_STICK := 0.6

var liste: MenuListe
var ouvert := false
## VR : caméra qui porte le panneau et manette droite qui le commande.
var camera_vr: Node3D = null
var manette_vr: XRController3D = null

var _calque: CanvasLayer
var _boite: VBoxContainer
var _titre: Label
var _panneau_vr: Label3D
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
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.1, 0.08, 0.92)
	style.border_color = Color(0.62, 0.52, 0.36)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(28)
	cadre.add_theme_stylebox_override("panel", style)
	centre.add_child(cadre)
	_boite = VBoxContainer.new()
	_boite.add_theme_constant_override("separation", 10)
	_boite.custom_minimum_size = Vector2(520, 0)
	cadre.add_child(_boite)
	_titre = Label.new()
	_titre.name = "Titre"
	_titre.add_theme_font_size_override("font_size", 30)
	_titre.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_boite.add_child(_titre)


func ouvrir(l: MenuListe) -> void:
	liste = l
	ouvert = true
	if not liste.change.is_connected(_rafraichir):
		liste.change.connect(_rafraichir)
	if camera_vr:
		_ouvrir_vr()
	else:
		_ouvrir_pc()


func fermer() -> void:
	ouvert = false
	_calque.visible = false
	if _panneau_vr:
		_panneau_vr.visible = false


func _ouvrir_pc() -> void:
	for b in _boutons:
		b.queue_free()
	_boutons.clear()
	_titre.text = liste.titre
	for i in liste.entrees.size():
		var b := Button.new()
		b.name = "Entree_%s" % liste.entrees[i].id.replace(":", "_")
		b.add_theme_font_size_override("font_size", 22)
		b.custom_minimum_size = Vector2(0, 46)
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
		_panneau_vr = Label3D.new()
		_panneau_vr.name = "MenuVR"
		_panneau_vr.position = Vector3(0, -0.1, -1.2)
		_panneau_vr.font_size = 44
		_panneau_vr.pixel_size = 0.0012
		_panneau_vr.outline_size = 12
		_panneau_vr.width = 1100
		_panneau_vr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panneau_vr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Aligné à gauche, le texte partirait du centre du regard : on recentre le bloc (en pixels).
		_panneau_vr.offset = Vector2(-550, 0)
		_panneau_vr.no_depth_test = true
		_panneau_vr.render_priority = 10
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
		_panneau_vr.text = liste.en_texte() + "\n\n(stick : choisir et régler,\ngâchette : valider, %s : retour)" % retour_vr
	for i in _boutons.size():
		_boutons[i].text = liste.texte(i)


func _bip(id: String) -> void:
	if _son and _son.is_inside_tree():
		_son.stream = BanqueSons.flux(id)
		_son.play()


func _sur_bouton(i: int) -> void:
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


func _unhandled_input(e: InputEvent) -> void:
	if ouvert and camera_vr == null and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		retour.emit()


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
	var gachette := manette_vr.is_button_pressed("trigger_click")
	var b := manette_vr.is_button_pressed("by_button")
	if _boutons_arme:
		if gachette:
			_boutons_arme = false
			_bip("ui_valider")
			var id := liste.valider()
			_rafraichir()
			if id != "":
				choisi.emit(id)
		elif b:
			_boutons_arme = false
			retour.emit()
	elif not gachette and not b:
		_boutons_arme = true
