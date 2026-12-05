class_name ClassePersonnage
extends Resource

@export var nom := ""
@export var pv := 50
@export var pa := 8
@export var pm := 4
@export var portrait: Texture2D
@export var sorts: Array[Sort] = []
@export var caracteristiques: Caracteristiques


func creer_entite(
	cellule: Vector2i,
	equipe: int
) -> Entite:
	var entite := Entite.new(
		nom,
		pv,
		pa,
		pm,
		cellule,
		equipe,
		caracteristiques
	)

	entite.sorts.assign(sorts)

	return entite
