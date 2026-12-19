@tool
extends Node3D
## À glisser directement sous Eau. Chaque bassin produit les mêmes cases
## pour le plan logique, la surface organique et la surface tactique.
## Un bassin décoratif ne produit aucune case et garde sa transformation libre.

const CHAMP := preload("res://vue/champ_berges_editable.gd")
const SHADER_EAU := preload("res://vue/eau_organique.gdshader")
const SHADER_BRUME := preload("res://vue/brume_eau.gdshader")
const NIVEAU_EAU := 0.013

@export_group("Bassin")
@export_range(1, 40, 1) var largeur_cases := 5
@export_range(1, 40, 1) var longueur_cases := 4
@export_enum("Rectangle arrondi", "Ovale", "Irrégulier") var forme := 2
@export var decoratif := false

@export_group("Berges et couleurs")
@export_range(0.0, 0.55, 0.01) var arrondi := 0.42
@export_range(0.10, 1.20, 0.01) var largeur_berge := 0.60
@export_range(0.0, 0.16, 0.01) var irregularite := 0.09
@export var couleur_centre := Color(0.29, 0.13, 0.52, 1.0)
@export var couleur_berge := Color(0.07, 0.52, 0.63, 1.0)
@export var couleur_irisation := Color(0.70, 0.39, 0.83, 1.0)

@export_group("Brume")
@export_range(0.0, 0.35, 0.01) var intensite_brume := 0.16
@export var couleur_brume := Color(0.72, 0.66, 0.88, 1.0)
@export var brume_en_combat := false

var _support: Node3D
var _surface: MeshInstance3D
var _voiles: Array[MeshInstance3D] = []
var _maillage_tactique: Mesh
var _maillage_organique: PlaneMesh
var _materiau: ShaderMaterial
var _champ: Dictionary = {}
var _cle: Array = []
var _mode_tactique := false
var _attente := 0.0


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint():
		actualiser.call_deferred()
	else:
		actualiser()


func _process(delta: float) -> void:
	_attente += delta
	if _attente >= 0.2:
		_attente = 0.0
		actualiser()


func taille() -> Vector2i:
	return Vector2i(clampi(largeur_cases, 1, 40), clampi(longueur_cases, 1, 40))


func motif() -> Array[Vector2i]:
	var cases: Array[Vector2i] = []
	var dim := taille()
	var demi := Vector2(dim) * 0.5
	for z in dim.y:
		for x in dim.x:
			var p := (Vector2(x + 0.5, z + 0.5) - demi) / demi
			var limite := 1.0
			if forme == 2:
				var angle := p.angle()
				limite += 0.22 * sin(angle * 3.0 + 0.5) + 0.10 * cos(angle * 5.0)
			if forme == 0 or p.length() <= limite:
				cases.append(Vector2i(x, z))
	if cases.is_empty():
		cases.append(Vector2i((dim.x - 1) / 2, (dim.y - 1) / 2))
	return cases


# Le bassin est centré sur les cases, y compris pour les dimensions paires.
func origine_cases(carte: Node3D, dimensions_carte: Vector2i) -> Vector2i:
	var p := carte.to_local(global_position)
	var debut := Vector2(p.x, p.z) + Vector2(dimensions_carte - taille()) * 0.5 + Vector2(0.5, 0.5)
	return Vector2i(floori(debut.x), floori(debut.y))


# Coordonnées brutes, également utilisées pour signaler les débordements.
func cases_brutes(carte: Node3D, dimensions_carte: Vector2i) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	if decoratif:
		return resultat
	var origine := origine_cases(carte, dimensions_carte)
	for c in motif():
		resultat.append(origine + c)
	return resultat


func _carte() -> Node3D:
	var parent := get_parent()
	if parent == null or parent.name != "Eau":
		return null
	var carte := parent.get_parent() as Node3D
	if carte != null and carte.has_node("Edition"):
		return carte
	return null


func _motif_visible(carte: Node3D, dimensions_carte: Vector2i) -> Array[Vector2i]:
	if decoratif or carte == null:
		return motif()
	var resultat: Array[Vector2i] = []
	var region := Rect2i(Vector2i.ZERO, dimensions_carte)
	var edition = carte.get_node("Edition")
	var reserves: Dictionary = edition.empreintes()
	# Ne pas superposer plusieurs surfaces tactiques ou dessiner l'eau
	# sous une case d'obstacle. Le premier bassin dans l'arbre a priorité.
	for autre in get_parent().get_children():
		if autre == self:
			break
		if autre.has_method("cases_brutes"):
			for c in autre.cases_brutes(carte, dimensions_carte):
				reserves[c] = true
	var origine := origine_cases(carte, dimensions_carte)
	for c in motif():
		var cellule := origine + c
		if region.has_point(cellule) and not reserves.has(cellule):
			resultat.append(c)
	return resultat


