extends Node3D

const DUREE_PAR_CASE := 0.25
const DUREE_TOUR := 100.0
const DUREE_MIN_TOUR_IA := 1.0
const CARTE_CLAIRIERE := preload("res://donnees/cartes/clairiere_cascade.tres")
const FLAMBADE := preload("res://donnees/sorts/flambeur/flambade.tres")
const ECLAT := preload("res://donnees/sorts/flambeur/eclat.tres")
const EPINES := preload("res://donnees/sorts/flambeur/epines.tres")
const AURA_DE_SANG := preload("res://donnees/sorts/flambeur/aura_de_sang.tres")
const PORTRAIT_FLAMBEUR := preload("res://ui/portraits/flambeur.png")

@onready var camera: Camera3D = $Camera3D
@onready var perso: EntiteVue = $Perso1
@onready var noeud_mob: EntiteVue = $Mob1
@onready var bouton_fin_tour: BoutonFinTour = $CanvasLayer/BoutonFinTour
@onready var hud: Hud = $CanvasLayer/Hud
@onready var barre_sorts: BarreSorts = $CanvasLayer/BarreSorts
@onready var timeline: Timeline = $CanvasLayer/Timeline
@onready var compteur_tours: Label = $CanvasLayer/CompteurTours

var carte: Carte = CARTE_CLAIRIERE
var grille := Grille.new(carte)
var flambeur := Entite.new("Flambeur", 50, 8, 4, carte.cases_de("A")[0], 0)
var mob := Entite.new("Picolor", 30, 6, 3, carte.cases_de("B")[0], 1)
var etat := EtatCombat.new(grille, [flambeur, mob])
var sorts_flambeur: Array[Sort] = [FLAMBADE, ECLAT, EPINES, AURA_DE_SANG]
var noeuds := {}
var portraits := {}
var info_survol := InfoSurvol.new()
var en_mouvement := false
var temps_restant := DUREE_TOUR
var sort_selectionne: Sort = null
var dalles := {}
var materiaux_base := {}
var accessibles: Array[Vector2i] = []
var portee: Array[Vector2i] = []
var mat_accessible := StandardMaterial3D.new()
var mat_chemin := StandardMaterial3D.new()
var mat_portee := StandardMaterial3D.new()
var mat_zone := StandardMaterial3D.new()
var mat_obstacle := StandardMaterial3D.new()
var mat_eau := StandardMaterial3D.new()


func _ready():
	mat_accessible.albedo_color = Color(0.4, 0.75, 0.4)
	mat_chemin.albedo_color = Color(0.95, 0.65, 0.25)
	mat_portee.albedo_color = Color(0.35, 0.55, 0.9)
	mat_zone.albedo_color = Color(0.9, 0.3, 0.3)
	mat_obstacle.albedo_color = Color(0.45, 0.55, 0.4)
	mat_eau.albedo_color = Color(0.6, 0.4, 0.85)

	for cellule in grille.toutes_les_cellules():
		var dalle := MeshInstance3D.new()
		var plan := PlaneMesh.new()
		plan.size = Vector2(0.95, 0.95)
		dalle.mesh = plan
		dalle.position = grille.cellule_vers_position(cellule)
		add_child(dalle)
		dalles[cellule] = dalle
		if cellule in grille.trous:
			materiaux_base[cellule] = mat_eau
		if cellule in grille.obstacles:
			creer_obstacle(cellule)

	noeuds[flambeur] = perso
	noeuds[mob] = noeud_mob
	portraits[flambeur] = PORTRAIT_FLAMBEUR
	for entite in noeuds:
		noeuds[entite].position = position_entite(entite.cellule)

	$CanvasLayer.add_child(info_survol)
	bouton_fin_tour.fin_demandee.connect(_on_fin_de_tour)
	compteur_tours.add_theme_font_size_override("font_size", 20)
	compteur_tours.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16
	)
	compteur_tours.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	barre_sorts.afficher_sorts(sorts_flambeur)
	barre_sorts.sort_clique.connect(_on_sort_clique)
	rafraichir()


func creer_obstacle(cellule: Vector2i):
	var cube := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(0.9, 0.6, 0.9)
	cube.mesh = boite
	cube.material_override = mat_obstacle
	cube.position = grille.cellule_vers_position(cellule) + Vector3(0, 0.3, 0)
	add_child(cube)


func _process(delta):
	if tour_du_joueur():
		temps_restant = max(0.0, temps_restant - delta)
		if temps_restant <= 0.0:
			_on_fin_de_tour()
	bouton_fin_tour.mettre_a_jour(temps_restant, DUREE_TOUR, tour_du_joueur())


