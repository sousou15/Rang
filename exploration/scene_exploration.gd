class_name SceneExploration
extends Node3D
# Le client d'exploration : il affiche la carte où se trouve le joueur,
# envoie ses demandes au serveur, et anime ce que le serveur valide.
# Le serveur tourne encore dans le même programme (serveur local).

const DUREE_PAR_CASE := 0.2
const DOSSIER_CARTES := "res://donnees/monde/rangi"

@export var nom_joueur := "Youssef"
@export_file("*.tres") var classe_joueur := "res://donnees/classes/flambeur.tres"

@onready var camera: Camera3D = $Camera3D

var serveur := ServeurMonde.new()
# Le client a ses propres fichiers de cartes : coordonnées -> CarteMonde
var cartes := {}
var personnage: Personnage
var carte: CarteMonde
var grille: Grille
var decor: Decor
var plateau: Plateau
# id du personnage -> son modèle 3D
var vues := {}
var en_marche := false


func _ready():
	cartes = CarteMonde.charger_dossier(DOSSIER_CARTES)

	serveur.charger_cartes(DOSSIER_CARTES)
	serveur.deplacement_valide.connect(_on_deplacement_valide)
	serveur.changement_carte.connect(_on_changement_carte)

	personnage = serveur.connecter(nom_joueur, classe_joueur)
	afficher_carte(cartes[personnage.carte])
	ajouter_vue(personnage)


# Construit le décor et le plateau d'une carte, en retirant l'ancienne.
func afficher_carte(p_carte: CarteMonde) -> void:
	if plateau != null:
		plateau.queue_free()
	if decor != null:
		decor.queue_free()

	carte = p_carte
	grille = Grille.new(carte)

	decor = Decor.new()
	add_child(decor)
	decor.preparer(camera, carte.image)

	plateau = Plateau.new()
	plateau.construire(grille)
	add_child(plateau)


func ajouter_vue(p_personnage: Personnage) -> void:
	var classe := load(p_personnage.classe) as ClassePersonnage
	var vue := classe.creer_vue()
	vue.position = grille.cellule_vers_position(p_personnage.cellule)
	add_child(vue)
	vue.jouer_repos([])
	vues[p_personnage.id] = vue


func _unhandled_input(event):
	if en_marche:
		return

	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		var cellule := clic_vers_cellule(event.position)
		serveur.demander_deplacement(personnage.id, cellule)


# Le serveur a accepté un déplacement sur une carte.
func _on_deplacement_valide(
	p_carte: Vector2i,
	id: int,
	chemin: Array[Vector2i]
) -> void:
	if p_carte != carte.coordonnees or not vues.has(id):
		return

	var vue: EntiteVue = vues[id]

	if id == personnage.id:
		en_marche = true

	for i in range(1, chemin.size()):
		vue.jouer_marche()
		vue.regarder(chemin[i] - chemin[i - 1])
		var tween := create_tween()
		tween.tween_property(
			vue,
			"position",
			grille.cellule_vers_position(chemin[i]),
			DUREE_PAR_CASE
		)
		await tween.finished

	vue.jouer_repos([])

	if id == personnage.id:
		en_marche = false


# Le serveur a fait changer un personnage de carte.
# Pour l'instant seul notre personnage existe ; les autres joueurs
# seront gérés à l'étape des deux clients.
func _on_changement_carte(
	id: int,
	_ancienne: Vector2i,
	nouvelle: Vector2i,
	cellule: Vector2i
) -> void:
	if id != personnage.id:
		return

	# On laisse d'abord finir la marche jusqu'à la case de sortie.
	while en_marche:
		await get_tree().process_frame

	afficher_carte(cartes[nouvelle])
	vues[id].position = grille.cellule_vers_position(cellule)


func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return grille.position_vers_cellule(point)
