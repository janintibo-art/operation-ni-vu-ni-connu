class_name QueteM02
extends RefCounted
## Mission M02 « Une cave qui n'est pas une cave » (C01), en entier (S06 à S10).
## Comme M01, tout se déduit des drapeaux de l'état : une partie rechargée retrouve la même étape.
##
## M02.10 après M01, parler à Olek -> M02_lancee, mission_active = M02
## M02.20 repérer les trois anomalies du baraquement 6 (étagère numérotée, ventilateur sans fil,
##        photo de la cantine) et lire le poème d'Enzo : facultatif, dans n'importe quel ordre.
##        P02 (trois cadrans + pousser l'étagère) est libre dès M02 lancée -> base_open, CP02A (au B6)
## M02.25 descendre l'escalier caché -> entree_base, CP02A repris au point sûr de la base ;
##        Ada, descendue par la sortie de service, attend dans la salle (PostePnj)
## M02.30 parler à Boulon (Ada s'en mêle, séquence S08) -> parle_boulon_M02
## M02.32 faire le tour de la Taupinière : tableau des missions, coffre, plan, sortie de service
##        (notes du carnet, dans n'importe quel ordre, même avant Boulon ; le tableau des preuves
##        est facultatif). La sortie de service sert ensuite dans les deux sens.
## M02.35 retrouver Ada : elle annonce l'inspection du colonel (fin de S08) -> inspection_proposee ;
##        Kranz et Enzo vont attendre à la porte du baraquement 6 (PostePnj)
## M02.40 ranger le baraquement 6 (S09) : carnet de service sur le bureau, tasse sur la table,
##        couverture pliée sur le lit 6-2 ; prendre l'objet, puis le poser sur la zone qui porte son
##        étiquette (range_service_book, range_cup, range_blanket). En entrant dans la chambrée,
##        Ada referme l'étagère (passage_referme) : jusqu'à la fin de la visite, on descend par la
##        sortie de service (Olek l'indique, variante du cahier).
## M02.41 dire à Kranz qu'on est prêt : la visite est une conversation, sans chrono ->
##        inspection_c01_done, M02_done, CP02B (au baraquement 6) ; l'étagère se rouvre
## M02.45 retourner à la Taupinière, par l'escalier ou la sortie de service -> M02_retour_base ;
##        Olek y descend, Kranz et Enzo reprennent leur place
## M02.46 parler à Ada (S10) -> parle_ada_M02_fin
## M02.47 Olek montre le tableau des missions -> olek_tableau_M02 : fin de M02 ; il ajoute qu'Ada a
##        déjà une autre affaire (S10 : invitation à M03, qui existe maintenant), puis QueteM03 répond

const ANOMALIES := ["CL_SHELF", "CL_FAN", "CL_PHOTO"]
## Les quatre lieux du tour de la base (notes du carnet).
const LIEUX_BASE := ["CL_BOARD", "CL_CHEST", "CL_MAP", "CL_EXIT"]
## Points sûrs : au baraquement 6 quand le passage s'ouvre, puis dans la base dès qu'on y entre.
const POINT_B6 := "spawn_barracks_06"
const POINT_BASE := "safe_spawn_base"
## Les deux bouts de la sortie de service : à côté de la trappe en surface, au pied de l'échelle.
const POINT_SERVICE_SURFACE := "point_service_surface"
const POINT_SERVICE_BASE := "point_service_base"
const TRAPPE_FERMEE := "Le panneau est très clair : FOSSE — NE PAS OUVRIR. Vous n'insistez pas."
const PASSAGE_REFERME := "L'étagère pivote et se referme : Ada cache le passage. À la porte, trois coups secs : le sergent Kranz attend."
const ETAGERE_BLOQUEE := "L'étagère ne bouge pas : Ada l'a bloquée d'en bas jusqu'à la fin de l'inspection. Pour descendre, il reste la sortie de service."
const FIN_MISSION := "Mission M02 terminée : la Taupinière vous compte parmi les siens."

