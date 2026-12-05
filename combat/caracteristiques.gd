class_name Caracteristiques
extends Resource

@export_group("Caractéristiques secondaires")
@export var vitalite := 0
@export var concentration := 0
@export var portee := 0
@export var bonus_pa := 0
@export var bonus_pm := 0
@export_range(0, 10, 1, "or_greater") var emprise := 1

@export_group("Couleurs")
@export var rouge := 0
@export var bleu := 0
@export var jaune := 0
@export var vert := 0
@export var mauve := 0

@export_group("Puissance générale")
@export var intensite := 0

@export_group("Densités")
@export var densite_rouge := 0
@export var densite_bleu := 0
@export var densite_jaune := 0
@export var densite_vert := 0
@export var densite_mauve := 0
@export_group("Critiques")
@export_range(0, 100) var critique := 5
@export var amplification := 50

func puissance(couleur: int) -> int:
	match couleur:
		0: return rouge
		1: return bleu
		2: return jaune
		3: return vert
		4: return mauve

	return 0


func densite(couleur: int) -> int:
	match couleur:
		0: return densite_rouge
		1: return densite_bleu
		2: return densite_jaune
		3: return densite_vert
		4: return densite_mauve

	return 0
