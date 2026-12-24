class_name QueteM03
extends RefCounted
## Mission M03 « La circulaire à l'encre noire » (C01 ; « Premier renseignement » dans le cahier
## d'implémentation), S11 à S15 : la dernière mission du chapitre 1. Comme M01 et M02, tout se déduit des
## drapeaux de l'état : une partie rechargée retrouve la même étape.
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
## M03.30 comparer la circulaire aux avis et au registre public (S13), sur la table de Pappel : le
##        registre se lit (CL_HN01_registry), puis sa fiche de comparaison ouvre P03 (l'avis qui
##        correspond et la ligne du registre ; aides A1 à A3 ; une erreur : Pappel refuse la fiche et
##        renvoie au tableau des avis). P03 est libre dès la consultation ouverte (comme D08 pour P01),
##        même avant d'avoir tout lu. Réussi : Pappel tamponne -> HN01 (drapeau et page « Preuve
##        HN-01 » du carnet), CP03A ; le colonel von Kessel sort de l'administration et passe devant
##        le tableau (PassagePnj, sans bloquer le joueur), puis reste à la porte de l'administration
## M03.40 rapporter la preuve à la Taupinière et l'épingler sous la fiche ORIGINE ? du tableau des preuves
##        (S14) : le tableau propose les pages de M03 du carnet, seule la preuve HN-01 convient (une autre
##        page : Ada explique pourquoi, sans pénalité) -> HN01_classee ; la fiche tamponnée apparaît sous
##        ORIGINE, puis Ada et Olek font le point (dialogue m03_point)
## M03.45 si ce point a été interrompu : Ada, Olek ou le tableau le reprennent. Sa dernière réplique
##        -> M03_done, C01_done, mission_active vide, CP03B devant le tableau des preuves. Ensuite, sans
##        rien bloquer : le bilan du chapitre (FormulaireBilan, S15), Boulon et Ada (c01_fin), puis
##        « Chapitre 1 terminé » et l'exploration libre, sans mission active (aucune mission C02)

## Les trois avis de service (notes du carnet), dans l'ordre du tableau, de gauche à droite.
const AVIS := ["CL_NOTICE_WORKSHOP", "CL_NOTICE_KITCHEN", "CL_NOTICE_ADMIN"]
const CIRCULAIRE := "CL_HN01_circular"
const REGISTRE := "CL_HN01_registry"
## Page du carnet gagnée avec P03 (la preuve HN01 que la partie 3 classera sur la table des preuves).
const PREUVE := "HN01"
## Où le joueur se retrouve après l'attente sur le banc (voie B) : debout près du banc, face à Pappel.
const POINT_BANC := "point_banc_attente"
## Point de reprise de la fin du chapitre (CP03B) : debout devant le tableau des preuves de la Taupinière.
const POINT_TABLEAU := "point_tableau_preuves"
## Pages du carnet que le tableau des preuves propose d'épingler sous ORIGINE ?, dans cet ordre (seulement
## celles que le joueur a relevées). Seule la preuve convient : un avis, la circulaire ou le registre ne
## prouvent rien tout seuls.
const PAGES_ORIGINE := ["CL_NOTICE_ADMIN", "CL_HN01_circular", "CL_HN01_registry", "HN01"]
const ANNONCE_PAPPEL := "Pappel, près du tableau des avis : « Avis à la population ! Une circulaire est arrivée ce matin, à l'encre noire ! »"
const CIRCULAIRE_GARDEE := "La circulaire reste sous la main de Pappel : « Créneau public, ou bon de consultation ! »"
const CRENEAU_OUVERT := "Vous attendez sur le banc. Seize heures sonnent à l'administration : Pappel ouvre la consultation publique."
const BANC_CRENEAU_OUVERT := "Le créneau public est ouvert : la circulaire est sur la table de Pappel."
const BANC := "Un banc. On y attend très bien, à condition d'avoir quelque chose à attendre."
const REGISTRE_GARDE := "Le registre public reste sous la main de Pappel : « Créneau public, ou bon de consultation ! »"
const REGISTRE_TAMPONNE := "Au registre, la ligne HN-01 porte maintenant le tampon de Pappel. Deux fois."
## Le passage du colonel von Kessel après P03 (S13) : deux répliques en notification, sans conversation.
const KESSEL_PASSE := "Le colonel von Kessel, en passant : « Vous constaterez que l'initiative est de moi. »"
const PAPPEL_REPOND := "Pappel : « Oui, mon colonel, on l'a écrit sur les trois avis. »"
## Fin du chapitre, après le bilan et la réplique de Boulon (ou dès que le joueur quitte l'un ou l'autre).
const FIN_CHAPITRE := "Mission M03 terminée. Chapitre 1 terminé : le camp et la Taupinière restent ouverts, à explorer librement."

