class_name Gestes
extends RefCounted
## Gestes animés par script sur le squelette Mixamo des personnages Meshy.
##
## Les gestes sont décrits dans data/gestes.json : des rotations d'os en degrés,
## exprimées dans le repère du personnage (X vers sa gauche, Y vers le haut,
## Z devant lui), à des instants donnés. Chaque geste part de l'animation Idle
## du modèle (respiration, petits balancements) et y ajoute ces rotations :
## le corps reste vivant pendant le geste et revient sans à-coup à Idle.
##
## Au lieu d'angles, une clé peut donner {"vers": [x, y, z]} : l'os est tourné
## (au plus court) pour pointer dans cette direction du repère du personnage.
## C'est le plus simple pour placer bras et avant-bras.
## Un nom de phalange précédé de « ^ » (ex. « ^RightHandMiddle1 ») donne un angle de pliage
## vers la paume, quel que soit l'axe des os dans le fichier.
## Un nom d'os précédé de « ~ » (ex. « ~RightHandIndex1 ») prend la rotation dans
## les axes propres de l'os (utile pour plier les doigts).
## Une rotation s'applique après celles des os parents : lever le bras emporte
## l'avant-bras et la main, puis l'avant-bras tourne encore de sa propre valeur.
## Les animations ainsi construites vont dans la bibliothèque « gestes » de
## l'AnimationPlayer du modèle (« gestes/regarder_autour », etc.).

const FICHIER := "res://data/gestes.json"
const BIBLIOTHEQUE := "gestes"
const PREFIXE_OS := "mixamorig_"
const IMAGES_PAR_SECONDE := 15.0

static var _catalogue: Dictionary = {}
## Animations déjà construites, par modèle (fichier GLB) et par geste.
static var _cache: Dictionary = {}


## Catalogue complet : { id: { duree, cles: [[t, {os: [x, y, z]}], ...], ... } }.
static func catalogue() -> Dictionary:
	if _catalogue.is_empty():
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(FICHIER)) == OK:
			for k in (json.data as Dictionary).keys():
				if not String(k).begins_with("_"):
					_catalogue[k] = json.data[k]
	return _catalogue


## Ajoute les gestes au lecteur du modèle. Renvoie les noms d'animations créées
## (« gestes/... »). Sans squelette ni Idle, ne fait rien.
static func installer(lecteur: AnimationPlayer, ids: Array = []) -> PackedStringArray:
	var crees := PackedStringArray()
	if lecteur == null or not lecteur.has_animation("Idle"):
		return crees
	var racine := lecteur.get_node_or_null(lecteur.root_node)
	if racine == null:
		return crees
	var squelettes := racine.find_children("*", "Skeleton3D", true, false)
	if squelettes.is_empty():
		return crees
	var squelette: Skeleton3D = squelettes[0]
	var bib: AnimationLibrary
	if lecteur.has_animation_library(BIBLIOTHEQUE):
		bib = lecteur.get_animation_library(BIBLIOTHEQUE)
	else:
		bib = AnimationLibrary.new()
		lecteur.add_animation_library(BIBLIOTHEQUE, bib)
	var cat := catalogue()
	if ids.is_empty():
		ids = cat.keys()
	var idle := lecteur.get_animation("Idle")
	var chemin_squelette := String(racine.get_path_to(squelette))
	var repere := _repere(racine, squelette)
	var echelle := _echelle(racine, squelette)
	for id in ids:
		if not cat.has(id):
			continue
		if not bib.has_animation(id):
			var cle := racine.scene_file_path + "|" + String(id)
			var anim: Animation = _cache.get(cle) if not racine.scene_file_path.is_empty() else null
			if anim == null:
				anim = construire(cat[id], idle, squelette, chemin_squelette, repere, echelle)
				if anim == null:
					continue
				if not racine.scene_file_path.is_empty():
					_cache[cle] = anim
			bib.add_animation(id, anim)
		crees.append(BIBLIOTHEQUE + "/" + id)
	return crees


## Rotation qui passe du repère du personnage (racine du GLB) à celui du squelette.
static func _repere(racine: Node, squelette: Skeleton3D) -> Basis:
	var b := Basis.IDENTITY
	var n: Node = squelette
	while n != null and n != racine:
		if n is Node3D:
			b = (n as Node3D).transform.basis.orthonormalized() * b
		n = n.get_parent()
	return b


## Échelle du squelette par rapport à la racine (les positions d'os sont dans son repère).
static func _echelle(racine: Node, squelette: Skeleton3D) -> float:
	var e := 1.0
	var n: Node = squelette
	while n != null and n != racine:
		if n is Node3D:
			e *= (n as Node3D).transform.basis.get_scale().y
		n = n.get_parent()
	return e


