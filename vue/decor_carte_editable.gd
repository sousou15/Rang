extends DecorCarteRang
## Variante avec des noeuds persistants, éditables dans l'éditeur 3D.
## Les autres cartes continuent d'utiliser DecorCarteRang directement.


func _ready() -> void:
	if carte == null:
		push_error("Carte éditable sans CarteMonde : " + name)
		return

	grille = Grille.new(carte)
	vegetation_basse = get_node("VegetationBasse") as Node3D
	obstacles_visuels = get_node("Obstacles") as Node3D
	bordures = get_node("Bordures") as Node3D
	sorties_visuelles = get_node("Sorties") as Node3D
	pont_tactique = get_node_or_null("TraitsPont") as Node3D

	var sol := get_node("Sol") as MeshInstance3D
	# Une instance de combat ne doit pas modifier le matériau d'une
	# autre instance de la même carte.
	materiau_sol = sol.material_override.duplicate() as ShaderMaterial
	sol.material_override = materiau_sol
	preparer_masque()
	changer_mode(false)

	# L'aperçu possède sa caméra et sa lumière pour l'édition.
	# En exploration/combat, les contrôleurs existants restent maîtres.
	var apercu := get_node("Camera") as Camera3D
	var lumiere := get_node("Lumiere") as DirectionalLight3D
	if get_parent() == get_tree().root:
		camera_apercu = apercu
		cadrer_camera(camera_apercu)
		camera_apercu.make_current()
		regler_lumiere(lumiere)
		lumiere.show()
		get_window().title = "%s — T : mode tactique" % carte.nom
	else:
		if apercu.is_current():
			apercu.clear_current(false)
		lumiere.hide()


func cadrer_camera(camera: Camera3D, combat := false) -> void:
	var reference := get_node_or_null("Camera") as Camera3D
	var environnement: Environment
	if reference != null:
		environnement = reference.environment

	super.cadrer_camera(camera, combat)

	if environnement != null:
		camera.environment = environnement.duplicate() as Environment


func regler_lumiere(lumiere: DirectionalLight3D) -> void:
	var reference := get_node_or_null("Lumiere") as DirectionalLight3D
	if reference == null:
		super.regler_lumiere(lumiere)
		return

	if lumiere == reference:
		return

	lumiere.global_rotation = reference.global_rotation
	lumiere.light_color = reference.light_color
	lumiere.light_energy = reference.light_energy
	lumiere.light_specular = reference.light_specular
	lumiere.shadow_enabled = reference.shadow_enabled


func changer_mode(actif: bool) -> void:
	super.changer_mode(actif)
	for enfant in get_children():
		if enfant is EauOrganique:
			enfant.changer_mode_eau(actif)
