extends SceneTree
## Prend des captures d'écran du jeu, sans joueur humain.
## Usage : godot --path . --resolution 1280x720 -s tools/captures.gd -- --sortie=/chemin/dossier [--scene=camp|salle_test|menu]
##   [--vues=01,38,41] : seulement les vues dont le nom commence par l'un de ces préfixes.
## Chaque vue : position du joueur, lacet et tangage en degrés, options.
## Options : "sans_aide", "interagir" (examine l'objet visé), "indices" (liste à noter),
## "carnet" (ouvre le carnet), "vol" + "vol_rot" (caméra libre en hauteur, angles en degrés),
## "vitrine" (pose Julo, Boulon et Kranz côte à côte à cette position, tournés vers +Z ;
## "vitrine_ids" choisit d'autres personnages),
## "drapeaux" (liste posée dans l'état avant la vue), "valeurs" (dictionnaire de valeurs de l'état),
## "temps" (temps de jeu en secondes), "parler" (id du PNJ), "avancer" (lignes à passer),
## "p01" (ouvre le formulaire du guichet), "p03" (ouvre la fiche de comparaison du registre public),
## "repondre" (réponses à donner, par texte),
## "puis_avancer" (lignes à passer après les réponses), "etapes" (suite de réponses par texte, « + »
## pour passer une ligne sans choix), "prendre" (objet de l'inspection en main),
## "passage" (secondes de la scène du passage de Kessel à faire défiler avant la photo),
## "devant" (id d'un PNJ : le joueur se place à 1,8 m devant lui, tourné vers lui, avant de lui parler ;
## utile pour un PNJ qui marche),
## "pause" (ouvre le menu de pause ; sinon une suite d'entrées à choisir, séparées par « / », ex.
## « options/options_son »), "touche" ([action, code de touche] : nouvelle touche donnée dans l'écran
## des touches), "reglages" (dictionnaire de réglages pour cette vue, remis à l'origine après),
## "sons" (bruits joués juste avant la photo : leurs sous-titres),
## "diagnostic" (montre le panneau F3 du mode diagnostic), "mesure" (texte d'un parcours de mesure en
## cours, sous le panneau F3 ; en VR, sur le panneau du casque),
## "objets" (pose une rangée de modèles assets/objets/ à cette position, face à +Z),
## "vr" (le joueur VR, sans casque, à cette position : dictionnaire avec "teleportation", "stick" de la
## main gauche, "main" [tangage, lacet] de la main gauche en degrés, "vignette" 0 à 2, "force_vignette",
## "options" : le menu Options de la VR, flottant devant le regard, ou une suite d'entrées séparées par
## « / » ; "textes" : les textes dans le casque, dictionnaire avec "notification", "invite",
## "sous_titres" (bruits) et "carnet" (vrai : le carnet de la partie de la vue)).

const SCENES := {
	"camp": "res://scenes/camp/camp_c01.tscn",
	"salle_test": "res://scenes/salle_test.tscn",
	"menu": "res://scenes/menu_principal.tscn",
}

## Drapeaux d'une partie où M01 est terminée (vues de M02).
const M01_FINIE := ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range", "parle_olek_M01", "parle_ada_M01", "M01_done"]
const M02_TOUR := M01_FINIE + ["M02_lancee", "base_open", "entree_base", "parle_boulon_M02"]
## Inspection annoncée, joueur remonté dans la chambrée (étagère refermée).
const M02_INSPECTION := M02_TOUR + ["inspection_proposee", "passage_referme"]
const NOTES_BASE := ["CL_BOARD", "CL_CHEST", "CL_MAP", "CL_EXIT"]
## M02 finie (Olek a montré le tableau) ; M03 lancée par Ada, Pappel a annoncé la circulaire.
const M02_FINIE := M02_INSPECTION + ["range_service_book", "range_cup", "range_blanket", "inspection_c01_done", "M02_done",
	"M02_retour_base", "parle_ada_M02_fin", "olek_tableau_M02"]
const M03_LANCEE := M02_FINIE + ["M03_lancee", "circulaire_annoncee"]
const AVIS_M03 := ["CL_NOTICE_WORKSHOP", "CL_NOTICE_KITCHEN", "CL_NOTICE_ADMIN"]
## M03, partie 2 : consultation ouverte, avis et circulaire lus.
const M03_CONSULTATION := M03_LANCEE + ["circulaire_accessible"]
const LUS_M03 := NOTES_BASE + AVIS_M03 + ["CL_HN01_circular"]
## M03, partie 3 : P03 réussi (preuve HN-01), puis le chapitre 1 fini (preuve épinglée, point avec Ada).
const M03_PREUVE := M03_CONSULTATION + ["HN01", "kessel_passe"]
const LUS_PREUVE := LUS_M03 + ["CL_HN01_registry", "HN01"]
const C01_FINI := M03_PREUVE + ["HN01_classee", "M03_done", "C01_done"]
## Une partie typique pour le bilan : aides, voies, réponses retenues.
const PARTIE_BILAN := {"aide_P01": 1, "aide_P02": 2, "aide_P03": 0, "voie_P01": "A", "voie_M03": "B",
	"choix_kranz_accueil": "Où puis-je vérifier mon affectation ?", "choix_ada_m02_fin": "Aider les gens, ça me va.",
	"choix_kessel_m03": "Félicitations, mon colonel."}