## Construit l'animation d'un geste à partir d'Idle. null si le geste est vide.
static func construire(geste: Dictionary, idle: Animation, squelette: Skeleton3D, chemin_squelette: String, repere: Basis, echelle := 1.0) -> Animation:
	var duree := float(geste.get("duree", 3.0))
	var cles: Array = geste.get("cles", [])
	if cles.is_empty() or duree <= 0.0:
		return null
	var depart := float(geste.get("depart_idle", 0.0))
	var nb := squelette.get_bone_count()
	# Pistes d'Idle par os.
	var pistes_rot := {}
	var pistes_pos := {}
	for t in idle.get_track_count():
		var chemin := String(idle.track_get_path(t))
		var deux := chemin.split(":")
		if deux.size() != 2:
			continue
		var os := squelette.find_bone(deux[1])
		if os < 0:
			continue
		match idle.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				pistes_rot[os] = t
			Animation.TYPE_POSITION_3D:
				pistes_pos[os] = t
	# Os touchés par le geste (au moins une clé).
	var touches := {}
	var touches_locaux := {}
	var touches_vers := {}
	var touches_plies := {}
	for c in cles:
		for nom in (c[1] as Dictionary).keys():
			var local := String(nom).begins_with("~")
			var plie := String(nom).begins_with("^")
			var nu := String(nom).trim_prefix("~").trim_prefix("^")
			var os := squelette.find_bone(PREFIXE_OS + nu)
			if os < 0:
				continue
			var valeur: Variant = (c[1] as Dictionary)[nom]
			if plie:
				touches_plies[os] = nom
			elif valeur is Dictionary and (valeur as Dictionary).has("vers"):
				touches_vers[os] = nom
			elif local:
				touches_locaux[os] = nom
			else:
				touches[os] = nom
	var deplacement_bassin: Array = geste.get("bassin", [])
	var anim := Animation.new()
	anim.length = duree
	anim.loop_mode = Animation.LOOP_NONE
	# Une piste de rotation par os animé dans Idle ou touché par le geste.
	var os_animes := {}
	for os in pistes_rot.keys():
		os_animes[os] = true
	for os in touches.keys():
		os_animes[os] = true
	for os in touches_locaux.keys():
		os_animes[os] = true
	for os in touches_vers.keys():
		os_animes[os] = true
	for os in touches_plies.keys():
		os_animes[os] = true
	var axes_plis := {}
	for os in touches_plies.keys():
		axes_plis[os] = _axe_pli(squelette, os)
	# Direction de chaque os visé : vers son premier enfant, dans ses axes.
	var axe_os := {}
	for os in touches_vers.keys():
		var enfants := squelette.get_bone_children(os)
		axe_os[os] = squelette.get_bone_rest(enfants[0]).origin.normalized() if enfants.size() > 0 else Vector3.UP
	var pistes := {}
	for os in range(nb):
		if os_animes.has(os):
			var p := anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(p, NodePath(chemin_squelette + ":" + squelette.get_bone_name(os)))
			pistes[os] = p
	var pistes_p := {}
	for os in pistes_pos.keys():
		var p := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(p, NodePath(chemin_squelette + ":" + squelette.get_bone_name(os)))
		pistes_p[os] = p
	var hanches := squelette.find_bone(PREFIXE_OS + "Hips")
	var repere_inv := repere.inverse()
	var n_images := int(ceil(duree * IMAGES_PAR_SECONDE))
	for i in range(n_images + 1):
		var t := minf(i / IMAGES_PAR_SECONDE, duree)
		var t_idle := fposmod(depart + t, idle.length)
		# Pose locale d'Idle à cet instant.
		var locales: Array[Quaternion] = []
		locales.resize(nb)
		for os in range(nb):
			if pistes_rot.has(os):
				locales[os] = idle.rotation_track_interpolate(pistes_rot[os], t_idle)
			else:
				locales[os] = squelette.get_bone_rest(os).basis.get_rotation_quaternion()
		var deltas := _deltas(cles, t, touches)
		var deltas_locaux := _deltas(cles, t, touches_locaux)
		var visees := _visees(cles, t, touches_vers)
		var plis := _plis(cles, t, touches_plies)
		# Rotations globales modifiées (les parents passent avant les enfants).
		var globales: Array[Quaternion] = []
		globales.resize(nb)
		var resultat: Array[Quaternion] = []
		resultat.resize(nb)
		for os in range(nb):
			var parent := squelette.get_bone_parent(os)
			var gp := globales[parent] if parent >= 0 else Quaternion.IDENTITY
			var loc := locales[os]
			if deltas.has(os):
				var d_perso: Vector3 = deltas[os]
				var d := Basis.from_euler(d_perso * (PI / 180.0))
				var d_sq := (repere_inv * d * repere).get_rotation_quaternion()
				loc = (gp.inverse() * d_sq * gp * loc).normalized()
			if visees.has(os):
				var cible: Vector3 = (repere_inv * (visees[os][0] as Vector3)).normalized()
				var actuel := ((gp * loc) * (axe_os[os] as Vector3)).normalized()
				if cible.length_squared() > 0.0 and actuel.dot(cible) > -0.999:
					var q := Quaternion(actuel, cible)
					var qw := Quaternion.IDENTITY.slerp(q, float(visees[os][1]))
					loc = (gp.inverse() * qw * gp * loc).normalized()
			if plis.has(os):
				loc = (loc * Quaternion(axes_plis[os], deg_to_rad(float(plis[os])))).normalized()
			if deltas_locaux.has(os):
				var dl: Vector3 = deltas_locaux[os]
				loc = (loc * Basis.from_euler(dl * (PI / 180.0)).get_rotation_quaternion()).normalized()
			resultat[os] = loc
			globales[os] = gp * loc
		for os in pistes.keys():
			anim.rotation_track_insert_key(pistes[os], t, resultat[os])
		for os in pistes_p.keys():
			var pos: Vector3 = idle.position_track_interpolate(pistes_pos[os], t_idle)
			if os == hanches and not deplacement_bassin.is_empty():
				var dp := _interpoler_vecteur(deplacement_bassin, t)
				pos += (repere_inv * dp) / echelle
			anim.position_track_insert_key(pistes_p[os], t, pos)
	return anim


