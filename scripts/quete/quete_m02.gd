class_name QueteM02
extends RefCounted
## Mission M02 « Une cave qui n'est pas une cave » (C01), première partie.
## Comme M01, tout se déduit des drapeaux de l'état : une partie rechargée retrouve la même étape.
##
## M02.10 après M01, parler à Olek -> M02_lancee, mission_active = M02
## M02.20 repérer les trois anomalies du baraquement 6 (étagère numérotée, ventilateur sans fil,
##        photo de la cantine) et lire le poème d'Enzo : facultatif, dans n'importe quel ordre.
##        P02 (trois cadrans + pousser l'étagère) est libre dès M02 lancée -> base_open, CP02A (au B6)
## M02.25 descendre l'escalier caché -> entree_base, CP02A repris au point sûr de la base
## M02.30 parler à Boulon -> parle_boulon_M02
## M02.35 explorer la Taupinière (la visite d'Ada et l'inspection viendront dans la partie 2)

const ANOMALIES := ["CL_SHELF", "CL_FAN", "CL_PHOTO"]
## Points sûrs : au baraquement 6 quand le passage s'ouvre, puis dans la base dès qu'on y entre.
const POINT_B6 := "spawn_barracks_06"
const POINT_BASE := "safe_spawn_base"

const OBJECTIFS := {
	"M02.10": "Parler à Olek, au baraquement 6.",
	"M02.20": "Repérer au baraquement 6 les trois choses qui ne sont pas à leur place",
	"M02.21": "Régler les trois cadrans de l'étagère, puis la pousser.",
	"M02.25": "Descendre l'escalier caché derrière l'étagère.",
	"M02.30": "Rencontrer l'occupant de la cave.",
	"M02.35": "Explorer la Taupinière.",
}


static func anomalies_reperees(etat: EtatJeu) -> int:
	var n := 0
	for i in ANOMALIES:
		if etat.a_indice(i):
			n += 1
	return n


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
	return "M02.35"


static func objectif(etat: EtatJeu) -> String:
	var e := etape(etat)
	if e == "":
		return ""
	if e == "M02.20":
		var n := anomalies_reperees(etat)
		if n >= ANOMALIES.size():
			return OBJECTIFS["M02.21"]
		return OBJECTIFS[e] + " (%d/3)." % n
	return OBJECTIFS[e]


## Dialogue à lancer pendant M02, ou « » pour laisser M01 répondre.
static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	if not etat.a_drapeau("M01_done"):
		return ""
	var lancee := etat.a_drapeau("M02_lancee")
	var ouverte := etat.a_drapeau("base_open")
	match id_pnj:
		"npc_olek":
			if not lancee:
				return "olek_m02"
			if ouverte:
				return "olek_m02_ouverte"
			return "olek_aide_%d" % clampi(int(etat.valeur("aide_P02", 0)) + 1, 1, 3)
		"npc_enzo":
			if etat.a_indice("CL_POEM"):
				return "enzo_poeme"
		"npc_ada":
			if lancee:
				return "ada_m02_ouverte" if ouverte else "ada_m02"
		"npc_boulon":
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