func _unhandled_input(event):
	if event is InputEventMouseMotion:
		afficher_info_survol(clic_vers_cellule(event.position))
	if en_mouvement or not tour_du_joueur():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var index: int = event.keycode - KEY_1
			if index < sorts_flambeur.size():
				selectionner_sort(sorts_flambeur[index])
		elif event.keycode == KEY_ESCAPE:
			annuler_sort()
	elif event is InputEventMouseMotion:
		afficher_dalles(clic_vers_cellule(event.position))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			annuler_sort()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			clic_gauche(clic_vers_cellule(event.position))


func _on_sort_clique(sort: Sort):
	if en_mouvement or not tour_du_joueur():
		return
	selectionner_sort(sort)


func clic_gauche(cellule: Vector2i):
	if sort_selectionne != null:
		if cellule in portee:
			lancer_sort(cellule)
	elif cellule in accessibles:
		deplacer_entite_active(cellule)


func tour_du_joueur() -> bool:
	return etat.entite_active().equipe == 0


func selectionner_sort(sort: Sort):
	if not etat.peut_lancer(etat.entite_active(), sort):
		return
	sort_selectionne = sort
	rafraichir()


func annuler_sort():
	sort_selectionne = null
	rafraichir()


func lancer_sort(cellule: Vector2i):
	etat.lancer_sort(sort_selectionne, cellule)
	nettoyer_morts()
	sort_selectionne = null
	rafraichir()


func nettoyer_morts():
	for entite in noeuds.keys():
		if entite not in etat.entites:
			noeuds[entite].queue_free()
			noeuds.erase(entite)


func deplacer_entite_active(destination: Vector2i):
	var entite := etat.entite_active()
	var chemin := etat.deplacer(destination)
	if chemin.is_empty():
		return
	var vue: EntiteVue = noeuds[entite]
	vue.jouer_marche()
	var tween := create_tween()
	for i in range(1, chemin.size()):
		tween.tween_callback(vue.regarder.bind(chemin[i] - chemin[i - 1]))
		tween.tween_property(
			vue, "position", position_entite(chemin[i]), DUREE_PAR_CASE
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
	sort_selectionne = null
	etat.fin_de_tour()
	rafraichir()
	while not tour_du_joueur():
		await jouer_tour_ia()
		etat.fin_de_tour()
		rafraichir()
	temps_restant = DUREE_TOUR


func jouer_tour_ia():
	await get_tree().create_timer(DUREE_MIN_TOUR_IA).timeout


func rafraichir():
	hud.afficher(flambeur)
	timeline.afficher(etat.ordre_de_jeu(), portraits)
	barre_sorts.mettre_a_jour(etat, flambeur, sort_selectionne)
	compteur_tours.text = "Tour %d" % etat.numero_tour
	accessibles.clear()
	portee.clear()
	if tour_du_joueur():
		if sort_selectionne != null:
			portee = etat.cellules_a_portee(sort_selectionne)
		else:
			accessibles = etat.accessibles()
	afficher_dalles(Vector2i(-1, -1))
	actualiser_animations()
	afficher_info_survol(clic_vers_cellule(get_viewport().get_mouse_position()))


func actualiser_animations():
	if en_mouvement:
		return
	for entite in noeuds:
		noeuds[entite].jouer_repos(entite.etats)


func afficher_info_survol(cellule: Vector2i):
	var entite := etat.entite_sur(cellule)
	if entite == null or not noeuds.has(entite):
		info_survol.masquer()
		return
	var vue: EntiteVue = noeuds[entite]
	var tete := vue.global_position + Vector3.UP * vue.hauteur()
	info_survol.afficher(entite, camera.unproject_position(tete))


func effacer_dalles():
	for cellule in dalles:
		dalles[cellule].material_override = materiaux_base.get(cellule)


func afficher_dalles(survol: Vector2i):
	effacer_dalles()
	for cellule in portee:
		dalles[cellule].material_override = mat_portee
	for cellule in accessibles:
		dalles[cellule].material_override = mat_accessible

	if sort_selectionne != null and survol in portee:
		var zone := grille.cellules_dans_rayon(
			survol, 0, sort_selectionne.rayon_zone
		)
		for cellule in zone:
			dalles[cellule].material_override = mat_zone
	elif survol in accessibles:
		var depart := etat.entite_active().cellule
		var chemin := grille.chemin(depart, survol)
		for cellule in chemin.slice(1):
			dalles[cellule].material_override = mat_chemin


func position_entite(cellule: Vector2i) -> Vector3:
	return grille.cellule_vers_position(cellule)


func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return grille.position_vers_cellule(point)
