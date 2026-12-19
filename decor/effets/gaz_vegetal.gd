@tool
extends "res://decor/effets/effet_chromatique_base.gd"

const SHADER := preload("res://decor/effets/gaz_vegetal.gdshader")

@export_group("Gaz végétal")
@export var couleur := Color(0.36, 0.84, 0.52, 1.0)
@export_range(0.0, 1.0, 0.01) var intensite := 0.60
@export_range(1, 12, 1) var bouffees := 6
@export_range(0.1, 4.0, 0.05) var taille := 1.35
@export_range(0.0, 5.0, 0.05) var hauteur_emission := 0.4
@export_range(0.2, 6.0, 0.05) var hauteur_montee := 1.8
@export_range(1.0, 12.0, 0.1) var duree_bouffee := 3.5
@export_range(0.0, 10.0, 0.1) var pause_entre_bouffees := 2.0
@export_range(0.05, 2.0, 0.05) var vitesse := 0.5
@export var direction_vent := Vector2(0.6, 0.2)

var _nuages: Array[MeshInstance3D] = []

func _reglages() -> Array:
	return [couleur, intensite, bouffees, taille, hauteur_emission, hauteur_montee,
		duree_bouffee, pause_entre_bouffees, vitesse, direction_vent]

func _construire() -> void:
	_nuages.clear()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for i in range(clampi(bouffees, 1, 12)):
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("couleur", couleur)
		mat.set_shader_parameter("intensite", intensite)
		mat.set_shader_parameter("phase", _phase + i * 6.3)
		mat.set_shader_parameter("vitesse", vitesse)
		_nuages.append(_ajouter_mesh("Bouffee%d" % i, quad, mat))
	_animer(0.0)

func _animer(_delta: float) -> void:
	var duree := maxf(duree_bouffee, 0.1)
	var cycle := duree + maxf(pause_entre_bouffees, 0.0) + 0.6
	for i in range(_nuages.size()):
		var nuage := _nuages[i]
		var lancement := float(i) / float(maxi(_nuages.size() - 1, 1)) * 0.6
		var age_s := fposmod(_temps * maxf(vitesse, 0.05) * 2.0 + _phase - lancement, cycle)
		var age := age_s / duree
		nuage.visible = age < 1.0
		if age >= 1.0:
			continue
		var angle := float(i) * 2.399963 + _phase
		nuage.position = Vector3(direction_vent.x * age + cos(angle) * age * 0.35,
			hauteur_emission + age * hauteur_montee, direction_vent.y * age + sin(angle) * age * 0.35)
		nuage.scale = Vector3.ONE * maxf(0.01, taille * (0.25 + 0.75 * age))
		(nuage.material_override as ShaderMaterial).set_shader_parameter("age", age)
