extends Node3D

const TAILLE := 10
const DUREE_PAR_CASE := 0.25

@onready var camera: Camera3D = $Camera3D
@onready var perso: Node3D = $Perso1
@onready var noeud_mob: Node3D = $Mob1
@onready var bouton_fin_tour: Button = $CanvasLayer/BoutonFinTour

var grille := Grille.new(TAILLE)
var flambeur := Entite.new("Flambeur", 50, 8, 4, Vector2i(5, 5), 0)
var mob := Entite.new("Mob", 30, 6, 3, Vector2i(2, 2), 1)
var etat := EtatCombat.new(grille, [flambeur, mob])
var noeuds := {}
var en_mouvement := false
var dalles := {}
var accessibles: Array[Vector2i] = []
var mat_accessible := StandardMaterial3D.new()
var mat_chemin := StandardMaterial3D.new()


func _ready():
	mat_accessible.albedo_color = Color(0.4, 0.75, 0.4)
	mat_chemin.albedo_color = Color(0.95, 0.65, 0.25)

	for cellule in grille.toutes_les_cellules():
		var dalle := MeshInstance3D.new()
		var plan := PlaneMesh.new()
		plan.size = Vector2(0.95, 0.95)
		dalle.mesh = plan
		dalle.position = grille.cellule_vers_position(cellule)
		add_child(dalle)
		dalles[cellule] = dalle

	noeuds[flambeur] = perso
	noeuds[mob] = noeud_mob
	for entite in noeuds:
		noeuds[entite].position = position_entite(entite.cellule)

	bouton_fin_tour.pressed.connect(_on_fin_de_tour)
	rafraichir()


func _unhandled_input(event):
	if en_mouvement or not tour_du_joueur():
		return
	if event is InputEventMouseMotion:
		afficher_dalles(clic_vers_cellule(event.position))
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		var cellule := clic_vers_cellule(event.position)
		if cellule in accessibles:
			deplacer_entite_active(cellule)


func tour_du_joueur() -> bool:
	return etat.entite_active().equipe == 0


func deplacer_entite_active(destination: Vector2i):
	var entite := etat.entite_active()
	var chemin := etat.deplacer(destination)
	if chemin.is_empty():
		return
	var tween := create_tween()
	for cellule in chemin.slice(1):
		tween.tween_property(
			noeuds[entite], "position", position_entite(cellule),
			DUREE_PAR_CASE
		)
	en_mouvement = true
	effacer_dalles()
	tween.finished.connect(fin_deplacement)


func fin_deplacement():
	en_mouvement = false
	rafraichir()


func _on_fin_de_tour():
	if en_mouvement or not tour_du_joueur():
		return
	etat.fin_de_tour()
	while not tour_du_joueur():
		etat.fin_de_tour()
	rafraichir()


func rafraichir():
	if tour_du_joueur():
		accessibles = etat.accessibles()
	else:
		accessibles.clear()
	afficher_dalles(Vector2i(-1, -1))


func effacer_dalles():
	for cellule in dalles:
		dalles[cellule].material_override = null


func afficher_dalles(survol: Vector2i):
	effacer_dalles()
	for cellule in accessibles:
		dalles[cellule].material_override = mat_accessible
	if survol in accessibles:
		var depart := etat.entite_active().cellule
		var chemin := grille.chemin(depart, survol)
		for cellule in chemin.slice(1):
			dalles[cellule].material_override = mat_chemin


func position_entite(cellule: Vector2i) -> Vector3:
	var pos := grille.cellule_vers_position(cellule)
	return Vector3(pos.x, 1, pos.z)


func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return grille.position_vers_cellule(point)
