extends DecorCarteRang
## Prototype de carte construite dans l'éditeur.
## Phase 3.3 : aucun fichier de données du monde n'est modifié.

const EAU_EDITABLE := preload("res://vue/eau_editable.gd")

@onready var edition = $Edition
var aide_apercu := false
var filtrer_sorties_monde := false
var directions_sorties_monde: Array[Vector2i] = []


# Appelé avant _ready par l'exploration. F6/Atlas conservent tous les marqueurs.
func configurer_sorties_monde(directions: Array[Vector2i]) -> void:
	filtrer_sorties_monde = true
	directions_sorties_monde.assign(directions)


func _ready() -> void:
	var est_apercu := get_parent() == get_tree().root
	var analyse: Dictionary = edition.analyser_marqueurs()
	if est_apercu or carte == null:
		# Ressource indépendante, uniquement en mémoire pendant l'aperçu F6.
		carte = CarteMonde.new()
		carte.nom = name
		carte.plan = edition.construire_plan(analyse)
		carte.sorties_configurees = true
		carte.sorties = analyse["sorties"]
		carte.case_arrivee = analyse["arrivee"]
	else:
		# Une donnée publiée doit correspondre aux marqueurs de la scène.
		if carte.plan.strip_edges() != edition.construire_plan(analyse) \
				or carte.sorties != analyse["sorties"] \
				or carte.case_arrivee != analyse["arrivee"] \
				or not carte.sorties_configurees:
			push_error("CarteTemplate : plan et empreintes incohérents. Régénérer les données avant intégration.")

	grille = Grille.new(carte)
	vegetation_basse = $VegetationBasse
	obstacles_visuels = $Obstacles
	bordures = $Bordures
	sorties_visuelles = $Sorties
	_creer_fleches_sorties()
	materiau_sol = edition.appliquer_sol()
	changer_mode(false)

	var camera := $Camera as Camera3D
	var lumiere := $Lumiere as DirectionalLight3D
	if est_apercu:
		camera_apercu = camera
		cadrer_camera(camera)
		camera.make_current()
		get_window().title = "%s — T : tactique | H : empreintes" % name
		print("Aperçu : %d × %d, %d obstacles, %d eau, %d A, %d B, %d sorties. T : tactique, H : aides." % [
			grille.largeur, grille.hauteur, grille.obstacles.size(), grille.trous.size(),
			carte.cases_de("A").size(), carte.cases_de("B").size(), carte.sorties.size()
		])
		for erreur in analyse["erreurs"]:
			push_warning(erreur)
	else:
		if camera.is_current():
			camera.clear_current(false)
		lumiere.hide()


func changer_mode(actif: bool) -> void:
	super.changer_mode(actif)
	for enfant in $Eau.get_children():
		if enfant is EAU_EDITABLE:
			enfant.changer_mode_eau(actif)
	if camera_apercu != null:
		_actualiser_aides_apercu()


# Une flèche discrète par groupe contigu de cases de sortie. Les données
# sont celles du même CarteMonde que le serveur utilisera ensuite.
func _creer_fleches_sorties() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 0.96, 0.89, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var traites := {}
	for cellule in carte.sorties:
		if traites.has(cellule):
			continue
		var dir := carte.direction_sortie(cellule)
		if dir == Vector2i.ZERO:
			continue
		if filtrer_sorties_monde and dir not in directions_sorties_monde:
			continue
		var cote := Vector2i(-dir.y, dir.x)
		var debut := cellule
		while carte.direction_sortie(debut - cote) == dir:
			debut -= cote
		var fin := debut
		while carte.direction_sortie(fin + cote) == dir:
			fin += cote
		var c := debut
		while true:
			traites[c] = true
			if c == fin:
				break
			c += cote
		var centre := (grille.cellule_vers_position(debut) + grille.cellule_vers_position(fin)) * 0.5
		centre.y = 0.08
		var avant := Vector3(dir.x, 0, dir.y)
		var lateral := Vector3(cote.x, 0, cote.y)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in [centre + avant * 0.40, centre - avant * 0.28 + lateral * 0.38, centre - avant * 0.14,
				centre + avant * 0.40, centre - avant * 0.14, centre - avant * 0.28 - lateral * 0.38]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(p)
		var fleche := MeshInstance3D.new()
		fleche.name = "FlecheSortie"
		fleche.mesh = surface.commit()
		fleche.material_override = mat
		fleche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sorties_visuelles.add_child(fleche)


func _actualiser_aides_apercu() -> void:
	edition.afficher_aide(false, aide_apercu, aide_apercu or mode_tactique, not aide_apercu)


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
			_actualiser_aides_apercu()
