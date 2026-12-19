@tool
extends "res://decor/effets/effet_chromatique_base.gd"

const SHADER := preload("res://decor/effets/papillons_chromatiques.gdshader")
@export_group("Papillons")
@export var couleur := Color(0.32, 0.91, 0.95, 1.0)
@export var couleur_secondaire := Color(0.80, 0.48, 1.0, 1.0)
@export_range(1, 16, 1) var quantite := 6
@export_range(0.12, 0.8, 0.01) var taille := 0.25
@export_range(0.3, 5.0, 0.1) var rayon := 1.6
@export_range(0.1, 4.0, 0.05) var hauteur := 0.7
@export_range(0.05, 2.0, 0.05) var vitesse := 0.48
@export_range(1.0, 10.0, 0.1) var frequence_ailes := 4.4
@export_range(0.0, 2.0, 0.05) var intensite := 1.0
var _papillons: Array[MeshInstance3D] = []

func _reglages() -> Array:
	return [couleur, couleur_secondaire, quantite, taille, rayon, hauteur,
		vitesse, frequence_ailes, intensite]

func _construire() -> void:
	_papillons.clear()
	var plane := PlaneMesh.new()
	plane.size = Vector2(taille, taille * 0.85)
	plane.subdivide_width = 8
	plane.subdivide_depth = 4
	for i in range(clampi(quantite, 1, 16)):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("couleur", couleur)
		mat.set_shader_parameter("couleur_secondaire", couleur_secondaire)
		mat.set_shader_parameter("intensite", intensite)
		mat.set_shader_parameter("frequence_ailes", frequence_ailes * (0.85 + 0.08 * (i % 5)))
		mat.set_shader_parameter("decalage", float(i) * 2.4 + _phase)
		var papillon := _ajouter_mesh("Papillon%d" % i, plane, mat)
		papillon.extra_cull_margin = taille
		_papillons.append(papillon)
	_animer(0.0)

func _animer(_delta: float) -> void:
	for i in range(_papillons.size()):
		var p := _papillons[i]
		var phase := _phase + float(i) * 2.399963
		var t := _temps * vitesse * (0.65 + float(i % 4) * 0.13) + phase
		var r := rayon * (0.40 + 0.12 * float(i % 5))
		var x := cos(t) * r + sin(t * 2.1 + phase) * rayon * 0.14
		var z := sin(t * 1.11) * r + cos(t * 1.78 + phase) * rayon * 0.14
		var y := maxf(0.12, hauteur + sin(t * 2.3 + phase) * 0.28 + cos(t * 1.1) * 0.14)
		p.position = Vector3(x, y, z)
		p.rotation.y = -t + PI * 0.5
		p.rotation.z = sin(t * 1.4) * 0.23
