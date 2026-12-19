class_name DecorCarteRang
extends Node3D
# Décor partagé exploration/combat, sans modification de la grille.
const SHADER_SOL := preload("res://vue/sol_tactique.gdshader")
const SHADER_EAU := preload("res://vue/eau.gdshader")
const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const PRECISION := 6
const DISTANCE_MAX := 8.0

@export var carte: CarteMonde
@export var texture_sol: Texture2D
@export var dimensions_texture := Vector2(24, 24)
@export var couleur_terre := Color(0.25, 0.42, 0.44)
@export var couleur_mousse := Color(0.33, 0.52, 0.42)
@export var couleur_lignes := Color(0.055, 0.13, 0.19)
@export var couleur_eau := Color(0.16, 0.12, 0.38)
@export var couleur_eau_claire := Color(0.26, 0.56, 0.65)
@export var couleur_lumiere := Color(0.80, 0.88, 1.0)
@export var couleur_ambiante := Color(0.65, 0.76, 0.85)
@export var couleur_rocher := Color(0.22, 0.31, 0.37)
@export var couleur_plante := Color(0.20, 0.64, 0.58)
@export var couleur_accent := Color(0.65, 0.23, 0.76)
# Dictionnaires éditables : pos X/Z, modèle GLB facultatif, type et taille.
@export var placements: Array[Dictionary] = []
@export var cases_pont: Array[Vector2i] = []
@export_enum("x", "z") var axe_pont := "x"

var grille: Grille
var materiau_sol: ShaderMaterial
var vegetation_basse: Node3D
var obstacles_visuels: Node3D
var bordures: Node3D
var sorties_visuelles: Node3D
var pont_tactique: Node3D
var mode_tactique := false
var camera_apercu: Camera3D
var cache_modeles := {}


func _ready() -> void:
	if carte == null:
		push_error("Décor sans CarteMonde : " + name)
		return
	grille = Grille.new(carte)
	vegetation_basse = Node3D.new()
	vegetation_basse.name = "VegetationBasse"
	add_child(vegetation_basse)
	obstacles_visuels = Node3D.new()
	obstacles_visuels.name = "Obstacles"
	add_child(obstacles_visuels)
	bordures = Node3D.new()
	bordures.name = "Bordures"
	add_child(bordures)
	creer_sol()
	creer_eau()
	creer_pont()
	creer_sorties()
	for entree in placements:
		poser_objet(entree)
	if get_parent() == get_tree().root:
		creer_apercu()


func creer_sol() -> void:
	var plan := PlaneMesh.new()
	plan.size = Vector2.ONE * maxi(grille.largeur, grille.hauteur) * 2.6
	materiau_sol = ShaderMaterial.new()
	materiau_sol.shader = SHADER_SOL
	materiau_sol.set_shader_parameter("sol_texture", texture_sol)
	materiau_sol.set_shader_parameter("taille_sol", plan.size)
	materiau_sol.set_shader_parameter("dimensions_texture", dimensions_texture)
	materiau_sol.set_shader_parameter("dimensions_carte", Vector2(grille.largeur, grille.hauteur))
	materiau_sol.set_shader_parameter("couleur_terre", couleur_terre)
	materiau_sol.set_shader_parameter("couleur_mousse", couleur_mousse)
	materiau_sol.set_shader_parameter("couleur_lignes", couleur_lignes)
	materiau_sol.set_shader_parameter("epaisseur_lignes", 0.026)
	materiau_sol.set_shader_parameter("largeur_degrade", 2.1)
	materiau_sol.set_shader_parameter("intrusion_vegetation", 3.2)
	var sol := MeshInstance3D.new()
	sol.name = "Sol"
	sol.mesh = plan
	sol.material_override = materiau_sol
	sol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sol)
	preparer_masque()


