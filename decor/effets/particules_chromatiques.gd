@tool
extends "res://decor/effets/effet_chromatique_base.gd"

@export_group("Particules")
@export_enum("Pollen", "Spores", "Fragments") var type_particule := 0
@export var couleur := Color(1.0, 0.76, 0.22, 1.0)
@export var couleur_secondaire := Color(1.0, 0.96, 0.48, 1.0)
@export var dimensions := Vector2(2.4, 2.4)
@export_range(1, 150, 1) var quantite := 35
@export_range(0.01, 0.6, 0.01) var taille := 0.085
@export_range(0.0, 4.0, 0.05) var hauteur_emission := 0.35
@export_range(0.02, 2.0, 0.01) var vitesse := 0.2
@export_range(1.0, 15.0, 0.25) var duree := 6.0
@export_range(0.0, 1.0, 0.01) var intensite := 0.85
@export var direction_vent := Vector2(0.1, 0.0)
var _particules: GPUParticles3D

func _reglages() -> Array:
	return [type_particule, couleur, couleur_secondaire, dimensions, quantite,
		taille, hauteur_emission, vitesse, duree, intensite, direction_vent]

func _construire() -> void:
	var p := GPUParticles3D.new()
	p.name = "Particules"
	p.emitting = false
	p.amount = clampi(quantite, 1, 150)
	p.lifetime = maxf(1.0, duree)
	p.preprocess = p.lifetime
	p.fixed_fps = 30
	p.local_coords = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position.y = hauteur_emission
	var rayon := Vector2(maxf(0.1, dimensions.x), maxf(0.1, dimensions.y)) * 0.5
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(rayon.x, 0.18, rayon.y)
	mat.direction = Vector3(direction_vent.x, 0.45 if type_particule == 0 else 1.0, direction_vent.y).normalized()
	mat.spread = 65.0 if type_particule == 0 else 25.0
	mat.initial_velocity_min = vitesse * 0.45
	mat.initial_velocity_max = vitesse * 1.4
	mat.gravity = Vector3(direction_vent.x * 0.025, 0.003 if type_particule == 0 else 0.012, direction_vent.y * 0.025)
	mat.lifetime_randomness = 0.3
	mat.scale_min = 0.55
	mat.scale_max = 1.35
	if type_particule == 2:
		mat.angle_min = -45.0
		mat.angle_max = 45.0
		mat.angular_velocity_min = -30.0
		mat.angular_velocity_max = 30.0
	var vie := Gradient.new()
	vie.offsets = PackedFloat32Array([0.0, 0.16, 0.62, 1.0])
	vie.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, intensite),
		Color(1, 1, 1, intensite * 0.7), Color(1, 1, 1, 0)])
	var rampe := GradientTexture1D.new()
	rampe.gradient = vie
	mat.color_ramp = rampe
	var palette := Gradient.new()
	palette.colors = PackedColorArray([couleur, couleur_secondaire])
	var couleurs := GradientTexture1D.new()
	couleurs.gradient = palette
	mat.color_initial_ramp = couleurs
	p.process_material = mat
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * taille
	quad.material = _materiau()
	p.draw_pass_1 = quad
	var marge := (vitesse * duree * 1.5 + duree * duree * 0.025 *
		(1.0 + direction_vent.length()) + 1.0)
	p.visibility_aabb = AABB(Vector3(-rayon.x - marge, -marge, -rayon.y - marge),
		Vector3(2.0 * (rayon.x + marge), 2.0 * marge, 2.0 * (rayon.y + marge)))
	_visuel.add_child(p)
	_particules = p

func _materiau() -> StandardMaterial3D:
	# Petits disques pour le pollen, cœurs lumineux pour les spores,
	# losanges irréguliers pour les fragments de couleur.
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var q := Vector2(float(x) - 31.5, float(y) - 31.5) / 31.5
			var distance := q.length()
			if type_particule == 2:
				distance = (absf(q.x) + 0.72 * absf(q.y)) * 1.3
			var alpha := pow(clampf(1.0 - distance, 0.0, 1.0), 2.5)
			if type_particule == 2:
				alpha = 1.0 - smoothstep(0.46, 1.0, distance)
			var coeur := 0.64 + 0.36 * (1.0 - smoothstep(0.0, 0.42, distance))
			image.set_pixel(x, y, Color(coeur, coeur, coeur, alpha))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	return mat

func _sur_visibilite(montrer: bool) -> void:
	if is_instance_valid(_particules):
		_particules.emitting = montrer and intensite > 0.0
		_particules.visible = montrer and intensite > 0.0
