class_name PanneauConversation
extends PanelContainer
## Affiche la conversation en cours (dialogue ou formulaire P01) en bas de l'écran.
## Commandes : E / A / clic = suite ou réponse surlignée (ou la touche choisie dans les options) ;
## molette ou croix haut/bas = changer de réponse ; touches 1 à 4 = réponse directe ;
## clic sur une réponse ; Échap / Start = interrompre.

var locuteur: Label
var texte: Label
var liste_choix: VBoxContainer
var suite: Label
var _fond: StyleBoxFlat
var _souris_capturee_avant := false


func _init() -> void:
	name = "Conversation"
	visible = false
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -460
	offset_right = 460
	offset_top = -330
	offset_bottom = -170
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	_fond = StyleBoxFlat.new()
	_fond.bg_color = Color(0.1, 0.085, 0.06, 0.92)
	_fond.border_color = Color(0.74, 0.5, 0.33)
	_fond.border_width_top = 3
	_fond.set_corner_radius_all(6)
	_fond.set_content_margin_all(18)
	add_theme_stylebox_override("panel", _fond)
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 8)
	add_child(boite)
	locuteur = Label.new()
	locuteur.name = "Locuteur"
	locuteur.add_theme_font_size_override("font_size", 22)
	locuteur.add_theme_color_override("font_color", Color(0.95, 0.75, 0.45))
	boite.add_child(locuteur)
	texte = Label.new()
	texte.name = "Texte"
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texte.add_theme_font_size_override("font_size", 24)
	boite.add_child(texte)
	liste_choix = VBoxContainer.new()
	liste_choix.name = "Choix"
	boite.add_child(liste_choix)
	suite = Label.new()
	suite.name = "Suite"
	suite.text = ControlesJeu.invite(ControlesJeu.INTERAGIR) + "  continuer"
	suite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	suite.add_theme_font_size_override("font_size", 18)
	suite.modulate = Color(1, 1, 1, 0.7)
	boite.add_child(suite)


func _ready() -> void:
	Jeu.conversation_change.connect(afficher)


func afficher(l: Dictionary) -> void:
	var etait_visible := visible
	visible = not l.is_empty()
	if not visible:
		if etait_visible and _souris_capturee_avant:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not etait_visible:
		_souris_capturee_avant = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	locuteur.text = String(l.get("locuteur", ""))
	# Ligne sans locuteur : didascalie, sans nom au-dessus.
	locuteur.visible = locuteur.text != ""
	texte.text = String(l.get("texte", ""))
	for c in liste_choix.get_children():
		c.queue_free()
	var choix: Array = l.get("choix", [])
	for i in choix.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, choix[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 22)
		b.focus_mode = Control.FOCUS_NONE
		if i == Jeu.choix_selectionne:
			b.text = "▶ " + b.text
			b.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
		b.pressed.connect(func() -> void: Jeu.conversation_choisir(i))
		liste_choix.add_child(b)
	suite.visible = choix.is_empty()
	suite.text = ControlesJeu.invite(ControlesJeu.INTERAGIR) + "  continuer"
	# Souris libre pour cliquer une réponse.
	if not choix.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## « Textes sur fond sombre » : panneau opaque et rappel des touches moins pâle.
func regler_contraste(contraste: bool) -> void:
	_fond.bg_color.a = 1.0 if contraste else 0.92
	suite.modulate = Color(1, 1, 1, 0.95 if contraste else 0.7)


func _input(event: InputEvent) -> void:
	if not visible or not Jeu.en_conversation():
		return
	var traite := true
	if event.is_action_pressed(ControlesJeu.INTERAGIR) and not event is InputEventMouseButton:
		Jeu.conversation_valider()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Jeu.ligne_courante().choix.is_empty():
		Jeu.conversation_valider()
	elif event.is_action_pressed(ControlesJeu.CHOIX_HAUT):
		Jeu.conversation_deplacer(-1)
	elif event.is_action_pressed(ControlesJeu.CHOIX_BAS):
		Jeu.conversation_deplacer(1)
	elif event.is_action_pressed(ControlesJeu.PAUSE):
		Jeu.conversation_interrompre()
	else:
		traite = false
		for n in 4:
			if event.is_action_pressed("choix_%d" % (n + 1)):
				Jeu.conversation_choisir(n)
				traite = true
	if traite:
		get_viewport().set_input_as_handled()
