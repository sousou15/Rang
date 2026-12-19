@tool
extends "res://decor/effets/effet_chromatique_base.gd"

@export_group("Lumière pulsée")
@export var couleur := Color(0.45, 0.94, 0.77, 1.0)
@export_range(0.0, 6.0, 0.05) var intensite := 1.35
@export_range(0.2, 12.0, 0.1) var rayon := 3.0
@export_range(0.0, 5.0, 0.05) var hauteur := 0.65
@export_range(0.0, 0.95, 0.01) var amplitude := 0.55
@export_range(0.05, 2.0, 0.05) var vitesse := 0.22
@export var ombres := false
@export_group("Halo facultatif")
@export var halo_visible := true
@export_range(0.05, 3.0, 0.05) var taille_halo := 0.52
@export_range(0.0, 1.0, 0.01) var intensite_halo := 0.42
var _lumiere: OmniLight3D
var _halo: MeshInstance3D
var _materiau: StandardMaterial3D

func _reglages() -> Array:
	return [couleur, intensite, rayon, hauteur, amplitude, vitesse,
		ombres, halo_visible, taille_halo, intensite_halo]

func _construire() -> void:
	_lumiere = OmniLight3D.new()
	_lumiere.name = "Lumiere"
	_lumiere.light_color = couleur
	_lumiere.light_energy = intensite
	_lumiere.omni_range = rayon
	_lumiere.omni_attenuation = 1.5
	_lumiere.shadow_enabled = ombres
	_lumiere.position.y = hauteur
	_visuel.add_child(_lumiere)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.70),
		Color(1.0, 1.0, 1.0, 0.20), Color(1.0, 1.0, 1.0, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	_materiau = StandardMaterial3D.new()
	_materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materiau.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_materiau.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_materiau.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_materiau.albedo_texture = texture
	_materiau.albedo_color = Color(couleur.r, couleur.g, couleur.b, intensite_halo)
	var plane := QuadMesh.new()
	plane.size = Vector2.ONE * taille_halo
	_halo = _ajouter_mesh("Halo", plane, _materiau)
	_halo.position.y = hauteur
	_halo.visible = halo_visible
	_animer(0.0)

func _animer(_delta: float) -> void:
	if not is_instance_valid(_lumiere) or not is_instance_valid(_halo):
		return
	var respiration := 0.5 + 0.5 * sin(_temps * TAU * vitesse + _phase)
	var facteur := 1.0 - amplitude + amplitude * respiration
	_lumiere.light_energy = intensite * facteur
	_halo.scale = Vector3.ONE * (0.85 + 0.25 * respiration)
	_materiau.albedo_color = Color(couleur.r, couleur.g, couleur.b,
		intensite_halo * couleur.a * facteur)
