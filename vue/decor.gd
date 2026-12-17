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
# Couleur derrière la grille quand une carte n'a pas encore d'image
const COULEUR_SANS_FOND := Color(0.2, 0.14, 0.26)

var camera: Camera3D
# Reste vide quand la carte n'a pas d'image
var fond_3d: MeshInstance3D


# Image peinte dessinée derrière la 3D (quad collé à la caméra).
# Sans image (p_fond vide), on garde juste un fond de couleur unie.
# Le Decor doit déjà être dans la scène (add_child) avant cet appel.
func preparer(p_camera: Camera3D, p_fond: Texture2D = FOND) -> void:
	camera = p_camera
	# La vue descend (le plateau monte) ; le fond reste centré sur la vue
	camera.v_offset = DECALAGE_CAMERA - REMONTEE_GRILLE

	var environnement := Environment.new()
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color(0.3, 0.3, 0.3)

	if p_fond != null:
		var plan := QuadMesh.new()
		plan.size = Vector2(TAILLE_CAMERA * RATIO_FOND, TAILLE_CAMERA)
		var materiau := StandardMaterial3D.new()
		materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		materiau.albedo_texture = p_fond
		fond_3d = MeshInstance3D.new()
		fond_3d.mesh = plan
		fond_3d.material_override = materiau
		camera.add_child(fond_3d)
		fond_3d.position = Vector3(0, camera.v_offset, -200)
	else:
		environnement.background_mode = Environment.BG_COLOR
		environnement.background_color = COULEUR_SANS_FOND

	camera.environment = environnement

	get_viewport().size_changed.connect(ajuster_camera)
	ajuster_camera()


# Quand le décor est retiré (changement de carte), on retire aussi
# le fond collé à la caméra, sinon il resterait affiché.
func _exit_tree() -> void:
	if fond_3d != null:
		fond_3d.queue_free()


# Le plateau garde la même part de la hauteur de l'écran ; le fond est agrandi
# si la fenêtre est plus large que 16:9
func ajuster_camera() -> void:
	var taille := get_viewport().get_visible_rect().size
	var agrandissement := maxf(1.0, taille.x / taille.y / RATIO_FOND)
	camera.size = TAILLE_CAMERA / ZOOM_GRILLE
	if fond_3d != null:
		fond_3d.scale = Vector3.ONE * agrandissement / ZOOM_GRILLE
