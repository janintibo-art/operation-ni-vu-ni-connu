class_name TableauMissions
extends Node3D
## Le tableau des missions de la Taupinière (quest_board, modèle tableau_missions) : trois fiches
## punaisées dont le texte suit la partie. Première affaire : l'affectation du joueur (M01), déjà
## réglée quand il arrive en bas ; deuxième : lui faire visiter la base, réglée une fois le tour de
## la Taupinière fait ; la troisième fiche reste blanche. Les Label3D (Fiche_1.., Statut_1..) sont
## posés par tools/construire_camp.gd ; ce script n'en change que le texte.

const FICHES := ["Affectation du nouveau", "Visite de la cave au nouveau", ""]
const REGLEE := "RÉGLÉE"
const EN_COURS := "EN COURS"


func _ready() -> void:
	Jeu.objectif_change.connect(func(_t: String) -> void: maj())
	Jeu.etat_remplace.connect(maj)
	maj()


## Statut de chaque fiche pour cet état (« » : fiche blanche).
static func statuts(etat: EtatJeu) -> Array[String]:
	var tour_fait := QueteM02.lieux_visites(etat) >= QueteM02.LIEUX_BASE.size()
	return [REGLEE if etat.a_drapeau("M01_done") else EN_COURS, REGLEE if tour_fait else EN_COURS, ""]


func maj() -> void:
	var s := statuts(Jeu.etat)
	for i in FICHES.size():
		var fiche := get_node_or_null("Fiche_%d" % (i + 1)) as Label3D
		var statut := get_node_or_null("Statut_%d" % (i + 1)) as Label3D
		if fiche:
			fiche.text = FICHES[i]
		if statut:
			statut.text = s[i]
