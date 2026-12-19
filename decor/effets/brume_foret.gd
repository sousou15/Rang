@tool
extends "res://decor/effets/effet_ambiance.gd"

const SHADER := preload("res://decor/effets/brume_foret.gdshader")

@export_group("Brume")
@export var couleur := Color(0.34, 0.53, 0.67, 1.0)
@export var dimensions := Vector2(7.0, 4.5)
@export_range(0.0, 0.6, 0.01) var intensite := 0.19
@export_range(0.0, 0.5, 0.01) var vitesse := 0.10
@export_range(0.2, 2.0, 0.05) var echelle := 0.85
@export_range(0.04, 1.0, 0.01) var hauteur := 0.12

func _reglages() -> Array:
	return [couleur, dimensions, intensite, vitesse, echelle, hauteur, visible_en_combat]

func _actualiser() -> void:
	for i in range(2):
		var voile := get_node_or_null("VoileBas" if i == 0 else "VoileHaut") as MeshInstance3D
		if voile == null:
			continue
		var plan := PlaneMesh.new()
		plan.size = Vector2(maxf(dimensions.x, 0.2), maxf(dimensions.y, 0.2))
		voile.mesh = plan
		voile.position.y = hauteur + float(i) * 0.17
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.render_priority = 2 + i
		mat.set_shader_parameter("couleur", couleur)
		mat.set_shader_parameter("intensite", intensite)
		mat.set_shader_parameter("vitesse", vitesse)
		mat.set_shader_parameter("echelle", echelle)
		mat.set_shader_parameter("couche", float(i))
		voile.material_override = mat

func _appliquer_visibilite(montrer: bool) -> void:
	for voile in get_children():
		if voile is MeshInstance3D:
			voile.visible = montrer and intensite > 0.0
