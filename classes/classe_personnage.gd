class_name ClassePersonnage
extends Resource

@export var nom := ""
@export var pv := 50
@export var pa := 8
@export var pm := 4
@export var portrait: Texture2D
@export var sorts: Array[Sort] = []
@export var caracteristiques: Caracteristiques


func creer_entite(cellule: Vector2i, equipe: int) -> Entite:
	var stats := Caracteristiques.new()

	if caracteristiques != null:
		stats = caracteristiques.duplicate(true) as Caracteristiques

	var entite := Entite.new(
		nom,
		maxi(1, pv + stats.vitalite),
		maxi(0, pa + stats.bonus_pa),
		maxi(0, pm + stats.bonus_pm),
		cellule,
		equipe
	)

	entite.caracteristiques = stats
	entite.sorts.assign(sorts)

	return entite
