extends DecorCarteRang
## Prototype de carte construite dans l'éditeur.
## Phase 3.1/3.2 : aucun fichier de données du monde n'est modifié.

@onready var edition = $Edition
var aide_apercu := false


func _ready() -> void:
	var est_apercu := get_parent() == get_tree().root
	if est_apercu or carte == null:
		# Ressource indépendante, uniquement en mémoire pendant l'aperçu F6.
		carte = CarteMonde.new()
		carte.nom = name
		carte.plan = edition.construire_plan()
		carte.sorties_configurees = true
		carte.case_arrivee = Vector2i(edition.largeur / 2, edition.hauteur / 2)
	else:
		# La phase d'intégration vérifiera également l'eau, les sorties et les placements.
		var dimensions_carte := Vector2i(carte.largeur(), carte.hauteur())
		if dimensions_carte != edition.dimensions() or carte.cases_de("#") != edition.cases_bloquees():
			push_error("CarteTemplate : plan et empreintes incohérents. Régénérer les données avant intégration.")

	grille = Grille.new(carte)
	vegetation_basse = $VegetationBasse
	obstacles_visuels = $Obstacles
	bordures = $Bordures
	sorties_visuelles = $Sorties
	materiau_sol = edition.appliquer_sol()
	changer_mode(false)

	var camera := $Camera as Camera3D
	var lumiere := $Lumiere as DirectionalLight3D
	if est_apercu:
		camera_apercu = camera
		cadrer_camera(camera)
		camera.make_current()
		get_window().title = "%s — T : tactique | H : empreintes" % name
		print("Aperçu de carte : %d × %d, %d cases bloquées. T : tactique, H : empreintes." % [
			grille.largeur, grille.hauteur, grille.obstacles.size()
		])
	else:
		if camera.is_current():
			camera.clear_current(false)
		lumiere.hide()


func cadrer_camera(camera: Camera3D, _combat := false) -> void:
	var reference := $Camera as Camera3D
	var environnement := reference.environment
	# Même cadrage pour les deux modes.
	super.cadrer_camera(camera, false)
	camera.environment = environnement.duplicate() as Environment if environnement != null else camera.environment


func regler_lumiere(lumiere: DirectionalLight3D) -> void:
	var reference := $Lumiere as DirectionalLight3D
	if lumiere == reference:
		return
	lumiere.global_rotation = reference.global_rotation
	lumiere.light_color = reference.light_color
	lumiere.light_energy = reference.light_energy
	lumiere.light_specular = reference.light_specular
	lumiere.shadow_enabled = reference.shadow_enabled


func _unhandled_key_input(event: InputEvent) -> void:
	if camera_apercu == null or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_T:
			changer_mode(not mode_tactique)
		KEY_H:
			aide_apercu = not aide_apercu
			edition.afficher_aide(false, aide_apercu)
