class_name SceneExploration
extends Node3D
# Affiche une carte du monde et le personnage du joueur dessus.
# Étape 1 : affichage seulement, pas encore de déplacement ni de serveur.

@export var carte: CarteMonde
@export var classe: ClassePersonnage

@onready var camera: Camera3D = $Camera3D

var grille: Grille
var decor := Decor.new()
var plateau := Plateau.new()
var vue_joueur: EntiteVue


func _ready():
	if carte == null or classe == null:
		push_error("Exploration : il manque la carte ou la classe.")
		return

	grille = Grille.new(carte)

	add_child(decor)
	decor.preparer(camera, carte.image)

	plateau.construire(grille)
	add_child(plateau)

	vue_joueur = classe.creer_vue()
	vue_joueur.position = grille.cellule_vers_position(carte.case_arrivee)
	add_child(vue_joueur)
	vue_joueur.jouer_repos([])
