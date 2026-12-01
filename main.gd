extends Node3D

const TAILLE := 10
const DEMI := TAILLE / 2.0
const DUREE_PAR_CASE := 0.25

@onready var camera: Camera3D = $Camera3D
@onready var perso: Node3D = $Perso1

var astar := AStarGrid2D.new()
var flambeur := Entite.new("Flambeur", 50, 8, 4, Vector2i(5, 5), 0)
var en_mouvement := false
var cases := {}
var accessibles: Array[Vector2i] = []
var mat_accessible := StandardMaterial3D.new()
var mat_chemin := StandardMaterial3D.new()


func _ready():
	mat_accessible.albedo_color = Color(0.4, 0.75, 0.4)
	mat_chemin.albedo_color = Color(0.95, 0.65, 0.25)

	for x in TAILLE:
		for z in TAILLE:
			var case_mesh := MeshInstance3D.new()
			var plan := PlaneMesh.new()
			plan.size = Vector2(0.95, 0.95)
			case_mesh.mesh = plan
			case_mesh.position = cellule_vers_position(Vector2i(x, z))
			add_child(case_mesh)
			cases[Vector2i(x, z)] = case_mesh

	astar.region = Rect2i(0, 0, TAILLE, TAILLE)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	perso.position = position_perso(flambeur.cellule)
	calculer_accessibles()
	afficher_cases(Vector2i(-1, -1))


func _unhandled_input(event):
	if en_mouvement:
		return
	if event is InputEventMouseMotion:
		afficher_cases(clic_vers_cellule(event.position))
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var cellule := clic_vers_cellule(event.position)
		if cellule in accessibles:
			deplacer_perso(cellule)


func deplacer_perso(destination: Vector2i):
	var chemin := astar.get_id_path(flambeur.cellule, destination)
	var tween := create_tween()
	for cellule in chemin.slice(1):
		tween.tween_property(
			perso, "position", position_perso(cellule), DUREE_PAR_CASE
		)
	en_mouvement = true
	flambeur.cellule = destination
	effacer_cases()
	tween.finished.connect(fin_deplacement)


func fin_deplacement():
	en_mouvement = false
	calculer_accessibles()
	afficher_cases(Vector2i(-1, -1))


func calculer_accessibles():
	accessibles.clear()
	for cellule in cases:
		var chemin := astar.get_id_path(flambeur.cellule, cellule)
		var distance := chemin.size() - 1
		if distance >= 1 and distance <= flambeur.pm:
			accessibles.append(cellule)


func effacer_cases():
	for cellule in cases:
		cases[cellule].material_override = null


func afficher_cases(survol: Vector2i):
	effacer_cases()
	for cellule in accessibles:
		cases[cellule].material_override = mat_accessible
	if survol in accessibles:
		var chemin := astar.get_id_path(flambeur.cellule, survol)
		for cellule in chemin.slice(1):
			cases[cellule].material_override = mat_chemin


func position_perso(cellule: Vector2i) -> Vector3:
	var pos := cellule_vers_position(cellule)
	return Vector3(pos.x, 1, pos.z)


func cellule_vers_position(cellule: Vector2i) -> Vector3:
	return Vector3(cellule.x - DEMI + 0.5, 0, cellule.y - DEMI + 0.5)


func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return Vector2i(floori(point.x + DEMI), floori(point.z + DEMI))
