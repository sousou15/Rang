class_name InstanceCarte
extends RefCounted
# Une carte du monde « vivante » côté serveur : qui est dessus,
# et la validation des déplacements. Aucun nœud, aucun affichage.

var carte: CarteMonde
var grille: Grille
# id du personnage -> Personnage
var personnages := {}


func _init(p_carte: CarteMonde):
	carte = p_carte
	grille = Grille.new(carte)


func ajouter(personnage: Personnage) -> void:
	personnages[personnage.id] = personnage


func retirer(id: int) -> void:
	personnages.erase(id)


# Vérifie la demande et déplace le personnage.
# Renvoie le chemin complet (case de départ incluse), ou [] si refusé.
func deplacer(id: int, destination: Vector2i) -> Array[Vector2i]:
	var refuse: Array[Vector2i] = []

	if not personnages.has(id):
		return refuse

	var zone := Rect2i(0, 0, grille.largeur, grille.hauteur)
	if not zone.has_point(destination):
		return refuse

	if grille.est_infranchissable(destination):
		return refuse

	var personnage: Personnage = personnages[id]
	var chemin := grille.chemin(personnage.cellule, destination)

	# Il faut au moins 2 cases : le départ et une case d'arrivée.
	if chemin.size() < 2:
		return refuse

	personnage.cellule = destination
	return chemin