## Du point avec Ada (6 lignes) au bilan, puis Boulon et Ada.
const JUSQU_AU_BILAN := ["+", "+", "+", "+", "+", "+"]
const VUES := {
	"camp": [
		{"nom": "01_arrivee", "pos": Vector3(0, 0, 26), "lacet": 0.0, "tangage": 0.0},
		{"nom": "02_tableau_affectation", "pos": Vector3(4, 0, 20.6), "lacet": 0.0, "tangage": -3.0, "sans_aide": true},
		{"nom": "03_accueil_kranz", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": -5.0, "sans_aide": true},
		{"nom": "04_cour", "pos": Vector3(2, 0, 14), "lacet": 20.0, "tangage": 0.0, "sans_aide": true},
		{"nom": "05_magasin_registre", "pos": Vector3(14.3, 0, 10.6), "lacet": -90.0, "tangage": -25.0, "sans_aide": true, "interagir": true},
		{"nom": "06_baraquement_6", "pos": Vector3(-10, 0, 2), "lacet": 90.0, "tangage": -5.0, "sans_aide": true},
		{"nom": "07_casier_K12", "pos": Vector3(-21.8, 0, 0.24), "lacet": 90.0, "tangage": -8.0, "sans_aide": true, "interagir": true},
		{"nom": "08_porte_fermee", "pos": Vector3(-5.5, 0, -10), "lacet": 90.0, "tangage": 0.0, "sans_aide": true},
		{"nom": "09_kranz_de_pres", "pos": Vector3(-8.2, 0, 21.2), "lacet": 95.0, "tangage": -4.0, "sans_aide": true},
		{"nom": "10_carnet", "pos": Vector3(-10, 0, 2), "lacet": 90.0, "tangage": -5.0, "sans_aide": true, "indices": ["CL_BED"], "carnet": true},
		{"nom": "11_vue_aerienne", "vol": Vector3(18, 38, 52), "vol_rot": Vector3(-50, 20, 0)},
		{"nom": "12_vitrine_personnages", "vitrine": Vector3(0, 0, 31), "vol": Vector3(0, 1.05, 34.6), "vol_rot": Vector3(-3, 0, 0)},
		{"nom": "13_vitrine_trois_quarts", "vol": Vector3(2.2, 1.3, 33.6), "vol_rot": Vector3(-6, 33, 0)},
		{"nom": "14_julo_de_pres", "vol": Vector3(-1.1, 1.62, 32.25), "vol_rot": Vector3(-2, 0, 0)},
		{"nom": "15_boulon_de_pres", "vol": Vector3(0, 1.5, 32.2), "vol_rot": Vector3(-2, 0, 0)},
		{"nom": "16_kranz_de_pres", "vol": Vector3(1.1, 1.6, 32.25), "vol_rot": Vector3(-2, 0, 0)},
		{"nom": "17_m01_kranz_accueil", "pos": Vector3(-7.6, 0, 21), "lacet": 90.0, "tangage": -3.0, "sans_aide": true, "parler": "npc_kranz"},
		{"nom": "18_m01_kranz_reponse", "pos": Vector3(-7.6, 0, 21), "lacet": 90.0, "tangage": -3.0, "sans_aide": true, "parler": "npc_kranz", "repondre": ["Où puis-je vérifier mon affectation ?"]},
		{"nom": "19_m01_formulaire_p01", "pos": Vector3(14.6, 0, 8.6), "lacet": -90.0, "tangage": -20.0, "sans_aide": true, "drapeaux": ["M01_lancee"], "p01": true, "repondre": ["K-12"]},
		{"nom": "20_m01_formulaire_refuse", "pos": Vector3(14.6, 0, 8.6), "lacet": -90.0, "tangage": -20.0, "sans_aide": true, "drapeaux": ["M01_lancee"], "p01": true, "repondre": ["6-2", "6-2", "P-3"]},
		{"nom": "21_m01_voie_a_b", "pos": Vector3(14.6, 0, 8.6), "lacet": -90.0, "tangage": -20.0, "sans_aide": true, "drapeaux": ["M01_lancee"], "p01": true, "repondre": ["K-12", "Corriger les cases à vérifier", "6-2", "K-12"]},
		{"nom": "22_m01_olek_ada", "pos": Vector3(-11.5, 0, 2.5), "lacet": 0.0, "tangage": -4.0, "sans_aide": true, "drapeaux": ["M01_lancee", "assignment_valid", "entree_B6", "paquetage_range"], "parler": "npc_olek"},
		{"nom": "23_objets_chambree", "objets": [Vector3(4, 0, 34), ["lit_superpose", "casier", "poele", "table", "banc", "paquetage"]], "vol": Vector3(8.9, 1.8, 39.6), "vol_rot": Vector3(-12, 0, 0)},
		{"nom": "24_objets_magasin", "objets": [Vector3(4, 0, 40), ["comptoir", "caisse", "tonneau", "bureau", "classeur"]], "vol": Vector3(9.6, 1.7, 45.6), "vol_rot": Vector3(-12, 0, 0)},
		{"nom": "25_baraquement_6_objets", "pos": Vector3(-12.6, 0, 3.2), "lacet": 120.0, "tangage": -12.0, "sans_aide": true},
		{"nom": "26_magasin_objets", "pos": Vector3(13.0, 0, 7.4), "lacet": -118.0, "tangage": -10.0, "sans_aide": true},
		{"nom": "27_objets_affichage_cour", "objets": [Vector3(-22, 0, 34), ["tableau_affectation", "plan_camp", "panneau_avis", "puits", "abreuvoir", "lampadaire"]], "vol": Vector3(-14.3, 2.0, 40.6), "vol_rot": Vector3(-10, 0, 0)},
		{"nom": "28_objets_divers", "objets": [Vector3(-24, 0, 40), ["armoire_rayonnages", "tas_de_bois", "petit_tas_de_bois", "corde_a_linge", "registre", "gamelle", "tampon"]], "vol": Vector3(-16.0, 1.9, 46.2), "vol_rot": Vector3(-10, 0, 0)},
		{"nom": "29_cour_puits_mat", "pos": Vector3(-0.5, 0, 10.5), "lacet": 30.0, "tangage": 2.0, "sans_aide": true},
		{"nom": "30_meuble_rayonnages", "pos": Vector3(-19.3, 0, 2.3), "lacet": 98.0, "tangage": -6.0, "sans_aide": true},
		{"nom": "31_facade_baraquement", "pos": Vector3(-4, 0, -3), "lacet": 125.0, "tangage": 4.0, "sans_aide": true},
		{"nom": "32_mirador_cloture", "pos": Vector3(-24, 0, -20), "lacet": 45.0, "tangage": 12.0, "sans_aide": true},
		{"nom": "33_portail", "pos": Vector3(0.5, 0, 21.5), "lacet": 180.0, "tangage": 6.0, "sans_aide": true},
		{"nom": "34_vue_aerienne_lot3", "vol": Vector3(-8, 16, 24), "vol_rot": Vector3(-35, -20, 0)},
		{"nom": "35_foret_sapins", "vol": Vector3(36, 2.2, 6), "vol_rot": Vector3(4, -80, 0)},
		{"nom": "36_potager", "pos": Vector3(-11.5, 0, 23.8), "lacet": 62.0, "tangage": -20.0, "sans_aide": true},
		{"nom": "38_route_vallee", "vol": Vector3(0, 1.7, 33), "vol_rot": Vector3(1, 180, 0)},
		{"nom": "39_collines_est", "vol": Vector3(28, 1.7, 2), "vol_rot": Vector3(4, -85, 0)},
		{"nom": "40_flaques_ornieres", "vol": Vector3(1.2, 1.6, 31.5), "vol_rot": Vector3(-38, 170, 0)},
		{"nom": "41_sol_cour", "vol": Vector3(2.5, 1.7, 8), "vol_rot": Vector3(-42, 35, 0)},
		{"nom": "42_vallee_vue_haute", "vol": Vector3(30, 90, 230), "vol_rot": Vector3(-16, 8, 0)},
		{"nom": "43_diagnostic", "pos": Vector3(2, 0, 14), "lacet": 20.0, "tangage": 0.0, "sans_aide": true, "diagnostic": true},
		{"nom": "46_pause", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": -5.0, "sans_aide": true, "pause": "menu"},
		{"nom": "47_vitrine_enzo_magasinier", "vitrine": Vector3(0, 0, 31), "vitrine_ids": ["enzo", "magasinier"], "vol": Vector3(0, 1.05, 34.0), "vol_rot": Vector3(-3, 0, 0)},
		{"nom": "48_vitrine_enzo_magasinier_trois_quarts", "vol": Vector3(1.8, 1.3, 33.4), "vol_rot": Vector3(-6, 38, 0)},
		{"nom": "49_enzo_de_pres", "vol": Vector3(-0.55, 1.66, 32.25), "vol_rot": Vector3(-2, 0, 0)},
		{"nom": "50_magasinier_de_pres", "vol": Vector3(0.55, 1.56, 32.25), "vol_rot": Vector3(-2, 0, 0)},
		{"nom": "51_enzo_dans_le_camp", "pos": Vector3(4.0, 0, 20.5), "lacet": -66.0, "tangage": -3.0, "sans_aide": true},
		{"nom": "52_magasinier_au_comptoir", "pos": Vector3(14.2, 0, 10.4), "lacet": -95.0, "tangage": -4.0, "sans_aide": true},
		{"nom": "61_m02_olek", "pos": Vector3(-10.3, 0, 1.0), "lacet": 63.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M01_FINIE, "parler": "npc_olek"},
		{"nom": "62_m02_etagere_cadrans", "pos": Vector3(-20.2, 0, 2.2), "lacet": 105.0, "tangage": -8.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee"]},
		{"nom": "63_m02_cadrans_de_pres", "pos": Vector3(-20.75, 0, 1.52), "lacet": 90.0, "tangage": -24.0, "sans_aide": true, "interagir": true},
		{"nom": "64_m02_photo_cantine", "pos": Vector3(-8.9, 0, 0.2), "lacet": -90.0, "tangage": -3.0, "sans_aide": true, "interagir": true},
		{"nom": "65_m02_ventilateur", "pos": Vector3(-12.0, 0, 3.4), "lacet": 15.0, "tangage": -20.0, "sans_aide": true, "interagir": true},
		{"nom": "66_m02_etagere_ouverte", "pos": Vector3(-18.2, 0, 2.0), "lacet": 104.0, "tangage": -12.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open"]},
		{"nom": "67_m02_escalier", "pos": Vector3(-23.0, 0, 2.3), "lacet": 180.0, "tangage": -38.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open"]},
		{"nom": "68_m02_taupiniere", "pos": Vector3(-21.6, -3.4, 8.3), "lacet": -120.0, "tangage": -2.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open", "entree_base"]},
		{"nom": "69_m02_boulon", "pos": Vector3(-19.6, -3.4, 10.4), "lacet": -140.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open", "entree_base"], "parler": "npc_boulon"},
		{"nom": "70_m02_carnet", "pos": Vector3(-10, 0, 2), "lacet": 90.0, "tangage": -5.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee"], "indices": ["CL_SHELF", "CL_POEM", "CL_FAN", "CL_PHOTO"], "carnet": true},
		{"nom": "71_m02_ada_dans_la_base", "pos": Vector3(-22.6, -3.4, 8.6), "lacet": -90.0, "tangage": -3.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open", "entree_base"]},
		{"nom": "72_m02_boulon_et_ada", "pos": Vector3(-17.5, -3.4, 8.2), "lacet": 120.0, "tangage": -5.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open", "entree_base"], "parler": "npc_boulon", "avancer": 1},
		{"nom": "73_m02_tableau_missions", "pos": Vector3(-20.65, -3.4, 7.85), "lacet": 0.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M01_FINIE + ["M02_lancee", "base_open", "entree_base", "parle_boulon_M02"], "interagir": true},
		{"nom": "74_m02_plan_taupiniere", "pos": Vector3(-18.75, -3.4, 7.7), "lacet": 0.0, "tangage": -10.0, "sans_aide": true, "interagir": true},
		{"nom": "75_m02_coffre_et_preuves", "pos": Vector3(-18.6, -3.4, 9.4), "lacet": 180.0, "tangage": -8.0, "sans_aide": true},
		{"nom": "76_m02_sortie_de_service", "pos": Vector3(-17.1, -3.4, 8.3), "lacet": 0.0, "tangage": 22.0, "sans_aide": true, "interagir": true},
		{"nom": "77_m02_trappe_surface", "pos": Vector3(-15.55, 0, 7.3), "lacet": 90.0, "tangage": -24.0, "sans_aide": true},
		{"nom": "78_m02_ada_annonce_inspection", "pos": Vector3(-18.2, -3.4, 9.3), "lacet": 46.0, "tangage": -12.0, "sans_aide": true, "drapeaux": M02_TOUR, "indices": NOTES_BASE, "parler": "npc_ada", "avancer": 1},
		{"nom": "79_m02_desordre_b6", "pos": Vector3(-9.6, 0, 4.2), "lacet": 58.0, "tangage": -14.0, "sans_aide": true, "drapeaux": M02_INSPECTION, "indices": NOTES_BASE},
		{"nom": "80_m02_place_du_carnet", "pos": Vector3(-13.4, 0, 0.05), "lacet": 0.0, "tangage": -40.0, "sans_aide": true, "drapeaux": M02_INSPECTION, "indices": NOTES_BASE},
		{"nom": "81_m02_couverture_en_main", "pos": Vector3(-17.9, 0, 0.75), "lacet": 0.0, "tangage": -32.0, "sans_aide": true, "drapeaux": M02_INSPECTION, "indices": NOTES_BASE, "prendre": "blanket"},
		{"nom": "82_m02_kranz_et_enzo_a_la_porte", "pos": Vector3(-9.3, 0, 2.0), "lacet": -90.0, "tangage": -10.0, "sans_aide": true, "drapeaux": M02_INSPECTION + ["range_service_book", "range_cup", "range_blanket"], "indices": NOTES_BASE, "parler": "npc_kranz"},
		{"nom": "83_m02_ordre_satisfaisant", "pos": Vector3(-9.3, 0, 2.0), "lacet": -90.0, "tangage": -10.0, "sans_aide": true, "drapeaux": M02_INSPECTION + ["range_service_book", "range_cup", "range_blanket"], "indices": NOTES_BASE, "parler": "npc_kranz", "repondre": ["Je suis prêt."], "puis_avancer": 5},
		{"nom": "84_m02_olek_et_le_tableau", "pos": Vector3(-21.0, -3.4, 9.6), "lacet": 2.0, "tangage": -14.0, "sans_aide": true, "drapeaux": M02_INSPECTION + ["range_service_book", "range_cup", "range_blanket", "inspection_c01_done", "M02_done", "M02_retour_base", "parle_ada_M02_fin"], "indices": NOTES_BASE, "parler": "npc_olek", "avancer": 1},
		{"nom": "86_m02_tasse_sur_le_poele", "pos": Vector3(-13.3, 0, 2.9), "lacet": 50.0, "tangage": -38.0, "sans_aide": true, "drapeaux": M02_INSPECTION, "indices": NOTES_BASE},
		{"nom": "85_m02_carnet_inspection", "pos": Vector3(-12.0, 0, 3.4), "lacet": 60.0, "tangage": -5.0, "sans_aide": true, "drapeaux": M02_INSPECTION + ["range_cup"], "indices": NOTES_BASE, "prendre": "service_book", "carnet": true},
		{"nom": "87_m03_ada_nouvelle_affaire", "pos": Vector3(-18.2, -3.4, 9.3), "lacet": 46.0, "tangage": -12.0, "sans_aide": true, "drapeaux": M02_FINIE, "indices": NOTES_BASE, "parler": "npc_ada"},
		{"nom": "88_m03_tableau_des_avis", "pos": Vector3(-0.4, 0, -9.3), "lacet": 16.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE},
		{"nom": "89_m03_avis_de_la_cuisine", "pos": Vector3(-3.0, 0, -13.15), "lacet": 0.0, "tangage": -12.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE},
		{"nom": "90_m03_pappel_annonce", "pos": Vector3(-0.6, 0, -12.0), "lacet": 0.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE, "parler": "npc_pappel"},
		{"nom": "91_m03_bon_d_enzo", "pos": Vector3(5.8, 0, 17.6), "lacet": 180.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE, "devant": "npc_enzo", "parler": "npc_enzo", "avancer": 2},
		{"nom": "92_m03_question_de_pappel", "pos": Vector3(-0.6, 0, -12.0), "lacet": 0.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE + ["bon_consultation"], "indices": NOTES_BASE + AVIS_M03, "parler": "npc_pappel", "avancer": 1},
		{"nom": "93_m03_banc_d_attente", "pos": Vector3(-3.4, 0, -9.5), "lacet": 0.0, "tangage": -38.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE + AVIS_M03},
		{"nom": "94_m03_circulaire", "pos": Vector3(-0.78, 0, -12.6), "lacet": 0.0, "tangage": -55.0, "sans_aide": true, "drapeaux": M03_LANCEE + ["circulaire_accessible"], "indices": NOTES_BASE + AVIS_M03, "interagir": true},
		{"nom": "95_m03_fiche_sur_le_poteau", "pos": Vector3(-18.9, -3.4, 8.6), "lacet": 18.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE, "indices": NOTES_BASE},
		{"nom": "96_m03_carnet", "pos": Vector3(-0.4, 0, -9.3), "lacet": 16.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_LANCEE + ["circulaire_accessible"], "indices": NOTES_BASE + AVIS_M03 + ["CL_HN01_circular"], "carnet": true},
		{"nom": "97_m03_registre_public", "pos": Vector3(-0.33, 0, -12.75), "lacet": 0.0, "tangage": -62.0, "sans_aide": true, "drapeaux": M03_CONSULTATION, "indices": LUS_M03, "interagir": true},
		{"nom": "98_m03_fiche_de_comparaison", "pos": Vector3(-0.33, 0, -12.6), "lacet": 0.0, "tangage": -50.0, "sans_aide": true, "drapeaux": M03_CONSULTATION, "indices": LUS_M03 + ["CL_HN01_registry"], "interagir": true},
		{"nom": "99_m03_pappel_refuse", "pos": Vector3(-0.33, 0, -12.2), "lacet": -8.0, "tangage": -10.0, "sans_aide": true, "drapeaux": M03_CONSULTATION, "indices": LUS_M03 + ["CL_HN01_registry"], "p03": true, "etapes": ["Avis de la cuisine", "HN-01"]},
		{"nom": "100_m03_aide_solution", "pos": Vector3(-0.33, 0, -12.2), "lacet": -8.0, "tangage": -10.0, "sans_aide": true, "drapeaux": M03_CONSULTATION, "indices": LUS_M03 + ["CL_HN01_registry"], "p03": true, "etapes": ["Demander de l'aide", "+", "Demander de l'aide", "+", "Demander de l'aide"]},
		{"nom": "101_m03_tampon_de_pappel", "pos": Vector3(-0.33, 0, -12.2), "lacet": -8.0, "tangage": -10.0, "sans_aide": true, "drapeaux": M03_CONSULTATION, "indices": LUS_M03 + ["CL_HN01_registry"], "p03": true, "etapes": ["Avis de l'administration", "HN-01"]},
		{"nom": "102_m03_kessel_se_vante", "pos": Vector3(-1.0, 0, -11.4), "lacet": -50.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_CONSULTATION + ["HN01"], "indices": LUS_M03 + ["CL_HN01_registry", "HN01"], "passage": 4.6},
		{"nom": "103_m03_pappel_repond", "pos": Vector3(-1.0, 0, -11.4), "lacet": -50.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_CONSULTATION + ["HN01"], "indices": LUS_M03 + ["CL_HN01_registry", "HN01"], "passage": 8.2},
		{"nom": "104_m03_kessel_initiative", "pos": Vector3(2.6, 0, -13.5), "lacet": 0.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_CONSULTATION + ["HN01", "kessel_passe"], "indices": LUS_M03 + ["CL_HN01_registry", "HN01"], "devant": "npc_kessel", "parler": "npc_kessel", "repondre": ["Pourquoi l'appel est-il avancé ?"]},
		{"nom": "105_m03_carnet_preuve", "pos": Vector3(-0.4, 0, -9.3), "lacet": 16.0, "tangage": -6.0, "sans_aide": true, "drapeaux": M03_CONSULTATION + ["HN01", "kessel_passe"], "indices": LUS_M03 + ["CL_HN01_registry", "HN01"], "carnet": true},
		{"nom": "106_m03_tableau_des_preuves", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_PREUVE, "indices": LUS_PREUVE},
		{"nom": "107_m03_epingler_la_preuve", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_PREUVE, "indices": LUS_PREUVE, "interagir": true},
		{"nom": "108_m03_page_refusee", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_PREUVE, "indices": LUS_PREUVE, "interagir": true, "etapes": ["Circulaire à l'encre noire"]},
		{"nom": "109_m03_point_avec_ada", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -16.0, "sans_aide": true, "drapeaux": M03_PREUVE, "indices": LUS_PREUVE, "interagir": true, "etapes": ["Preuve HN-01 : l'origine de la circulaire", "+"]},
		{"nom": "110_c01_bilan", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": C01_FINI, "indices": LUS_PREUVE, "valeurs": PARTIE_BILAN, "temps": 2950.0, "interagir": true},
		{"nom": "111_c01_bilan_choix", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": C01_FINI, "indices": LUS_PREUVE, "valeurs": PARTIE_BILAN, "temps": 2950.0, "interagir": true, "etapes": ["Choix de dialogue"]},
		{"nom": "112_c01_bilan_aides", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0, "sans_aide": true, "drapeaux": C01_FINI + ["aide_enzo_M01"], "indices": LUS_PREUVE, "valeurs": PARTIE_BILAN, "temps": 2950.0, "interagir": true, "etapes": ["Aides utilisées"]},
		{"nom": "113_c01_boulon_lecteur", "pos": Vector3(-19.6, -3.4, 10.4), "lacet": -140.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_PREUVE + ["HN01_classee"], "indices": LUS_PREUVE, "valeurs": PARTIE_BILAN, "devant": "npc_boulon", "parler": "npc_ada", "etapes": JUSQU_AU_BILAN + ["Fermer le bilan"]},
		{"nom": "114_c01_chapitre_termine", "pos": Vector3(-20.5, -3.4, 11.9), "lacet": 180.0, "tangage": -12.0, "sans_aide": true, "drapeaux": M03_PREUVE + ["HN01_classee"], "indices": LUS_PREUVE, "valeurs": PARTIE_BILAN, "parler": "npc_ada", "etapes": JUSQU_AU_BILAN + ["Fermer le bilan", "+", "+", "+"]},
		{"nom": "115_c01_fiche_hn01", "pos": Vector3(-20.3, -3.4, 12.35), "lacet": 180.0, "tangage": -22.0, "sans_aide": true, "drapeaux": C01_FINI, "indices": LUS_PREUVE},
		# V0.5, partie 1 (v33) : les réglages du son dans les options du menu de pause.
		{"nom": "116_options_son", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": -5.0, "sans_aide": true, "pause": "options/options_son"},
		# V0.5, partie 2 (v34) : confort VR, vu par la caméra du casque (sans casque, image d'un seul œil).
		{"nom": "117_vr_teleportation", "pos": Vector3(2, 0, 14), "lacet": 20.0, "tangage": -14.0,
			"vr": {"teleportation": true, "stick": Vector2(0, 1), "main": [-12.0, 0.0]}},
		{"nom": "118_vr_teleportation_refusee", "pos": Vector3(-4, 0, -3), "lacet": 125.0, "tangage": -4.0,
			"vr": {"teleportation": true, "stick": Vector2(0, 1), "main": [30.0, -12.0]}},
		{"nom": "119_vr_vignette", "pos": Vector3(-0.5, 0, 10.5), "lacet": 30.0, "tangage": 0.0,
			"vr": {"vignette": 2, "force_vignette": 1.0}},
		{"nom": "120_vr_options", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": 0.0, "vr": {"options": true}},
		# V0.5, partie 3 (v35) : accessibilité. Touches personnalisables (écran des touches après avoir
		# donné F pour examiner), grands textes sur fond sombre avec un sous-titre de bruit, puis la VR :
		# textes dans le casque, carnet, menu des commandes en grands textes.
		{"nom": "121_touches", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": -5.0, "sans_aide": true,
			"pause": "options/options_commandes/touches", "touche": ["interagir", KEY_F]},
		{"nom": "122_grands_textes_fond_sombre", "pos": Vector3(4, 0, 20.6), "lacet": 0.0, "tangage": -3.0, "sans_aide": true,
			"interagir": true, "reglages": {"taille_textes": 150, "contraste": true, "sous_titres": true}, "sons": ["tampon"]},
		{"nom": "123_conversation_sous_titres", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": -5.0, "sans_aide": true,
			"reglages": {"sous_titres": true}, "parler": "npc_kranz", "sons": ["tampon"]},
		{"nom": "124_vr_textes", "pos": Vector3(4, 0, 21.4), "lacet": 0.0, "tangage": -3.0,
			"vr": {"textes": {"notification": "Indice noté au carnet : Tableau d'affectation\nLit 6-2, baraquement 6.",
				"invite": "[gâchette]  Lire le tableau d'affectation", "sous_titres": ["porte_fermee"]}}},
		{"nom": "125_vr_carnet", "pos": Vector3(-16, 0, 2), "lacet": 0.0, "tangage": 0.0, "drapeaux": M02_TOUR, "indices": ["CL_BED", "CL_PACK", "CL_LOCKER"] + NOTES_BASE,
			"vr": {"textes": {"carnet": true}}},
		{"nom": "127_mesure_pc", "pos": Vector3(1.5, 0, 15), "lacet": -12.5, "tangage": 0.0, "sans_aide": true, "diagnostic": true,
			"mesure": "Parcours « Cour » (1 sur 3) : encore 4 min 12 s\nNe touchez à rien ; Échap met la mesure en pause."},
		{"nom": "128_vr_mesure_base", "pos": Vector3(-20.65, -3.4, 11.3), "lacet": 180.0, "tangage": -4.0,
			"vr": {"mesure": "Parcours « Base (Taupinière) » (2 sur 3) : encore 3 min 05 s\nNe touchez à rien ; retirer le casque met la mesure en pause."}},
		# v37 : Ada, Olek, Pappel et Kessel (modèles Meshy de Tibo), puis M. Piston dans la cour.
		{"nom": "129_vitrine_ada_olek_pappel_kessel", "vitrine": Vector3(0, 0, 31), "vitrine_ids": ["ada", "olek", "pappel", "kessel"], "vol": Vector3(0, 1.0, 33.8), "vol_rot": Vector3(-3, 0, 0)},
		{"nom": "130_vitrine_quatre_trois_quarts", "vol": Vector3(2.9, 1.3, 34.3), "vol_rot": Vector3(-6, 33, 0)},
		{"nom": "131_ada_de_pres", "vol": Vector3(-1.65, 1.5, 31.85), "vol_rot": Vector3(-4, 0, 0)},
		{"nom": "132_olek_de_pres", "vol": Vector3(-0.55, 1.71, 31.9), "vol_rot": Vector3(-4, 0, 0)},
		{"nom": "133_pappel_de_pres", "vol": Vector3(0.55, 1.65, 31.9), "vol_rot": Vector3(-4, 0, 0)},
		{"nom": "134_kessel_de_pres", "vol": Vector3(1.65, 1.42, 31.85), "vol_rot": Vector3(-4, 0, 0)},
		{"nom": "135_piston_dans_la_cour", "pos": Vector3(-2.2, 0, 9.3), "lacet": 30.0, "tangage": -26.0, "sans_aide": true},
		{"nom": "136_m03_kessel_en_marche", "pos": Vector3(-1.0, 0, -11.4), "lacet": -50.0, "tangage": -4.0, "sans_aide": true, "drapeaux": M03_CONSULTATION + ["HN01"], "indices": LUS_M03 + ["CL_HN01_registry", "HN01"], "passage": 1.6},
		{"nom": "126_vr_commandes_grands_textes", "pos": Vector3(-6, 0, 21), "lacet": 90.0, "tangage": 0.0,
			"reglages": {"taille_textes": 125, "contraste": true}, "vr": {"options": "options/options_commandes"}},
		{"nom": "37_objets_nature", "objets": [Vector3(-26, 0, 46), ["sapin_c", "rocher_a", "rocher_b", "souche", "arrosoir", "brouette"]], "vol": Vector3(-20.0, 1.9, 53.0), "vol_rot": Vector3(-6, 0, 0)},
	],
	"salle_test": [
		{"nom": "01_depart", "pos": Vector3(0, 0, 5), "lacet": 0.0, "tangage": 0.0},
		{"nom": "02_viser_tableau", "pos": Vector3(-2, 0, -0.3), "lacet": 0.0, "tangage": 0.0, "sans_aide": true},
	],
}

var _sortie := "user://captures"
var _scene := "camp"
var _vues: PackedStringArray = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sortie="):
			_sortie = arg.trim_prefix("--sortie=")
		elif arg.begins_with("--scene="):
			_scene = arg.trim_prefix("--scene=")
		elif arg.begins_with("--vues="):
			_vues = arg.trim_prefix("--vues=").split(",")
	DirAccess.make_dir_recursive_absolute(_sortie)
	_lancer.call_deferred()


func _lancer() -> void:
	var jeu: Node = root.get_node("Jeu")
	var scene: Node = load(SCENES[_scene]).instantiate()
	root.add_child(scene)
	if _scene == "menu":
		await _menu_principal(scene)
		quit(0)
		return
	var joueur: Node3D = scene.get_node("JoueurPC")
	var tete: Node3D = joueur.get_node("Tete")
	var interface: CanvasLayer = scene.get_node("Interface")
	joueur.set_physics_process(false)
	scene.set_process(false)
	for vue in VUES[_scene]:
		if not _vues.is_empty() and not Array(_vues).any(func(v: String) -> bool: return vue.nom.begins_with(v)):
			continue
		if vue.has("vr"):
			_poser_reglages(vue)
			await _vue_vr(scene, vue)
			if vue.has("reglages"):
				_reglages_d_origine()
			continue
		if vue.has("vitrine"):
			_vitrine(scene, vue.vitrine, vue.get("vitrine_ids", ["julo", "boulon", "kranz"]))
		if vue.has("objets"):
			_objets(scene, vue.objets[0], vue.objets[1])
		if vue.has("vol"):
			var cam := Camera3D.new()
			scene.add_child(cam)
			cam.global_position = vue.vol
			cam.rotation_degrees = vue.vol_rot
			cam.far = 1200.0
			cam.make_current()
			interface.visible = false
		else:
			tete.get_node("Camera3D").make_current()
			if scene.carnet.visible:
				scene.basculer_carnet()
			joueur.global_position = vue.pos
			joueur.rotation.y = deg_to_rad(vue.lacet)
			tete.rotation.x = deg_to_rad(vue.tangage)
			interface.visible = true
			scene.get_node("Interface/Aide").visible = not vue.get("sans_aide", false)
		_poser_reglages(vue)
		for i in 3:
			await physics_frame
		# Pas de notification laissée par la vue précédente.
		scene.afficher_notification("")
		joueur.mettre_a_jour_cible()
		if jeu.en_conversation() and not (vue.has("parler") or vue.has("p01") or vue.has("p03")):
			jeu.conversation_interrompre()
			# Quitter le bilan ou la fin du chapitre affiche un message : pas sur cette image.
			scene.afficher_notification("")
		if vue.has("drapeaux") or vue.has("parler") or vue.has("p01") or vue.has("p03"):
			jeu.nouvelle_partie()
			jeu.sauvegarde_active = false
			for d in vue.get("drapeaux", []):
				jeu.etat.definir_drapeau(d)
			var valeurs: Dictionary = vue.get("valeurs", {})
			for k in valeurs:
				jeu.etat.definir_valeur(k, valeurs[k])
			jeu.etat.temps_de_jeu = vue.get("temps", 0.0)
			# Le décor qui dépend de l'état (étagère pivotante, cadrans) se remet à jour.
			jeu.etat_remplace.emit()
			jeu.objectif_change.emit(jeu.objectif())
			# Ce qui n'apparaît qu'avec cet état (la circulaire de M03…) peut désormais se viser : on vise de nouveau.
			await physics_frame
			joueur.mettre_a_jour_cible()
		# Indices notés avant les dialogues (le tour de la base choisit la réplique d'Ada), sans laisser
		# leur notification sur l'image.
		for id in vue.get("indices", []):
			jeu.interactions.interagir("capture", "examiner", id, jeu.etat)
		if vue.has("indices"):
			scene.afficher_notification("")
		# Après les drapeaux : ce qu'on examine reste noté dans l'état de la vue.
		if vue.get("interagir", false) and joueur.cible != null:
			jeu.interagir_avec(joueur.cible)
		if vue.has("prendre"):
			jeu.prendre(vue.prendre)
		if vue.has("devant"):
			var pnj := scene.find_child(vue.devant, true, false) as Node3D
			if pnj:
				var face := -pnj.global_transform.basis.z
				face.y = 0.0
				joueur.global_position = pnj.global_position + face.normalized() * 1.8
				var vers := pnj.global_position - joueur.global_position
				joueur.rotation.y = atan2(-vers.x, -vers.z)
				for i in 2:
					await physics_frame
		if vue.has("parler"):
			jeu.parler(vue.parler)
			for i in vue.get("avancer", 0):
				jeu.conversation_avancer()
		if vue.get("p01", false):
			var f := Interactif.new()
			f.id_entite = "counter_form"
			f.id_action = "p01"
			jeu.interagir_avec(f)
			f.free()
		if vue.get("p03", false):
			var r := Interactif.new()
			r.id_entite = "public_registry"
			r.id_action = "registre"
			r.id_indice = "CL_HN01_registry"
			jeu.interagir_avec(r)
			r.free()
		for r in vue.get("repondre", []):
			var l: Dictionary = jeu.ligne_courante()
			if l.choix.has(r):
				jeu.conversation_choisir(l.choix.find(r))
		for i in vue.get("puis_avancer", 0):
			jeu.conversation_avancer()
		for e: String in vue.get("etapes", []):
			if e == "+":
				jeu.conversation_avancer()
			else:
				var l: Dictionary = jeu.ligne_courante()
				if l.get("choix", []).has(e):
					jeu.conversation_choisir(l.choix.find(e))
		if vue.has("passage"):
			# Sans nommer la classe PassagePnj : ce script est compilé avant les autoloads (Jeu).
			var passage: Node = scene.find_child("passage_kessel", true, false)
			for i in int(round(float(vue.passage) * 10.0)):
				passage.call("avancer_temps", 0.1)
		if vue.get("carnet", false):
			scene.basculer_carnet()
		var diag: CanvasLayer = root.get_node("Diagnostic")
		diag.set("_parcours_texte", vue.get("mesure", ""))
		diag.get_node("Panneau").visible = vue.get("diagnostic", false)
		if vue.get("diagnostic", false):
			for i in 5:
				await process_frame
		if vue.has("pause"):
			scene.ouvrir_pause()
			if vue.pause != "menu":
				for id in String(vue.pause).split("/"):
					scene._sur_choix_menu(id)
			if vue.has("touche"):
				var ev := InputEventKey.new()
				ev.physical_keycode = vue.touche[1]
				ev.pressed = true
				scene.menu.liste.selection = scene.menu.liste.indice("touche:" + vue.touche[0])
				scene.menu.gerer("touche:" + vue.touche[0])
				scene.menu.recevoir_touche(ev)
		# Les sous-titres d'une vue précédente s'effacent (le temps ne passe pas entre deux vues).
		scene.son.call("_vieillir_sous_titres", 1000.0)
		for id in vue.get("sons", []):
			scene.son.jouer(id)
		scene.call("_maj_visibilite_textes")
		await _photo(vue.nom)
		if vue.has("pause"):
			scene.reprendre()
		if vue.has("reglages") or vue.has("touche"):
			_reglages_d_origine()
	quit(0)


## Réglages d'une vue (« reglages ») : posés avant la photo, puis tout revient à l'origine.
func _poser_reglages(vue: Dictionary) -> void:
	if not vue.has("reglages"):
		return
	var jeu: Node = root.get_node("Jeu")
	var r: RefCounted = jeu.get("reglages")
	for k in vue.reglages:
		r.call("definir", k, vue.reglages[k])
	jeu.call("reglages_modifies")


func _reglages_d_origine() -> void:
	var jeu: Node = root.get_node("Jeu")
	jeu.set("reglages", load("res://scripts/options/reglages.gd").new())
	jeu.call("reglages_modifies")


## Joueur VR sans casque (sa caméra rend l'image comme une caméra ordinaire) : téléportation ou vignette.
## Sans nommer la classe JoueurVR : ce script est compilé avant les autoloads (Jeu).
func _vue_vr(scene: Node, vue: Dictionary) -> void:
	var o: Dictionary = vue.vr
	var interface: CanvasLayer = scene.get_node("Interface")
	# Le joueur PC est resté là où la vue précédente l'a posé, souvent au même endroit :
	# le joueur VR, posé dans sa capsule, serait poussé en l'air (jusque sous le toit).
	var joueur_pc: Node3D = scene.get_node("JoueurPC")
	var mode_pc := joueur_pc.process_mode
	joueur_pc.process_mode = Node.PROCESS_MODE_DISABLED
	var vr: Node3D = load("res://scenes/joueur_vr.tscn").instantiate()
	vr.position = vue.pos
	vr.rotation.y = deg_to_rad(vue.lacet)
	scene.add_child(vr)
	var cam: Camera3D = vr.get_node("XROrigin3D/XRCamera3D")
	cam.rotation.x = deg_to_rad(vue.tangage)
	cam.make_current()
	var main: Array = o.get("main", [-15.0, 0.0])
	var gauche: Node3D = vr.get_node("XROrigin3D/MainGauche")
	gauche.position = Vector3(-0.2, 1.3, -0.45)
	gauche.rotation_degrees = Vector3(main[0], main[1], 0.0)
	var droite: Node3D = vr.get_node("XROrigin3D/MainDroite")
	droite.position = Vector3(0.2, 1.28, -0.45)
	droite.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	interface.visible = false
	# Pas de panneau F3 laissé par une vue PC : l'interface 2D n'apparaît pas dans un casque.
	root.get_node("Diagnostic").get_node("Panneau").visible = false
	root.get_node("Diagnostic").set("_parcours_texte", "")
	vr.set("teleportation", o.get("teleportation", false))
	vr.set("niveau_vignette", o.get("vignette", 1))
	for i in 3:
		await physics_frame
	vr.set("sticks_simules", {"MainGauche": o.get("stick", Vector2.ZERO)})
	for i in 3:
		await physics_frame
	vr.set_physics_process(false)
	if o.has("force_vignette"):
		vr.set("force_vignette", o.force_vignette)
		vr.call("_maj_vignette", 0.0, false)
	var visee: Object = vr.get("visee")
	if o.get("teleportation", false):
		print(vue.nom, " : visée valide ", visee.get("valide"), " (", visee.get("raison"), ") en ", visee.get("point"))
	var menu: Node = scene.get("menu")
	var options: Variant = o.get("options", false)
	if options is String or options == true:
		menu.set("camera_vr", cam)
		menu.set("reglages", root.get_node("Jeu").get("reglages"))
		for id in (String(options) if options is String else "options").split("/"):
			menu.call("gerer", id)
	if o.has("textes"):
		await _textes_vr(scene, cam, vue, o.textes)
	if o.has("mesure"):
		root.get_node("Diagnostic").call("afficher_dans_le_casque", cam, o.mesure)
		for i in 2:
			await process_frame
	await _photo(vue.nom)
	if options is String or options == true:
		menu.call("fermer")
		menu.set("camera_vr", null)
		menu.set("_panneau_vr", null)
	vr.free()
	joueur_pc.process_mode = mode_pc
	interface.visible = true


## Textes dans le casque (AffichageVR, comme le niveau les montre en VR) pour une vue VR.
## Sans nommer les classes : ce script est compilé avant les autoloads (Jeu).
func _textes_vr(scene: Node, cam: Camera3D, vue: Dictionary, t: Dictionary) -> void:
	var jeu: Node = root.get_node("Jeu")
	var r: RefCounted = jeu.get("reglages")
	var a: Node3D = load("res://scripts/ui/affichage_vr.gd").new()
	cam.add_child(a)
	a.call("regler", float(r.get("valeurs").taille_textes) / 100.0, r.get("valeurs").contraste)
	if t.has("notification"):
		a.call("notifier", t.notification, 10.0)
	if t.has("invite"):
		a.call("montrer_invite", t.invite)
	if t.has("sous_titres"):
		var son: Node = scene.get("son")
		var vieux: bool = r.get("valeurs").sous_titres
		r.get("valeurs").sous_titres = true
		son.call("_vieillir_sous_titres", 1000.0)
		for id in t.sous_titres:
			son.call("jouer", id)
		a.call("montrer_sous_titres", son.call("texte_sous_titres"))
		r.get("valeurs").sous_titres = vieux
	if t.get("carnet", false):
		if vue.has("drapeaux"):
			jeu.call("nouvelle_partie")
			jeu.set("sauvegarde_active", false)
			for d in vue.drapeaux:
				jeu.get("etat").call("definir_drapeau", d)
		for id in vue.get("indices", []):
			jeu.get("etat").call("ajouter_indice", id)
		var texte: String = load("res://scripts/interaction/carnet.gd").texte(jeu.get("etat"), jeu.get("donnees"), jeu.call("objectif"))
		a.call("ouvrir_carnet", texte, "Y : fermer le carnet")
	for i in 3:
		await process_frame


## Écran titre (--scene=menu) : menu principal, puis ses options.
func _menu_principal(scene: Node) -> void:
	await _photo("44_menu_principal")
	scene._sur_choix("options")
	await _photo("45_menu_options")


func _vitrine(scene: Node, pos: Vector3, ids: Array) -> void:
	var profils := FabriquePersonnage.profils()
	# Une seule vitrine à la fois : la précédente est retirée.
	for ancien in scene.get_tree().get_nodes_in_group("vitrine"):
		ancien.free()
	var x := -0.55 * (ids.size() - 1)
	for id in ids:
		var p := FabriquePersonnage.construire("vitrine_" + id, profils[id])
		p.add_to_group("vitrine")
		# Tourné avant d'entrer dans la scène : AnimationRepos garde le cap qu'il a à son arrivée.
		p.rotation.y = PI
		scene.add_child(p)
		p.global_position = pos + Vector3(x, 0, 0)
		x += 1.1


func _objets(scene: Node, pos: Vector3, modeles: Array) -> void:
	var x := 0.0
	for m in modeles:
		var o: Node3D = load("res://assets/objets/%s.gltf" % m).instantiate()
		scene.add_child(o)
		var largeur := 0.0
		for mi in o.find_children("*", "MeshInstance3D", true, false):
			largeur = maxf(largeur, (mi as MeshInstance3D).get_aabb().size.x)
		o.global_position = pos + Vector3(x + largeur / 2.0, 0, 0)
		x += largeur + 0.6


func _photo(nom: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var chemin := _sortie.path_join(nom + ".png")
	var err := root.get_texture().get_image().save_png(chemin)
	print("Capture ", chemin, " : ", error_string(err))