const OBJECTIFS := {
	"M03.10": "Retrouver Ada, à la Taupinière : elle a une nouvelle affaire.",
	"M03.20": "Lire les trois avis de service, au tableau des avis près de l'administration",
	"M03.21": "Consulter la circulaire de Pappel : avec un bon de consultation, ou au créneau public (le banc).",
	"M03.22": "Lire la circulaire, sur la table de Pappel.",
	"M03.30": "Comparer la circulaire aux trois avis et au registre public, sur la table de Pappel.",
	"M03.40": "Rapporter la preuve HN-01 à la Taupinière et l'épingler sous ORIGINE, au tableau des preuves.",
	"M03.45": "Faire le point avec Ada, au tableau des preuves.",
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


static func registre_lu(etat: EtatJeu) -> bool:
	return etat.a_indice(REGISTRE)


## P03 réussi : la circulaire vient de l'administration, ligne HN-01 du registre.
static func hn01(etat: EtatJeu) -> bool:
	return etat.a_drapeau("HN01")


## La fiche de comparaison (P03) s'ouvre dès que Pappel laisse consulter, tant que P03 n'est pas réussi.
static func peut_ouvrir_p03(etat: EtatJeu) -> bool:
	return lancee(etat) and circulaire_accessible(etat) and not hn01(etat)


## P03 réussi : drapeau HN01, page « Preuve HN-01 » au carnet, aide la plus forte notée (bilan de la
## partie 3). Faux si c'était déjà fait : aucune récompense en double.
static func valider_p03(etat: EtatJeu, aide: int) -> bool:
	if hn01(etat):
		return false
	etat.definir_drapeau("HN01")
	etat.definir_valeur("aide_P03", aide)
	etat.ajouter_indice(PREUVE)
	return true


## Aides de P03 (cahier C01) : 1 rappelle l'indice, 2 montre les lignes du carnet, 3 donne la solution
## (le formulaire propose alors de remplir la fiche ainsi).
static func aide_p03(niveau: int) -> String:
	match niveau:
		1:
			return "La circulaire porte une Étoile et un code, en haut : HN-01. L'avis qui lui correspond porte le même emblème ; la ligne du registre, le même code."
		2:
			return "Carnet : circulaire = Étoile, HN-01. Avis de l'atelier = Lune ; avis de la cuisine = Soleil ; avis de l'administration = Étoile. Registre, ce jour : HN-01, Étoile, Administration."
		_:
			return "Solution : l'avis de l'administration et la ligne HN-01 du registre. Remplir la fiche ainsi ?"


## La preuve HN-01 est épinglée sous ORIGINE ?, au tableau des preuves de la Taupinière (S14).
static func epinglee(etat: EtatJeu) -> bool:
	return etat.a_drapeau("HN01_classee")


static func peut_epingler(etat: EtatJeu) -> bool:
	return hn01(etat) and not epinglee(etat)


## Épingle une page du carnet sous ORIGINE ?. Vrai seulement pour la preuve HN-01, et une seule fois.
static func epingler(etat: EtatJeu, page: String) -> bool:
	if page != PREUVE or not peut_epingler(etat):
		return false
	etat.definir_drapeau("HN01_classee")
	return true


## Ce que dit Ada quand on propose une autre page que la preuve : elle explique, sans rien reprocher.
static func remarque_page(page: String) -> String:
	match page:
		"CL_NOTICE_ADMIN":
			return "L'avis de l'administration porte bien l'Étoile. Mais un avis, tout seul, ne prouve rien : c'est la fiche tamponnée par Pappel qui relie la circulaire à l'administration."
		"CL_HN01_circular":
			return "La circulaire, c'est la question. Sous ORIGINE, on épingle la réponse : la fiche que Pappel a tamponnée."
		"CL_HN01_registry":
			return "Le registre dit ce que l'administration a inscrit ce jour-là. La preuve, c'est la fiche qui le relie à la circulaire, avec le tampon de Pappel."
	return "Celle-là ne dit pas d'où vient la circulaire. Cherchez la page tamponnée par Pappel."


## Fin de M03 et du chapitre 1 : la dernière réplique du point avec Ada (M03_done et C01_done ensemble).
static func terminee(etat: EtatJeu) -> bool:
	return etat.a_drapeau("M03_done")


## « » tant que M02 n'est pas finie.
static func etape(etat: EtatJeu) -> String:
	if not QueteM02.terminee(etat):
		return ""
	if not lancee(etat):
		return "M03.10"
	if terminee(etat):
		return ""
	if epinglee(etat):
		return "M03.45"
	if hn01(etat):
		return "M03.40"
	if avis_lus(etat) < AVIS.size() or not circulaire_lue(etat):
		return "M03.20"
	return "M03.30"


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
	var preuve := hn01(etat)
	var fini := terminee(etat)
	# La preuve épinglée, Ada et Olek font le point au tableau des preuves (S14).
	var point := epinglee(etat) and not fini
	match id_pnj:
		"npc_ada":
			if not en_cours:
				return "ada_m03_briefing"
			if fini:
				return "ada_c01_apres"
			if point:
				return "m03_point"
			if preuve:
				return "ada_m03_preuve"
			return "ada_m03_circulaire" if circulaire_lue(etat) else "ada_m03_rappel"
		"npc_olek":
			if fini:
				return "olek_c01_apres"
			if point:
				return "m03_point"
			if preuve:
				return "olek_m03_preuve"
			return "olek_m03" if en_cours else "olek_m03_attente"
		"npc_enzo":
			if en_cours:
				if preuve:
					return "enzo_m03_fin"
				if acces:
					return "enzo_m03"
				return "enzo_m03_apres_bon" if etat.a_drapeau("bon_consultation") else "enzo_m03_bon"
		"npc_pappel":
			# Pappel est à sa table, près du tableau des avis (PostePnj, M03_lancee).
			if en_cours:
				if preuve:
					return "pappel_hn01"
				if acces:
					return "pappel_consultation"
				return "pappel_bon" if etat.a_drapeau("bon_consultation") else "pappel_circulaire"
		"npc_kessel":
			# Il n'est dans le camp qu'après P03 (PassagePnj).
			if preuve:
				return "kessel_m03"
		"npc_kranz":
			if en_cours:
				return "kranz_m03"
		"npc_boulon":
			if fini:
				return "boulon_c01_apres"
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