# Masque des cases et distance vers le contour irrégulier réel.
func preparer_masque() -> void:
	var masque := Image.create_empty(grille.largeur, grille.hauteur, false, Image.FORMAT_R8)
	var champ := Image.create_empty(grille.largeur * PRECISION, grille.hauteur * PRECISION, false, Image.FORMAT_R8)
	masque.fill(Color.BLACK)
	champ.fill(Color.BLACK)
	var segments: Array[Vector4] = []
	var cellules := grille.toutes_les_cellules()
	for c in cellules:
		masque.set_pixel(c.x, c.y, Color.WHITE)
		var x := float(c.x)
		var y := float(c.y)
		for direction in DIRECTIONS:
			if grille.cellule_existe(c + direction):
				continue
			match direction:
				Vector2i(-1, 0): segments.append(Vector4(x, y, x, y + 1.0))
				Vector2i(1, 0): segments.append(Vector4(x + 1.0, y, x + 1.0, y + 1.0))
				Vector2i(0, -1): segments.append(Vector4(x, y, x + 1.0, y))
				Vector2i(0, 1): segments.append(Vector4(x, y + 1.0, x + 1.0, y + 1.0))
	for c in cellules:
		for sy in PRECISION:
			for sx in PRECISION:
				var p := Vector2(c) + Vector2((sx + 0.5) / PRECISION, (sy + 0.5) / PRECISION)
				var d2 := DISTANCE_MAX * DISTANCE_MAX
				for s in segments:
					var dx := maxf(0.0, maxf(s.x - p.x, p.x - s.z))
					var dy := maxf(0.0, maxf(s.y - p.y, p.y - s.w))
					d2 = minf(d2, dx * dx + dy * dy)
				champ.set_pixel(c.x * PRECISION + sx, c.y * PRECISION + sy, Color(sqrt(d2) / DISTANCE_MAX, 0, 0))
	materiau_sol.set_shader_parameter("masque_carte", ImageTexture.create_from_image(masque))
	materiau_sol.set_shader_parameter("distance_bordure", ImageTexture.create_from_image(champ))
	materiau_sol.set_shader_parameter("distance_bordure_max", DISTANCE_MAX)
	materiau_sol.set_shader_parameter("utiliser_masque", true)


func changer_mode(actif: bool) -> void:
	mode_tactique = actif
	materiau_sol.set_shader_parameter("mode_tactique", actif)
	vegetation_basse.visible = not actif
	sorties_visuelles.visible = not actif
	if pont_tactique != null:
		pont_tactique.visible = actif


# Les zones d'eau suivent les cases o ; les planches sont libres.
func creer_eau() -> void:
	if grille.trous.is_empty() and cases_pont.is_empty():
		return
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.045
	var t := NoiseTexture2D.new()
	t.width = 128
	t.height = 128
	t.seamless = true
	t.noise = bruit
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_EAU
	mat.set_shader_parameter("bruit", t)
	mat.set_shader_parameter("couleur_profonde", couleur_eau)
	mat.set_shader_parameter("couleur_claire", couleur_eau_claire)
	mat.set_shader_parameter("lueur", 0.18)
	mat.set_shader_parameter("vitesse", 0.035)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cellules_eau := grille.trous.duplicate()
	cellules_eau.append_array(cases_pont)
	for c in cellules_eau:
		var p := grille.cellule_vers_position(c)
		p.y = 0.012
		for offset in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(p + offset)
	var eau := MeshInstance3D.new()
	eau.name = "Eau"
	eau.mesh = surface.commit()
	eau.material_override = mat
	eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(eau)


func creer_pont() -> void:
	if cases_pont.is_empty():
		return
	var pont := Node3D.new()
	pont.name = "Pont"
	add_child(pont)
	var bois := materiau(Color(0.37, 0.26, 0.17))
	var bois_clair := materiau(Color(0.52, 0.38, 0.26))
	for c in cases_pont:
		var centre := grille.cellule_vers_position(c)
		for i in 4:
			var offset := -0.375 + float(i) * 0.25
			var taille := Vector3(0.24, 0.045, 1.0) if axe_pont == "x" else Vector3(1.0, 0.045, 0.24)
			var pos := centre + (Vector3(offset, 0.027, 0) if axe_pont == "x" else Vector3(0, 0.027, offset))
			var planche := BoxMesh.new()
			planche.size = taille
			ajouter_mesh(pont, planche, bois_clair if (c.x + c.y + i) % 3 == 0 else bois, pos)

	creer_traits_pont()


# Une petite flèche par passage, sans grille en exploration.
func creer_sorties() -> void:
	sorties_visuelles = Node3D.new()
	sorties_visuelles.name = "Sorties"
	add_child(sorties_visuelles)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.82, 0.96, 0.89, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for direction in DIRECTIONS:
		var positions: Array[Vector2i] = []
		for c in carte.sorties:
			if carte.direction_sortie(c) == direction:
				positions.append(c)
		if positions.is_empty():
			continue
		var centre := Vector3.ZERO
		for c in positions:
			centre += grille.cellule_vers_position(c)
		centre /= float(positions.size())
		centre.y = 0.08
		var avant := Vector3(direction.x, 0, direction.y)
		var cote := Vector3(-direction.y, 0, direction.x)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p in [centre + avant * 0.40, centre - avant * 0.28 + cote * 0.38, centre - avant * 0.14,
				centre + avant * 0.40, centre - avant * 0.14, centre - avant * 0.28 - cote * 0.38]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(p)
		var fleche := MeshInstance3D.new()
		fleche.mesh = surface.commit()
		fleche.material_override = mat
		fleche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sorties_visuelles.add_child(fleche)


