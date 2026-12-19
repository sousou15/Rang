@tool
extends "res://decor/effets/effet_chromatique_base.gd"

const SHADER := preload("res://decor/effets/brume_chromatique.gdshader")

@export_group("Brume")
@export var couleur := Color(0.15, 0.36, 0.72, 1.0)
@export var couleur_secondaire := Color(0.34, 0.66, 0.92, 1.0)
@export var dimensions := Vector2(8.0, 5.5)
@export_range(0.0, 0.8, 0.01) var intensite := 0.42
@export_range(1, 4, 1) var couches := 3
@export_range(0.0, 1.0, 0.01) var vitesse := 0.14
@export_range(0.1, 2.5, 0.05) var echelle := 0.85
@export_range(0.03, 2.0, 0.01) var hauteur := 0.09
@export_range(0.05, 0.8, 0.01) var espacement := 0.22
@export_range(0.0, 0.5, 0.01) var ondulation_verticale := 0.035
@export var grisaille := false
var _voiles: Array[MeshInstance3D] = []

func _reglages() -> Array:
	return [couleur, couleur_secondaire, dimensions, intensite, couches,
		vitesse, echelle, hauteur, espacement, ondulation_verticale, grisaille]

func _construire() -> void:
	_voiles.clear()
	for i in range(clampi(couches, 1, 4)):
		var plan := PlaneMesh.new()
		plan.size = Vector2(maxf(dimensions.x, 0.2), maxf(dimensions.y, 0.2))
		plan.size *= 1.0 - 0.09 * float(i)
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("couleur", couleur)
		mat.set_shader_parameter("couleur_secondaire", couleur_secondaire)
		mat.set_shader_parameter("intensite", intensite * pow(0.76, float(i)))
		mat.set_shader_parameter("vitesse", vitesse)
		mat.set_shader_parameter("echelle", echelle)
		mat.set_shader_parameter("couche", float(i))
		mat.set_shader_parameter("phase", _phase)
		mat.set_shader_parameter("grisaille", grisaille)
		var voile := _ajouter_mesh("Voile%d" % i, plan, mat)
		voile.position.y = hauteur + float(i) * espacement
		_voiles.append(voile)

func _animer(_delta: float) -> void:
	for i in range(_voiles.size()):
		var amplitude := minf(ondulation_verticale * (0.25 + float(i) * 0.45), hauteur + float(i) * espacement - 0.015)
		_voiles[i].position.y = hauteur + float(i) * espacement + maxf(amplitude, 0.0) * sin(_temps * vitesse * 3.2 + _phase + i * 0.8)