## Rotation (degrés, repère du personnage) de chaque os touché à l'instant t.
static func _deltas(cles: Array, t: float, touches: Dictionary) -> Dictionary:
	var res := {}
	for os in touches.keys():
		var nom: String = touches[os]
		var serie: Array = []
		for c in cles:
			var v: Variant = (c[1] as Dictionary).get(nom, null)
			serie.append([float(c[0]), v if v != null else [0, 0, 0]])
		res[os] = _interpoler_vecteur(serie, t)
	return res


## Angle de pliage (degrés) de chaque doigt touché à l'instant t (0 hors des clés).
static func _plis(cles: Array, t: float, touches: Dictionary) -> Dictionary:
	var res := {}
	for os in touches.keys():
		var nom: String = touches[os]
		var serie: Array = []
		for c in cles:
			var v: Variant = (c[1] as Dictionary).get(nom, 0.0)
			serie.append([float(c[0]), [float(v), 0, 0]])
		res[os] = _interpoler_vecteur(serie, t).x
	return res


## Axe (dans les axes propres de l'os) autour duquel une phalange se plie vers la paume.
## Calculé sur la pose de repos : direction du doigt, largeur de la main (index -> auriculaire)
## et côté (la paume d'une main droite regarde à l'opposé de celle d'une main gauche).
## Indépendant de l'orientation des os choisie par l'outil d'export.
static func _axe_pli(squelette: Skeleton3D, os: int) -> Vector3:
	var nom := squelette.get_bone_name(os)
	var droite := nom.contains("Right")
	var cote := "Right" if droite else "Left"
	var g := squelette.get_bone_global_rest(os)
	var enfants := squelette.get_bone_children(os)
	var bout := squelette.get_bone_global_rest(enfants[0]).origin if enfants.size() > 0 else g.origin + g.basis.y
	var f := (bout - g.origin).normalized()
	var index := squelette.find_bone(PREFIXE_OS + cote + "HandIndex1")
	var auriculaire := squelette.find_bone(PREFIXE_OS + cote + "HandPinky1")
	if index < 0 or auriculaire < 0:
		return Vector3.RIGHT
	var largeur := squelette.get_bone_global_rest(index).origin - squelette.get_bone_global_rest(auriculaire).origin
	var paume := f.cross(largeur).normalized() * (-1.0 if droite else 1.0)
	var axe := f.cross(paume).normalized()
	return (g.basis.orthonormalized().inverse() * axe).normalized()


## Visées « vers » : pour chaque os, [direction voulue (repère du personnage), poids 0-1].
## Le poids vaut 1 aux clés qui donnent une direction et 0 aux autres, lissé entre les deux.
static func _visees(cles: Array, t: float, touches: Dictionary) -> Dictionary:
	var res := {}
	for os in touches.keys():
		var nom: String = touches[os]
		var poids: Array = []
		var dirs: Array = []
		for c in cles:
			var v: Variant = (c[1] as Dictionary).get(nom, null)
			var present := v is Dictionary and (v as Dictionary).has("vers")
			poids.append([float(c[0]), [1.0 if present else 0.0, 0, 0]])
			if present:
				dirs.append([float(c[0]), (v as Dictionary).vers])
		var w := _interpoler_vecteur(poids, t).x
		if w <= 0.0001 or dirs.is_empty():
			continue
		res[os] = [_interpoler_vecteur(dirs, t), w]
	return res


## Interpolation lissée (début et fin en douceur) d'une suite [[t, [x, y, z]], ...].
static func _interpoler_vecteur(serie: Array, t: float) -> Vector3:
	if serie.is_empty():
		return Vector3.ZERO
	var avant: Array = serie[0]
	if t <= float(avant[0]):
		return _vec(avant[1])
	for i in range(1, serie.size()):
		var apres: Array = serie[i]
		if t <= float(apres[0]):
			var t0 := float(avant[0])
			var t1 := float(apres[0])
			var u := 0.0 if t1 <= t0 else (t - t0) / (t1 - t0)
			u = u * u * (3.0 - 2.0 * u)
			return _vec(avant[1]).lerp(_vec(apres[1]), u)
		avant = apres
	return _vec(avant[1])


static func _vec(v: Variant) -> Vector3:
	var a: Array = v
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
