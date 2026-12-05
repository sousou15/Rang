class_name Sort
extends Resource

enum Ciblage {
	TOUTES_CASES,
	CASE_LIBRE,
	CASE_OCCUPEE,
	ENNEMI,
	ALLIE,
	LANCEUR
}

@export var nom := ""
@export_multiline var description := ""
@export var icone: Texture2D
@export var cout_pa := 3
@export var portee_min := 1
@export var portee_max := 1
@export var portee_flexible := false
@export var rayon_zone := 0
@export var lancers_par_tour := 0
@export var relance := 0
@export var ligne_de_vue := true
@export var lancer_en_ligne := false
@export var ciblage := Ciblage.TOUTES_CASES
@export var effets: Array[Effet] = []