## Les trois objets de l'inspection (S09), dans l'ordre du carnet. « nom » et « place » servent aux
## messages ; « modele » est celui de l'objet rangé et tenu en main (échelle et rotation devant la
## caméra sur PC ; en VR, il est à taille réelle dans la main).
const OBJETS_INSPECTION := {
	"service_book": {
		"titre": "Carnet de service", "nom": "le carnet de service", "place": "sur le bureau", "desordre": "sur le banc",
		"modele": "res://assets/objets/carnet_service.gltf",
		"examiner": "Un carnet de service, oublié sur le banc. Il n'est pas à vous.",
		"chercher": "Le carnet de service traîne sur le banc, près de la table.",
		"retour": "Le carnet de service retourne sur le banc.",
		"range": "Carnet de service rangé",
		"echelle_main": 0.5, "rot_main": Vector3(70, -15, 0),
	},
	"cup": {
		"titre": "Tasse", "nom": "la tasse", "place": "sur la table", "desordre": "sur le poêle",
		"modele": "res://assets/objets/tasse.gltf",
		"examiner": "Une tasse en fer-blanc, oubliée sur le poêle. Le café a disparu depuis longtemps.",
		"chercher": "La tasse est restée sur le poêle.",
		"retour": "La tasse retourne sur le poêle.",
		"range": "Tasse rangée",
		"echelle_main": 0.8, "rot_main": Vector3(12, 35, 0),
	},
	"blanket": {
		"titre": "Couverture", "nom": "la couverture", "place": "pliée sur votre lit, le 6-2", "desordre": "par terre, près du lit 6-2",
		"modele": "res://assets/objets/couverture_pliee.gltf",
		"examiner": "Une couverture roulée en boule. La vôtre, d'ailleurs : elle manque au lit 6-2.",
		"chercher": "La couverture traîne par terre, près du lit 6-2.",
		"retour": "La couverture retourne par terre, en boule.",
		"range": "Couverture pliée et rangée",
		"echelle_main": 0.35, "rot_main": Vector3(40, -20, 0),
	},
}

const OBJECTIFS := {
	"M02.10": "Parler à Olek, au baraquement 6.",
	"M02.20": "Repérer au baraquement 6 les trois choses qui ne sont pas à leur place",
	"M02.21": "Régler les trois cadrans de l'étagère, puis la pousser.",
	"M02.25": "Descendre l'escalier caché derrière l'étagère.",
	"M02.30": "Rencontrer l'occupant de la cave.",
	"M02.32": "Faire le tour de la Taupinière : tableau des missions, coffre, plan et sortie de service",
	"M02.35": "Retrouver Ada, près du tableau des missions.",
	"M02.40": "Ranger le baraquement 6 avant l'inspection : carnet de service sur le bureau, tasse sur la table, couverture sur le lit",
	"M02.41": "Prévenir le sergent Kranz, à la porte du baraquement 6, que vous êtes prêt.",
	"M02.45": "Retourner à la Taupinière : Ada vous y attend.",
	"M02.46": "Parler à Ada.",
	"M02.47": "Rejoindre Olek devant le tableau des missions.",
}


static func anomalies_reperees(etat: EtatJeu) -> int:
	var n := 0
	for i in ANOMALIES:
		if etat.a_indice(i):
			n += 1
	return n


static func lieux_visites(etat: EtatJeu) -> int:
	var n := 0
	for i in LIEUX_BASE:
		if etat.a_indice(i):
			n += 1
	return n


## La trappe de surface ne s'ouvre qu'une fois la sortie de service vue d'en bas.
static func trappe_connue(etat: EtatJeu) -> bool:
	return etat.a_indice("CL_EXIT")


## Inspection annoncée par Ada et pas encore passée : les objets se prennent, l'étagère peut se refermer.
static func inspection_en_cours(etat: EtatJeu) -> bool:
	return etat.a_drapeau("inspection_proposee") and not etat.a_drapeau("inspection_c01_done")


static func est_range(etat: EtatJeu, id: String) -> bool:
	return etat.a_drapeau("range_" + id)


static func objets_ranges(etat: EtatJeu) -> int:
	var n := 0
	for id in OBJETS_INSPECTION:
		if est_range(etat, id):
			n += 1
	return n


## L'étagère du baraquement 6 est fermée avant P02, et de nouveau pendant l'inspection, une fois le
## joueur remonté dans la chambrée.
static func passage_ferme(etat: EtatJeu) -> bool:
	return not etat.a_drapeau("base_open") or (etat.a_drapeau("passage_referme") and not etat.a_drapeau("inspection_c01_done"))


## Dernière étape faite : Olek a montré le tableau. Plus rien de M02 n'est en cours.
static func terminee(etat: EtatJeu) -> bool:
	return etat.a_drapeau("olek_tableau_M02")


## Lignes « À ranger avant l'inspection » du carnet (vide hors inspection) : où est chaque objet et
## où il va. en_main : l'objet que le joueur tient (Jeu.en_main).
static func rappels(etat: EtatJeu, en_main := "") -> Array[String]:
	var lignes: Array[String] = []
	if not inspection_en_cours(etat):
		return lignes
	for id in OBJETS_INSPECTION:
		var o: Dictionary = OBJETS_INSPECTION[id]
		if est_range(etat, id):
			lignes.append("%s : à sa place, %s." % [o.titre, o.place])
		elif en_main == id:
			lignes.append("%s : en main. Sa place : %s." % [o.titre, o.place])
		else:
			lignes.append("%s : %s. Sa place : %s." % [o.titre, o.desordre, o.place])
	return lignes