func actualiser() -> void:
	if not is_inside_tree():
		return
	var carte := _carte()
	var dimensions_carte := Vector2i.ZERO
	if carte != null:
		dimensions_carte = carte.get_node("Edition").dimensions()
	var cases := _motif_visible(carte, dimensions_carte)
	_necessaire()
	# En mode jouable, seule la translation du noeud décide de l'ancrage.
	# La surface garde des cases de 1 m et reste horizontale sur la carte.
	if carte != null and not decoratif:
		var centre := Vector2(origine_cases(carte, dimensions_carte)) + Vector2(taille() - dimensions_carte) * 0.5
		_support.global_transform = carte.global_transform * Transform3D(Basis.IDENTITY, Vector3(centre.x, 0, centre.y))
	else:
		_support.transform = Transform3D.IDENTITY
	var cle := [taille(), cases, arrondi]
	if cle != _cle:
		_cle = cle
		_reconstruire(cases)
	_support.visible = not cases.is_empty() and not _champ.is_empty()
	if _support.visible:
		_appliquer_parametres()
		changer_mode_eau(_mode_tactique)


func _necessaire() -> void:
	if is_instance_valid(_support):
		return
	_support = Node3D.new()
	_support.name = "_EauGeneree"
	add_child(_support)
	# Les maillages et textures sont reconstruits : aucun owner,
	# aucune géométrie générée dans le fichier de scène.
	_surface = MeshInstance3D.new()
	_surface.name = "Surface"
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_support.add_child(_surface)
	_materiau = ShaderMaterial.new()
	_materiau.shader = SHADER_EAU
	_surface.material_override = _materiau
	for i in 2:
		var voile := MeshInstance3D.new()
		voile.name = "VoileBas" if i == 0 else "VoileHaut"
		voile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_BRUME
		mat.render_priority = 2 + i
		mat.set_shader_parameter("couche", float(i))
		voile.material_override = mat
		_support.add_child(voile)
		_voiles.append(voile)


func _reconstruire(cases: Array[Vector2i]) -> void:
	_champ = CHAMP.construire(cases, Vector2(taille()) * 0.5, arrondi)
	if _champ.is_empty():
		_surface.mesh = null
		for voile in _voiles:
			voile.mesh = null
		return
	var demi := Vector2(taille()) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cases:
		var p := Vector3(c.x - demi.x, NIVEAU_EAU, c.y - demi.y)
		for offset in [Vector3.ZERO, Vector3(1,0,0), Vector3(1,0,1),
				Vector3.ZERO, Vector3(1,0,1), Vector3(0,0,1)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p + offset)
	_maillage_tactique = st.commit()
	_maillage_organique = _plan(NIVEAU_EAU)
	_parametres_champ(_materiau)
	_materiau.set_shader_parameter("origine_grille", -demi)
	for i in _voiles.size():
		_voiles[i].mesh = _plan(NIVEAU_EAU + 0.10 + float(i) * 0.12)
		_parametres_champ(_voiles[i].material_override as ShaderMaterial)


func _plan(niveau: float) -> PlaneMesh:
	var plan := PlaneMesh.new()
	plan.size = _champ["taille"]
	var centre: Vector2 = _champ["origine"] + _champ["taille"] * 0.5
	plan.center_offset = Vector3(centre.x, niveau, centre.y)
	return plan


func _parametres_champ(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("champ_berges", _champ["texture"])
	mat.set_shader_parameter("origine_champ", _champ["origine"])
	mat.set_shader_parameter("taille_champ", _champ["taille"])
	mat.set_shader_parameter("distance_max", CHAMP.DISTANCE_MAX)


func _appliquer_parametres() -> void:
	_materiau.set_shader_parameter("couleur_centre", couleur_centre)
	_materiau.set_shader_parameter("couleur_berge", couleur_berge)
	_materiau.set_shader_parameter("couleur_irisation", couleur_irisation)
	_materiau.set_shader_parameter("largeur_berge", largeur_berge)
	_materiau.set_shader_parameter("irregularite", irregularite)
	for voile in _voiles:
		var mat := voile.material_override as ShaderMaterial
		mat.set_shader_parameter("intensite", intensite_brume)
		mat.set_shader_parameter("couleur_brume", couleur_brume)
		mat.set_shader_parameter("irregularite", irregularite)


func changer_mode_eau(actif: bool) -> void:
	_mode_tactique = actif
	if not is_instance_valid(_surface) or _champ.is_empty():
		return
	var tactique := actif and not decoratif
	_surface.mesh = _maillage_tactique if tactique else _maillage_organique
	_materiau.set_shader_parameter("mode_tactique", tactique)
	for voile in _voiles:
		voile.visible = intensite_brume > 0.0 and (not tactique or brume_en_combat)
