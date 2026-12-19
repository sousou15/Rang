@tool
extends "res://decor/effets/effet_chromatique_base.gd"

const SHADER := preload("res://decor/effets/motifs_chromatiques.gdshader")

@export_group("Motif au sol")
@export_enum("Reflets irisés", "Fissures", "Flux") var type_motif := 0
@export var couleur := Color(0.34, 0.85, 0.95, 1.0)
@export var couleur_secondaire := Color(0.89, 0.39, 0.90, 1.0)
@export var dimensions := Vector2(4.0, 3.0)
@export_range(0.0, 1.0, 0.01) var intensite := 0.35
@export_range(0.0, 1.0, 0.01) var vitesse := 0.18
@export_range(0.3, 3.0, 0.05) var echelle := 1.1
@export_range(0.3, 2.5, 0.05) var densite := 1.0
@export_range(0.005, 0.3, 0.005) var hauteur := 0.035

func _reglages() -> Array:
	return [type_motif, couleur, couleur_secondaire, dimensions, intensite,
		vitesse, echelle, densite, hauteur]

func _construire() -> void:
	var plan := PlaneMesh.new()
	plan.size = Vector2(maxf(dimensions.x, 0.1), maxf(dimensions.y, 0.1))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("type_motif", type_motif)
	mat.set_shader_parameter("couleur", couleur)
	mat.set_shader_parameter("couleur_secondaire", couleur_secondaire)
	mat.set_shader_parameter("intensite", intensite)
	mat.set_shader_parameter("vitesse", vitesse)
	mat.set_shader_parameter("echelle", echelle)
	mat.set_shader_parameter("densite", densite)
	mat.set_shader_parameter("phase", _phase)
	var motif := _ajouter_mesh("Motif", plan, mat)
	motif.position.y = hauteur