## « » tant que M01 n'est pas finie.
static func etape(etat: EtatJeu) -> String:
	if not etat.a_drapeau("M01_done"):
		return ""
	if not etat.a_drapeau("M02_lancee"):
		return "M02.10"
	if not etat.a_drapeau("base_open"):
		return "M02.20"
	if not etat.a_drapeau("entree_base"):
		return "M02.25"
	if not etat.a_drapeau("parle_boulon_M02"):
		return "M02.30"
	if lieux_visites(etat) < LIEUX_BASE.size():
		return "M02.32"
	if not etat.a_drapeau("inspection_proposee"):
		return "M02.35"
	if not etat.a_drapeau("inspection_c01_done"):
		return "M02.40" if objets_ranges(etat) < OBJETS_INSPECTION.size() else "M02.41"
	if not etat.a_drapeau("M02_retour_base"):
		return "M02.45"
	if not etat.a_drapeau("parle_ada_M02_fin"):
		return "M02.46"
	if not terminee(etat):
		return "M02.47"
	return ""


static func objectif(etat: EtatJeu) -> String:
	var e := etape(etat)
	if e == "":
		return ""
	if e == "M02.20":
		var n := anomalies_reperees(etat)
		if n >= ANOMALIES.size():
			return OBJECTIFS["M02.21"]
		return OBJECTIFS[e] + " (%d/3)." % n
	if e == "M02.32":
		return OBJECTIFS[e] + " (%d/%d)." % [lieux_visites(etat), LIEUX_BASE.size()]
	if e == "M02.40":
		return OBJECTIFS[e] + " (%d/%d)." % [objets_ranges(etat), OBJETS_INSPECTION.size()]
	return OBJECTIFS[e]


## Dialogue à lancer pendant M02, ou « » pour laisser M01 répondre.
static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	if not etat.a_drapeau("M01_done"):
		return ""
	var lancee := etat.a_drapeau("M02_lancee")
	var ouverte := etat.a_drapeau("base_open")
	var en_bas := etat.a_drapeau("entree_base")
	var inspection := inspection_en_cours(etat)
	var visite_faite := etat.a_drapeau("inspection_c01_done")
	match id_pnj:
		"npc_olek":
			# Après la visite, Olek descend à la Taupinière (PostePnj, M02_retour_base).
			if visite_faite:
				if not etat.a_drapeau("M02_retour_base"):
					return "olek_apres_visite"
				if not etat.a_drapeau("parle_ada_M02_fin"):
					return "olek_m02_attente"
				return "" if terminee(etat) else "olek_tableau"
			if inspection:
				return "olek_inspection"
			if not lancee:
				return "olek_m02"
			if en_bas:
				return "olek_m02_sortie" if trappe_connue(etat) else "olek_m02_base"
			if ouverte:
				return "olek_m02_ouverte"
			return "olek_aide_%d" % clampi(int(etat.valeur("aide_P02", 0)) + 1, 1, 3)
		"npc_kranz":
			# Pendant l'inspection, Kranz attend à la porte du baraquement 6 (PostePnj).
			if inspection:
				return "kranz_inspection" if objets_ranges(etat) >= OBJETS_INSPECTION.size() else "kranz_attente_inspection"
			if visite_faite:
				return "kranz_apres_inspection"
		"npc_enzo":
			if inspection:
				return "enzo_inspection"
			if visite_faite:
				return "enzo_apres_inspection"
			if etat.a_indice("CL_POEM"):
				return "enzo_poeme"
		"npc_ada":
			# Dès qu'on est entré dans la base, Ada y est (PostePnj) : elle y parle de la base.
			if visite_faite:
				return "ada_m02_apres" if etat.a_drapeau("parle_ada_M02_fin") else "ada_m02_fin"
			if en_bas:
				if not etat.a_drapeau("parle_boulon_M02"):
					return "ada_base_boulon"
				if lieux_visites(etat) < LIEUX_BASE.size():
					return "ada_base_visite"
				return "ada_inspection_rappel" if inspection else "ada_inspection"
			if lancee:
				return "ada_m02_ouverte" if ouverte else "ada_m02"
		"npc_boulon":
			if inspection:
				return "boulon_inspection"
			return "boulon_apres" if etat.a_drapeau("parle_boulon_M02") else "boulon_m02"
	return ""


## Les cadrans répondent toujours ; le passage ne s'ouvre qu'une fois M02 lancée.
## Renvoie le message pour le joueur ; met base_open quand la combinaison est juste.
static func pousser(etat: EtatJeu, puzzle: PuzzleP02Cadrans) -> String:
	if etat.a_drapeau("base_open"):
		return "Le passage est déjà ouvert."
	if not etat.a_drapeau("M02_lancee"):
		return "L'étagère est lourde et bien calée. Rien ne bouge."
	if not puzzle.est_juste():
		etat.definir_valeur("essais_P02", int(etat.valeur("essais_P02", 0)) + 1)
		return "L'étagère ne bouge pas d'un millimètre. Les cadrans, peut-être ?"
	etat.definir_drapeau("base_open")
	return "Un déclic sous le plancher. L'étagère pivote lentement..."

