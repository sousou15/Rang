class_name SceneExploration
extends Node3D
# Le client d'exploration : il affiche la carte où se trouve le joueur,
# envoie ses demandes au serveur par le réseau, et anime ce que le
# serveur valide. Lancée avec l'argument --serveur, la même scène
# démarre le serveur à la place (sans rien afficher).

const DUREE_PAR_CASE := 0.2
const DOSSIER_CARTES := "res://donnees/monde/rangi"

@export var nom_joueur := "Youssef"
@export_file("*.tres") var classe_joueur := "res://donnees/classes/flambeur.tres"
@export var adresse_serveur := "127.0.0.1"

@onready var camera: Camera3D = $Camera3D

# Le client a ses propres fichiers de cartes : coordonnées -> CarteMonde
var cartes := {}
# Notre fiche, reçue du serveur (vide tant qu'on n'est pas connecté)
var personnage: Personnage
var carte: CarteMonde
var grille: Grille
var decor: Decor
var plateau: Plateau
# id du personnage -> son modèle 3D
var vues := {}
var en_marche := false


func _ready():
	if est_serveur():
		get_window().title = "Rang - serveur"
		Reseau.lancer_serveur(DOSSIER_CARTES)
		return

	get_window().title = "Rang - %s" % nom_joueur
	cartes = CarteMonde.charger_dossier(DOSSIER_CARTES)

	Reseau.bienvenue_recue.connect(_on_bienvenue)
	Reseau.deplacement_recu.connect(_on_deplacement_valide)
	Reseau.changement_carte_recu.connect(_on_changement_carte)

	Reseau.rejoindre(adresse_serveur, nom_joueur, classe_joueur)


func est_serveur() -> bool:
	return (
		"--serveur" in OS.get_cmdline_args()
		or "--serveur" in OS.get_cmdline_user_args()
	)


# Le serveur a accepté notre connexion et nous envoie notre fiche.
func _on_bienvenue(fiche: Dictionary) -> void:
	personnage = Personnage.depuis_dictionnaire(fiche)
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
	if personnage == null or en_marche:
		return

	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		Reseau.envoyer_deplacement(clic_vers_cellule(event.position))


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
		personnage.cellule = chemin[-1]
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
# Pour l'instant seul notre personnage est affiché ; les autres joueurs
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

	personnage.carte = nouvelle
	personnage.cellule = cellule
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
