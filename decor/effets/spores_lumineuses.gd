@tool
extends "res://decor/effets/effet_ambiance.gd"

const HALO := preload("res://decor/effets/halo_ambiance.gd")

@export_group("Spores")
@export var couleur := Color(1.0, 0.81, 0.40, 1.0)
@export var couleur_secondaire := Color(0.42, 0.94, 1.0, 1.0)
@export_range(1, 150, 1) var quantite := 36
@export var dimensions := Vector2(4.0, 4.0)
@export_range(0.05, 0.4, 0.01) var taille := 0.105
@export_range(0.0, 4.0, 0.05) var hauteur_emission := 0.35
@export_range(0.02, 0.7, 0.01) var vitesse := 0.18
@export_range(2.0, 15.0, 0.5) var duree := 7.0

func _reglages() -> Array:
	return [couleur, couleur_secondaire, quantite, dimensions, taille,
		hauteur_emission, vitesse, duree, visible_en_combat]

func _actualiser() -> void:
	var p := get_node_or_null("Particules") as GPUParticles3D
	if p == null:
		return
	var rayon := Vector2(maxf(dimensions.x, 0.2), maxf(dimensions.y, 0.2)) * 0.5
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(rayon.x, 0.22, rayon.y)
	mat.emission_shape_offset = Vector3(0, hauteur_emission + 0.22, 0)
	mat.direction = Vector3.UP
	mat.spread = 36.0
	mat.initial_velocity_min = vitesse * 0.45
	mat.initial_velocity_max = vitesse * 1.5
	mat.gravity = Vector3(0, 0.008, 0)
	mat.lifetime_randomness = 0.24
	mat.scale_min = 0.58
	mat.scale_max = 1.18
	var vie := Gradient.new()
	vie.offsets = PackedFloat32Array([0.0, 0.15, 0.73, 1.0])
	vie.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.68), Color(1, 1, 1, 0)])
	var rampe := GradientTexture1D.new()
	rampe.gradient = vie
	mat.color_ramp = rampe
	var couleurs := Gradient.new()
	couleurs.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	couleurs.colors = PackedColorArray([couleur, couleur, couleur_secondaire])
	var rampe_initiale := GradientTexture1D.new()
	rampe_initiale.gradient = couleurs
	mat.color_initial_ramp = rampe_initiale
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * taille
	quad.material = HALO.materiau_halo(true)
	p.draw_pass_1 = quad
	p.amount = quantite
	p.lifetime = duree
	p.preprocess = duree
	p.local_coords = true
	p.fixed_fps = 30
	var marge := vitesse * duree * 1.5 + 0.7
	p.visibility_aabb = AABB(Vector3(-rayon.x - marge, 0, -rayon.y - marge),
		Vector3(2.0 * (rayon.x + marge), hauteur_emission + marge + 1.5,
		2.0 * (rayon.y + marge)))
	p.restart()

func _appliquer_visibilite(montrer: bool) -> void:
	var p := get_node_or_null("Particules") as GPUParticles3D
	if p != null:
		p.visible = montrer
		if p.emitting != montrer:
			p.emitting = montrer
