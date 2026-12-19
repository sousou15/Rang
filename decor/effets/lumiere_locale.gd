@tool
extends "res://decor/effets/effet_ambiance.gd"

const HALO := preload("res://decor/effets/halo_ambiance.gd")

@export_group("Lumière")
@export var couleur := Color(0.95, 0.35, 1.0, 1.0)
@export_range(0.0, 8.0, 0.05) var energie := 1.45
@export_range(0.2, 14.0, 0.1) var rayon := 3.4
@export_range(0.0, 10.0, 0.05) var hauteur := 1.55
@export var ombres := false
@export_range(0.0, 0.4, 0.01) var scintillement := 0.10
@export_range(0.0, 3.0, 0.05) var vitesse := 0.65
@export_group("Halo")
@export var halo_visible := true
@export_range(0.05, 3.0, 0.05) var taille_halo := 0.52
@export_range(0.0, 1.0, 0.01) var intensite_halo := 0.24

var _temps := 0.0
var _phase := 0.0

func _reglages() -> Array:
	return [couleur, energie, rayon, hauteur, ombres, scintillement, vitesse,
		halo_visible, taille_halo, intensite_halo, visible_en_combat]

func _actualiser() -> void:
	var lumiere := get_node_or_null("Lumiere") as OmniLight3D
	var halo := get_node_or_null("Halo") as MeshInstance3D
	if lumiere == null or halo == null:
		return
	lumiere.position.y = hauteur
	lumiere.light_color = couleur
	lumiere.light_energy = energie
	lumiere.omni_range = rayon
	lumiere.omni_attenuation = 1.5
	lumiere.shadow_enabled = ombres
	halo.position.y = hauteur
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * taille_halo
	halo.mesh = quad
	var mat := HALO.materiau_halo(false)
	mat.albedo_color = Color(couleur.r, couleur.g, couleur.b, intensite_halo * couleur.a)
	mat.render_priority = 4
	halo.material_override = mat
	# Deux instances proches ne doivent pas scintiller ensemble.
	_phase = float(get_instance_id() % 101) * 0.19

func _appliquer_visibilite(montrer: bool) -> void:
	if has_node("Lumiere"):
		$Lumiere.visible = montrer and energie > 0.0
	if has_node("Halo"):
		$Halo.visible = montrer and halo_visible and intensite_halo > 0.0

func _animer(delta: float) -> void:
	_temps += delta * vitesse
	if not _visible_effet:
		return
	var lumiere := get_node_or_null("Lumiere") as OmniLight3D
	if lumiere == null or not lumiere.visible:
		return
	var modulation := 0.65 * sin(_temps * 2.3 + _phase) + 0.35 * sin(_temps * 4.7 - _phase)
	var facteur := 1.0 + scintillement * modulation
	lumiere.light_energy = energie * facteur
