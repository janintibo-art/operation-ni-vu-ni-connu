class_name TableauMissions
extends Node3D
## Le tableau des missions de la Taupinière (quest_board, modèle tableau_missions) : trois fiches
## punaisées dont le texte suit la partie. Première affaire : l'affectation du joueur (M01), déjà
## réglée quand il arrive en bas ; deuxième : lui faire visiter la base, réglée une fois le tour de
## la Taupinière fait ; troisième : l'inspection du colonel, blanche jusqu'à ce qu'Ada l'annonce,
## réglée après la visite de Kranz. Les Label3D (Fiche_1.., Statut_1..) sont posés par
## tools/construire_camp.gd ; ce script n'en change que le texte.

const FICHES := ["Affectation du nouveau", "Visite de la cave au nouveau", "Inspection du colonel"]
const REGLEE := "RÉGLÉE"
const EN_COURS := "EN COURS"


func _ready() -> void:
	Jeu.objectif_change.connect(func(_t: String) -> void: maj())
	Jeu.etat_remplace.connect(maj)
	maj()


## Titre de chaque fiche pour cet état (« » : fiche blanche).
static func fiches(etat: EtatJeu) -> Array[String]:
	return [FICHES[0], FICHES[1], FICHES[2] if etat.a_drapeau("inspection_proposee") else ""]


## Statut de chaque fiche pour cet état (« » : fiche blanche).
static func statuts(etat: EtatJeu) -> Array[String]:
	var tour_fait := QueteM02.lieux_visites(etat) >= QueteM02.LIEUX_BASE.size()
	var inspection := ""
	if etat.a_drapeau("inspection_c01_done"):
		inspection = REGLEE
	elif etat.a_drapeau("inspection_proposee"):
		inspection = EN_COURS
	return [REGLEE if etat.a_drapeau("M01_done") else EN_COURS, REGLEE if tour_fait else EN_COURS, inspection]


func maj() -> void:
	var f := fiches(Jeu.etat)
	var s := statuts(Jeu.etat)
	for i in FICHES.size():
		var fiche := get_node_or_null("Fiche_%d" % (i + 1)) as Label3D
		var statut := get_node_or_null("Statut_%d" % (i + 1)) as Label3D
		if fiche:
			fiche.text = f[i]
		if statut:
			statut.text = s[i]
