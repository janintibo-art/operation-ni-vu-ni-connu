class_name QueteM03
extends RefCounted
## Mission M03 « La circulaire à l'encre noire » (C01 ; « Premier renseignement » dans le cahier
## d'implémentation). Partie 1 : S11 et S12. Comme M01 et M02, tout se déduit des drapeaux de l'état :
## une partie rechargée retrouve la même étape.
##
## M03.10 après M02 (Olek a montré le tableau), parler à Ada, à la Taupinière (S11) -> M03_lancee,
##        mission_active = M03 ; Pappel va se poster à sa table, près du tableau des avis (PostePnj),
##        la circulaire y apparaît, et une quatrième fiche se punaise à côté du tableau des missions
## M03.20 lire les trois avis du tableau des avis, près de l'administration (Atelier/Lune,
##        Cuisine/Soleil, Administration/Étoile ; dans n'importe quel ordre, même avant M03 : le cahier
##        réutilise les preuves déjà relevées) et obtenir la circulaire de Pappel, qui l'annonce dès
##        qu'on approche du tableau. Voie A : le bon de consultation d'Enzo, puis la question de
##        contrôle de Pappel (mauvaise réponse : il renvoie au tableau des avis, sans pénalité).
##        Voie B : attendre le créneau public sur le banc (fondu au noir, sans attente réelle).
##        -> circulaire_accessible (voie_M03 = A ou B) ; la lire sur la table -> CL_HN01_circular
## M03.30 (partie 2) comparer la circulaire aux avis et au registre public : P03 -> HN01, CP03A

## Les trois avis de service (notes du carnet), dans l'ordre du tableau, de gauche à droite.
const AVIS := ["CL_NOTICE_WORKSHOP", "CL_NOTICE_KITCHEN", "CL_NOTICE_ADMIN"]
const CIRCULAIRE := "CL_HN01_circular"
## Où le joueur se retrouve après l'attente sur le banc (voie B) : debout près du banc, face à Pappel.
const POINT_BANC := "point_banc_attente"
const ANNONCE_PAPPEL := "Pappel, près du tableau des avis : « Avis à la population ! Une circulaire est arrivée ce matin, à l'encre noire ! »"
const CIRCULAIRE_GARDEE := "La circulaire reste sous la main de Pappel : « Créneau public, ou bon de consultation ! »"
const CRENEAU_OUVERT := "Vous attendez sur le banc. Seize heures sonnent à l'administration : Pappel ouvre la consultation publique."
const BANC_CRENEAU_OUVERT := "Le créneau public est ouvert : la circulaire est sur la table de Pappel."
const BANC := "Un banc. On y attend très bien, à condition d'avoir quelque chose à attendre."

const OBJECTIFS := {
	"M03.10": "Retrouver Ada, à la Taupinière : elle a une nouvelle affaire.",
	"M03.20": "Lire les trois avis de service, au tableau des avis près de l'administration",
	"M03.21": "Consulter la circulaire de Pappel : avec un bon de consultation, ou au créneau public (le banc).",
	"M03.22": "Lire la circulaire, sur la table de Pappel.",
	"M03.30": "Comparer la circulaire aux trois avis.",
}


static func lancee(etat: EtatJeu) -> bool:
	return etat.a_drapeau("M03_lancee")


static func avis_lus(etat: EtatJeu) -> int:
	var n := 0
	for i in AVIS:
		if etat.a_indice(i):
			n += 1
	return n


## Pappel laisse consulter la circulaire (voie A ou B). Elle se lit sur sa table, sans l'emporter : le
## carnet en garde le contenu.
static func circulaire_accessible(etat: EtatJeu) -> bool:
	return etat.a_drapeau("circulaire_accessible")


static func circulaire_lue(etat: EtatJeu) -> bool:
	return etat.a_indice(CIRCULAIRE)


## Fin de M03 (partie 3 : preuve classée à la base, bilan, C01_done).
static func terminee(etat: EtatJeu) -> bool:
	return etat.a_drapeau("M03_done")


## « » tant que M02 n'est pas finie.
static func etape(etat: EtatJeu) -> String:
	if not QueteM02.terminee(etat):
		return ""
	if not lancee(etat):
		return "M03.10"
	if avis_lus(etat) < AVIS.size() or not circulaire_lue(etat):
		return "M03.20"
	if not terminee(etat):
		return "M03.30"
	return ""


static func objectif(etat: EtatJeu) -> String:
	var e := etape(etat)
	if e == "":
		return ""
	if e == "M03.20":
		if avis_lus(etat) < AVIS.size():
			return OBJECTIFS[e] + " (%d/%d)." % [avis_lus(etat), AVIS.size()]
		return OBJECTIFS["M03.22"] if circulaire_accessible(etat) else OBJECTIFS["M03.21"]
	return OBJECTIFS[e]


## Dialogue à lancer pendant M03, ou « » pour laisser M02 (puis M01) répondre.
static func dialogue_pour(id_pnj: String, etat: EtatJeu) -> String:
	if not QueteM02.terminee(etat):
		return ""
	var en_cours := lancee(etat)
	var acces := circulaire_accessible(etat)
	match id_pnj:
		"npc_ada":
			if not en_cours:
				return "ada_m03_briefing"
			return "ada_m03_circulaire" if circulaire_lue(etat) else "ada_m03_rappel"
		"npc_olek":
			return "olek_m03" if en_cours else "olek_m03_attente"
		"npc_enzo":
			if en_cours:
				if acces:
					return "enzo_m03"
				return "enzo_m03_apres_bon" if etat.a_drapeau("bon_consultation") else "enzo_m03_bon"
		"npc_pappel":
			# Pappel est à sa table, près du tableau des avis (PostePnj, M03_lancee).
			if en_cours:
				if acces:
					return "pappel_consultation"
				return "pappel_bon" if etat.a_drapeau("bon_consultation") else "pappel_circulaire"
		"npc_kranz":
			if en_cours:
				return "kranz_m03"
		"npc_boulon":
			if en_cours:
				return "boulon_m03"
	return ""


## Voie B : le banc. Renvoie le message pour le joueur ; ouvre la consultation si c'est le moment.
static func attendre(etat: EtatJeu) -> String:
	if not lancee(etat) or terminee(etat):
		return BANC
	if circulaire_accessible(etat):
		return BANC_CRENEAU_OUVERT
	etat.definir_drapeau("circulaire_accessible")
	etat.definir_drapeau("circulaire_annoncee")
	etat.definir_valeur("voie_M03", "B")
	return CRENEAU_OUVERT