# Les planches restent visibles, le quadrillage est posé au-dessus en combat.
func creer_traits_pont() -> void:
	pont_tactique = Node3D.new()
	pont_tactique.name = "TraitsPont"
	pont_tactique.hide()
	add_child(pont_tactique)
	var mat := DecorObjetsRang.materiau(couleur_lignes)
	for c in cases_pont:
		var centre := grille.cellule_vers_position(c)
		for direction in DIRECTIONS:
			var ligne_pont := BoxMesh.new()
			ligne_pont.size = Vector3(0.024, 0.003, 1.0) if direction.x != 0 else Vector3(1.0, 0.003, 0.024)
			var pos := centre + Vector3(direction.x * 0.49, 0.059, direction.y * 0.49)
			var noeud := ajouter_mesh(pont_tactique, ligne_pont, mat, pos)
			noeud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func poser_objet(entree: Dictionary) -> void:
	var role: String = entree.get("role", "bordure")
	var parent := bordures
	if role == "obstacle":
		parent = obstacles_visuels
	elif role == "bas":
		parent = vegetation_basse
	var support := Node3D.new()
	parent.add_child(support)
	var pos: Vector2 = entree.get("pos", Vector2.ZERO)
	support.position = Vector3(pos.x, 0.0, pos.y)
	var chemin: String = entree.get("modele", "")
	var objet: Node3D
	if not chemin.is_empty():
		if not cache_modeles.has(chemin):
			cache_modeles[chemin] = load(chemin) if ResourceLoader.exists(chemin, "PackedScene") else null
		var modele := cache_modeles[chemin] as PackedScene
		if modele != null:
			var candidat := modele.instantiate()
			if candidat is Node3D:
				objet = candidat as Node3D
			else:
				candidat.free()
	if objet == null:
		objet = substitut(entree)
	support.add_child(objet)
	objet.rotation.y = deg_to_rad(float(entree.get("angle", 0.0)))
	var boite := DecorObjetsRang.boite_maillages(support)
	var emprise := maxf(boite.size.x, boite.size.z)
	if emprise <= 0.0001 or boite.size.y <= 0.0001:
		objet.free()
		objet = substitut(entree)
		support.add_child(objet)
		boite = DecorObjetsRang.boite_maillages(support)
		emprise = maxf(boite.size.x, boite.size.z)
	var facteur := minf(float(entree.get("largeur", 1.0)) / maxf(emprise, 0.0001),
		float(entree.get("hauteur", 1.0)) / maxf(boite.size.y, 0.0001))
	var centre := boite.get_center()
	objet.position -= Vector3(centre.x, boite.position.y, centre.z)
	support.scale = Vector3.ONE * facteur
	support.set_meta("role", role)


func substitut(entree: Dictionary) -> Node3D:
	return DecorObjetsRang.creer_substitut(String(entree.get("type", "rocher")), couleur_rocher,
		couleur_plante, couleur_accent)


func materiau(couleur: Color) -> StandardMaterial3D:
	return DecorObjetsRang.materiau(couleur)


func ajouter_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	return DecorObjetsRang.ajouter_mesh(parent, mesh, mat, pos)


func cadrer_camera(camera: Camera3D, combat := false) -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(28, 28, 28)
	camera.look_at(global_position, Vector3.UP)
	camera.h_offset = 0.0
	camera.v_offset = -1.05 if combat else 0.0
	var largeur_proj := float(grille.largeur + grille.hauteur) / sqrt(2.0)
	var hauteur_proj := float(grille.largeur + grille.hauteur) / sqrt(6.0)
	var taille := get_viewport().get_visible_rect().size
	var ratio := maxf(1.0, taille.x / maxf(1.0, taille.y))
	camera.size = maxf(hauteur_proj + 2.0, largeur_proj / ratio + 1.7)
	if combat:
		camera.size += 2.2
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = couleur_rocher.darkened(0.55)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = couleur_ambiante
	env.ambient_light_energy = 0.80
	camera.environment = env


func regler_lumiere(lumiere: DirectionalLight3D) -> void:
	lumiere.rotation_degrees = Vector3(-55, -35, 0)
	lumiere.light_color = couleur_lumiere
	lumiere.light_energy = 0.92
	lumiere.shadow_enabled = true


func creer_apercu() -> void:
	camera_apercu = Camera3D.new()
	add_child(camera_apercu)
	cadrer_camera(camera_apercu)
	camera_apercu.make_current()
	var lumiere := DirectionalLight3D.new()
	add_child(lumiere)
	regler_lumiere(lumiere)
	get_window().title = "%s — T : mode tactique" % carte.nom


func _unhandled_key_input(event: InputEvent) -> void:
	if camera_apercu != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		changer_mode(not mode_tactique)
