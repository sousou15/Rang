@tool
extends Node3D
## Configuration et aides visuelles de l'éditeur de cartes.
## Ne sauvegarde aucune ressource CarteMonde et ne modifie aucun autre fichier.

const EMPREINTE := preload("res://vue/empreinte_obstacle_rang.gd")
const EAU := preload("res://vue/eau_editable.gd")
const SHADER := preload("res://vue/sol_tactique.gdshader")

@export_group("Carte")
@export_range(3, 40, 1) var largeur := 19
@export_range(3, 40, 1) var hauteur := 19

@export_group("Sol")
@export var texture_sol: Texture2D
@export var dimensions_texture := Vector2(24, 24)
@export var couleur_terre := Color(0.2588, 0.4118, 0.4078)
@export var couleur_mousse := Color(0.3216, 0.4941, 0.4118)
@export var couleur_lignes := Color(0.0627, 0.1608, 0.2039)

@export_group("Aides d'édition")
@export var afficher_grille := true
@export var afficher_empreintes := true
@export_tool_button("Aligner les obstacles", "Node3D") var bouton_aligner: Callable = aligner_obstacles

var _aide: MeshInstance3D
var _etat_sol: Array = []
var _etat_aide: Array = []
var _attente := 0.0


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint():
		_actualiser_editeur.call_deferred()


func _process(delta: float) -> void:
	_attente += delta
	if _attente >= 0.2:
		_attente = 0.0
		_actualiser_editeur()


func dimensions() -> Vector2i:
	return Vector2i(clampi(largeur, 3, 40), clampi(hauteur, 3, 40))


func _conteneur_obstacles() -> Node3D:
	return get_parent().get_node_or_null("Obstacles") as Node3D


func taille_empreinte(objet: Node3D) -> Vector2i:
	if objet is EMPREINTE:
		return Vector2i(clampi(objet.cases_x, 1, 16), clampi(objet.cases_z, 1, 16))
	return Vector2i.ONE


# Même convention que Grille.cellule_vers_position / position_vers_cellule.
# Le centre du bloc est aligné sur le rectangle le plus proche.
func rectangle_obstacle(objet: Node3D) -> Rect2i:
	var carte := get_parent() as Node3D
	var position_locale := carte.to_local(objet.global_position)
	var taille := taille_empreinte(objet)
	var origine := Vector2(position_locale.x, position_locale.z) + Vector2(dimensions()) * 0.5
	var debut := origine - Vector2(taille) * 0.5 + Vector2(0.5, 0.5)
	return Rect2i(Vector2i(floori(debut.x), floori(debut.y)), taille)


func empreintes() -> Dictionary:
	var cellules := {}
	var conteneur := _conteneur_obstacles()
	if conteneur == null:
		return cellules
	for enfant in conteneur.get_children():
		if not enfant is Node3D:
			continue
		var rectangle := rectangle_obstacle(enfant as Node3D)
		for z in range(rectangle.position.y, rectangle.end.y):
			for x in range(rectangle.position.x, rectangle.end.x):
				cellules[Vector2i(x, z)] = true
	return cellules


func cases_bloquees() -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	var cellules := empreintes()
	var taille := dimensions()
	# Ordre déterministe, sans doublons ni coordonnées hors de la carte.
	for z in taille.y:
		for x in taille.x:
			var c := Vector2i(x, z)
			if cellules.has(c):
				resultat.append(c)
	return resultat


func empreintes_eau() -> Dictionary:
	var resultat := {}
	var conteneur := get_parent().get_node_or_null("Eau") as Node3D
	if conteneur == null:
		return resultat
	var carte := get_parent() as Node3D
	for enfant in conteneur.get_children():
		if enfant is EAU:
			for c in enfant.cases_brutes(carte, dimensions()):
				resultat[c] = true
	return resultat


func cases_eau() -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	var eaux := empreintes_eau()
	var obstacles := empreintes()
	var taille := dimensions()
	for z in taille.y:
		for x in taille.x:
			var c := Vector2i(x, z)
			if eaux.has(c) and not obstacles.has(c):
				resultat.append(c)
	return resultat


func construire_plan() -> String:
	# Plan transitoire pour F6 ; les données définitives viendront en phase 3.4.
	var bloquees := empreintes()
	var eaux := empreintes_eau()
	var ls := PackedStringArray()
	var taille := dimensions()
	for z in taille.y:
		var ligne := ""
		for x in taille.x:
			var c := Vector2i(x, z)
			ligne += "#" if bloquees.has(c) else ("o" if eaux.has(c) else ".")
		ls.append(ligne)
	return "\n".join(ls)


