class_name PanneauTexteVR
extends Label3D
## Texte affiché dans le casque, avec une plaque sombre derrière pour rester lisible sur un décor clair
## (ciel, mur blanchi). Réglages d'accessibilité (doc 05) : « taille des textes » agrandit les lettres
## sans élargir le panneau (moins de mots par ligne, il tient toujours dans le regard) ; « textes sur
## fond sombre » rend la plaque presque opaque. Fixé devant la caméra du casque par celui qui le crée.
## VR non testée en casque : tailles calculées (environ 2° de hauteur de lettre à la distance prévue).

const OPACITE_FOND := 0.7
const OPACITE_FOND_CONTRASTE := 0.94
const COULEUR_FOND := Color(0.05, 0.045, 0.035)
## Marge de la plaque autour du texte (m).
const MARGE := 0.025

## Taille des lettres à 100 % (pixels de police).
var taille_base := 40
## Facteur du réglage « taille des textes » (1, 1,25 ou 1,5).
var echelle := 1.0:
	set = regler_echelle
var contraste := false:
	set = regler_contraste
## Texte aligné à gauche, le bloc centré sur la position d'après la largeur réelle du texte.
var bloc_centre := false
## Bloc de largeur fixe (width) : il ne bouge pas quand le texte change (carnet qu'on fait défiler).
var largeur_fixe := false

var _fond: MeshInstance3D
var _materiau_fond: StandardMaterial3D
var _boite := AABB()


## largeur : largeur du panneau en pixels de police ; priorite : ordre de dessin (la plaque juste avant).
func preparer(nom: String, taille: int, largeur: int, pixel: float, priorite: int, gauche := false) -> PanneauTexteVR:
	name = nom
	taille_base = taille
	width = largeur
	pixel_size = pixel
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if gauche else HORIZONTAL_ALIGNMENT_CENTER
	bloc_centre = gauche
	no_depth_test = true
	double_sided = true
	render_priority = priorite
	_creer_fond()
	regler_echelle(echelle)
	return self


func regler_echelle(e: float) -> void:
	echelle = maxf(e, 0.5)
	font_size = roundi(taille_base * echelle)
	outline_size = maxi(4, roundi(font_size * 0.22))
	offset = Vector2(-width * 0.5, 0) if bloc_centre or largeur_fixe else Vector2.ZERO


func regler_contraste(c: bool) -> void:
	contraste = c
	if _materiau_fond:
		_materiau_fond.albedo_color = Color(COULEUR_FOND, OPACITE_FOND_CONTRASTE if c else OPACITE_FOND)
	# Sur fond presque opaque, le contour n'est plus utile : lettres plus nettes.
	outline_modulate = Color(0, 0, 0, 0.4 if c else 1.0)


## Taille de la plaque (m), pour les tests : zéro tant que le texte n'est pas affiché.
func taille_fond() -> Vector2:
	if _fond == null or not _fond.visible:
		return Vector2.ZERO
	return (_fond.mesh as QuadMesh).size


func _creer_fond() -> void:
	if _fond:
		return
	_materiau_fond = StandardMaterial3D.new()
	_materiau_fond.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materiau_fond.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materiau_fond.no_depth_test = true
	_materiau_fond.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materiau_fond.render_priority = render_priority - 1
	_fond = MeshInstance3D.new()
	_fond.name = "Fond"
	_fond.mesh = QuadMesh.new()
	_fond.material_override = _materiau_fond
	_fond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fond.visible = false
	add_child(_fond)
	regler_contraste(contraste)


## La plaque suit la boîte du texte (calculée par le moteur une image après chaque changement) ; un
## bloc aligné à gauche est recentré d'après sa largeur réelle (des lignes courtes partiraient sinon
## du bord gauche du panneau).
func _process(_delta: float) -> void:
	if _fond == null:
		return
	var b := get_aabb()
	if bloc_centre and not largeur_fixe and b.size.x > 0.0:
		var voulu := -roundf(b.size.x / pixel_size * 0.5)
		if absf(offset.x - voulu) > 1.0:
			offset.x = voulu
			return
	_fond.visible = visible and text != "" and b.size.x > 0.0
	if b.is_equal_approx(_boite):
		return
	_boite = b
	var largeur := width * pixel_size if largeur_fixe else b.size.x
	var centre_x := 0.0 if largeur_fixe else b.get_center().x
	(_fond.mesh as QuadMesh).size = Vector2(largeur + 2.0 * MARGE, b.size.y + 2.0 * MARGE)
	_fond.position = Vector3(centre_x, b.get_center().y, -0.004)


## Coupe un texte en lignes qui tiennent dans largeur (pixels de police), comme le fera le panneau :
## sert à faire défiler un long texte (carnet) ligne par ligne.
static func couper(texte: String, taille: int, largeur: float) -> PackedStringArray:
	var police := ThemeDB.fallback_font
	var lignes := PackedStringArray()
	for paragraphe in texte.split("\n"):
		var courante := ""
		for mot in paragraphe.split(" ", false):
			var essai := mot if courante == "" else courante + " " + mot
			if courante != "" and police.get_string_size(essai, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > largeur:
				lignes.append(courante)
				courante = mot
			else:
				courante = essai
		lignes.append(courante)
	return lignes


## Le panneau 3D (Label3D) saute les lignes vides : on y met un caractère invisible (U+FEFF) pour garder
## l'espace entre deux paragraphes.
static func garder_lignes_vides(texte: String) -> String:
	var lignes := texte.split("\n")
	for i in lignes.size():
		if lignes[i].strip_edges() == "":
			lignes[i] = "\uFEFF"
	return "\n".join(lignes)


## Texte sans balises BBCode ([b], [i]...) : le panneau 3D les écrirait telles quelles.
static func sans_balises(texte: String) -> String:
	var re := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return re.sub(texte, "", true)
