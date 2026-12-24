class_name BulleVR
extends Label3D
## Conversation affichée dans le casque : panneau de texte fixé devant le regard
## (1,3 m, un peu bas), sans mouvement imposé. Gâchette = suite ou réponse,
## stick droit haut/bas = changer de réponse.

func _init() -> void:
	name = "BulleVR"
	position = Vector3(0, -0.25, -1.3)
	font_size = 40
	pixel_size = 0.0012
	outline_size = 10
	width = 900
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	modulate = Color(1, 0.97, 0.9)
	no_depth_test = true
	visible = false


func _ready() -> void:
	Jeu.conversation_change.connect(afficher)


func afficher(l: Dictionary) -> void:
	visible = not l.is_empty()
	if visible:
		text = BulleVR.mettre_en_forme(l, Jeu.choix_selectionne)


## Une ligne sans locuteur est une didascalie (ex. « (Quelque chose cliquette.) ») : texte seul.
static func mettre_en_forme(l: Dictionary, selection: int) -> String:
	var qui := String(l.get("locuteur", ""))
	var t := String(l.get("texte", "")) if qui == "" else "%s :\n%s" % [qui, l.get("texte", "")]
	var choix: Array = l.get("choix", [])
	for i in choix.size():
		t += "\n%s %s" % ["▶" if i == selection else "  ", choix[i]]
	if choix.is_empty():
		t += "\n(gâchette : continuer)"
	return t