func appliquer_sol() -> ShaderMaterial:
	var sol := get_parent().get_node_or_null("Sol") as MeshInstance3D
	if sol == null:
		return null
	var plan := sol.mesh as PlaneMesh
	if plan == null:
		plan = PlaneMesh.new()
		sol.mesh = plan
	var taille := dimensions()
	var taille_sol := Vector2.ONE * float(maxi(taille.x, taille.y)) * 2.6
	plan.size = taille_sol
	var mat := sol.material_override as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		sol.material_override = mat
	mat.set_shader_parameter("sol_texture", texture_sol)
	mat.set_shader_parameter("taille_sol", taille_sol)
	mat.set_shader_parameter("dimensions_carte", Vector2(taille))
	mat.set_shader_parameter("dimensions_texture", Vector2(
		maxf(dimensions_texture.x, 0.1), maxf(dimensions_texture.y, 0.1)
	))
	mat.set_shader_parameter("couleur_terre", couleur_terre)
	mat.set_shader_parameter("couleur_mousse", couleur_mousse)
	mat.set_shader_parameter("couleur_lignes", couleur_lignes)
	mat.set_shader_parameter("epaisseur_lignes", 0.026)
	mat.set_shader_parameter("largeur_degrade", 2.1)
	mat.set_shader_parameter("intrusion_vegetation", 3.2)
	mat.set_shader_parameter("utiliser_masque", false)
	mat.set_shader_parameter("mode_tactique", false)
	return mat


func _actualiser_editeur() -> void:
	if not is_inside_tree() or not Engine.is_editor_hint():
		return
	var etat := [dimensions(), texture_sol, dimensions_texture,
		couleur_terre, couleur_mousse, couleur_lignes]
	if etat != _etat_sol:
		_etat_sol = etat
		appliquer_sol()
	afficher_aide(afficher_grille, afficher_empreintes)


func aligner_obstacles() -> void:
	# Un bouton explicite et annulable, sans modifier spontanément les objets.
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var conteneur := _conteneur_obstacles()
	if conteneur == null:
		return
	var editeur := Engine.get_singleton("EditorInterface")
	if editeur == null:
		return
	var historique = editeur.call("get_editor_undo_redo")
	var carte := get_parent() as Node3D
	var cibles: Array[Node3D] = []
	var positions: Array[Vector3] = []
	for enfant in conteneur.get_children():
		if not enfant is Node3D:
			continue
		var objet := enfant as Node3D
		var rect := rectangle_obstacle(objet)
		var centre := Vector2(rect.position) + Vector2(rect.size) * 0.5 - Vector2(dimensions()) * 0.5
		var pos_carte := carte.to_local(objet.global_position)
		var cible := conteneur.to_local(carte.to_global(Vector3(centre.x, pos_carte.y, centre.y)))
		if not cible.is_equal_approx(objet.position):
			cibles.append(objet)
			positions.append(cible)
	if cibles.is_empty():
		return
	historique.create_action("Aligner les obstacles sur les cases")
	for i in cibles.size():
		historique.add_do_property(cibles[i], "position", positions[i])
		historique.add_undo_property(cibles[i], "position", cibles[i].position)
	historique.commit_action()


func _materiau(couleur: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = couleur
	mat.render_priority = 5
	return mat


func afficher_aide(grille_visible: bool, obstacles_visibles: bool) -> void:
	var cellules := empreintes() if obstacles_visibles else {}
	var taille := dimensions()
	var eaux := empreintes_eau() if obstacles_visibles else {}
	for c in cellules:
		eaux.erase(c)
	var etat := [taille, grille_visible, obstacles_visibles, cellules, eaux]
	if etat == _etat_aide and is_instance_valid(_aide):
		return
	_etat_aide = etat
	if not is_instance_valid(_aide):
		_aide = MeshInstance3D.new()
		_aide.name = "_AideEditionTemporaire"
		_aide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_aide)
		# Aucun owner : l'aide ne sera jamais sauvegardée dans la scène.
	_aide.visible = grille_visible or obstacles_visibles
	var mesh := ImmediateMesh.new()
	if grille_visible:
		mesh.surface_begin(Mesh.PRIMITIVE_LINES, _materiau(Color(0.38, 0.85, 0.92, 0.65)))
		var demi := Vector2(taille) * 0.5
		for x in range(taille.x + 1):
			var px := float(x) - demi.x
			mesh.surface_add_vertex(Vector3(px, 0.025, -demi.y))
			mesh.surface_add_vertex(Vector3(px, 0.025, demi.y))
		for z in range(taille.y + 1):
			var pz := float(z) - demi.y
			mesh.surface_add_vertex(Vector3(-demi.x, 0.025, pz))
			mesh.surface_add_vertex(Vector3(demi.x, 0.025, pz))
		mesh.surface_end()

	# Rouge : obstacle ; bleu : eau ; jaune : hors de la carte.
	var region := Rect2i(Vector2i.ZERO, taille)
	for groupe in [cellules, eaux]:
		for dedans in [true, false]:
			var selection: Array[Vector2i] = []
			for c in groupe:
				if region.has_point(c) == dedans:
					selection.append(c)
			if selection.is_empty():
				continue
			var couleur := Color(1.0, 0.29, 0.13, 0.48)
			if groupe == eaux:
				couleur = Color(0.15, 0.68, 1.0, 0.48)
			if not dedans:
				couleur = Color(1.0, 0.8, 0.05, 0.65)
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _materiau(couleur))
			for c in selection:
				var p := Vector3(c.x - taille.x / 2.0 + 0.5, 0.039, c.y - taille.y / 2.0 + 0.5)
				var a := p + Vector3(-0.49, 0, -0.49)
				var b := p + Vector3(0.49, 0, -0.49)
				var d := p + Vector3(-0.49, 0, 0.49)
				var e := p + Vector3(0.49, 0, 0.49)
				for sommet in [a, b, e, a, e, d]:
					mesh.surface_add_vertex(sommet)
			mesh.surface_end()
	_aide.mesh = mesh
