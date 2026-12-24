class_name BulleVR
extends PanneauTexteVR
## Conversation affichée dans le casque : panneau de texte fixé devant le regard
## (1,3 m, un peu bas), sans mouvement imposé, sur une plaque sombre (PanneauTexteVR).
## Bouton choisi (gâchette ou poignée) = suite ou réponse, stick de la main dominante haut/bas =
## changer de réponse.

## Nom du bouton qui fait avancer la conversation (réglage « VR : bouton pour examiner »).
var nom_bouton := "gâchette"
var _ligne := {}


func _init() -> void:
	preparer("BulleVR", 40, 900, 0.0012, 8, true)
	position = Vector3(0, -0.25, -1.3)
	modulate = Color(1, 0.97, 0.9)
	visible = false


func _ready() -> void:
	Jeu.conversation_change.connect(afficher)


func afficher(l: Dictionary) -> void:
	_ligne = l
	visible = not l.is_empty()
	if visible:
		text = BulleVR.mettre_en_forme(l, Jeu.choix_selectionne, nom_bouton)


func regler_bouton(nom: String) -> void:
	nom_bouton = nom
	if visible:
		afficher(_ligne)


## Une ligne sans locuteur est une didascalie (ex. « (Quelque chose cliquette.) ») : texte seul.
static func mettre_en_forme(l: Dictionary, selection: int, bouton := "gâchette") -> String:
	var qui := String(l.get("locuteur", ""))
	var t := String(l.get("texte", "")) if qui == "" else "%s :\n%s" % [qui, l.get("texte", "")]
	var choix: Array = l.get("choix", [])
	for i in choix.size():
		t += "\n%s %s" % ["▶" if i == selection else "  ", choix[i]]
	if choix.is_empty():
		t += "\n(%s : continuer)" % bouton
	return t
