class_name Decor
extends Node
# Le fond peint derrière la 3D et le cadrage de la caméra.

const TAILLE_CAMERA := 13.56
const DECALAGE_CAMERA := -0.15
# Cadrage du plateau : réduit et remonté pour laisser une bande au HUD
const ZOOM_GRILLE := 0.88
const REMONTEE_GRILLE := 1.1
const RATIO_FOND := 16.0 / 9.0
const FOND := preload("res://decor/fond_clairiere.png")

var camera: Camera3D
var fond_3d := MeshInstance3D.new()


# Image peinte dessinée derrière la 3D (quad collé à la caméra).
# Le Decor doit déjà être dans la scène (add_child) avant cet appel.
func preparer(p_camera: Camera3D) -> void:
	camera = p_camera
	var plan := QuadMesh.new()
	plan.size = Vector2(TAILLE_CAMERA * RATIO_FOND, TAILLE_CAMERA)
	var materiau := StandardMaterial3D.new()
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.albedo_texture = FOND
	fond_3d.mesh = plan
	fond_3d.material_override = materiau
	camera.add_child(fond_3d)
	# La vue descend (le plateau monte) ; le fond reste centré sur la vue
	camera.v_offset = DECALAGE_CAMERA - REMONTEE_GRILLE
	fond_3d.position = Vector3(0, camera.v_offset, -200)

	var environnement := Environment.new()
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color(0.3, 0.3, 0.3)
	camera.environment = environnement

	get_viewport().size_changed.connect(ajuster_camera)
	ajuster_camera()


# Le plateau garde la même part de la hauteur de l'écran ; le fond est agrandi
# si la fenêtre est plus large que 16:9
func ajuster_camera() -> void:
	var taille := get_viewport().get_visible_rect().size
	var agrandissement := maxf(1.0, taille.x / taille.y / RATIO_FOND)
	camera.size = TAILLE_CAMERA / ZOOM_GRILLE
	fond_3d.scale = Vector3.ONE * agrandissement / ZOOM_GRILLE
