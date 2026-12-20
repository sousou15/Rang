class_name InstanceCarte
extends RefCounted
# Une carte du monde « vivante » côté serveur : qui est dessus,
# et la validation des déplacements. Aucun nœud, aucun affichage.

var carte: CarteMonde
var grille: Grille
# id du personnage -> Personnage
var personnages := {}
# id unique serveur -> GroupeMonstres. Les groupes ne sont générés qu'à
# l'arrivée du premier joueur, puis gardés en mémoire pendant la session.
var groupes: Dictionary = {}
var prochaine_decision := 0
var groupes_initialises := false
# Taille du groupe -> échéance de réapparition.
var reapparitions: Dictionary = {}


func instantane_groupes() -> Array:
	var donnees := []
	for groupe: GroupeMonstres in groupes.values():
		donnees.append(groupe.vers_dictionnaire())
	return donnees


func cellules_monstres() -> Dictionary:
	var cellules := {}
	for groupe: GroupeMonstres in groupes.values():
		cellules[groupe.ancre] = true
		for membre in groupe.membres:
			for c in membre.get("trajet", []):
				cellules[c] = true
			cellules[membre["cellule"]] = true
	return cellules


func _init(p_carte: CarteMonde):
	carte = p_carte
	grille = Grille.new(carte)


func ajouter(personnage: Personnage) -> void:
	personnages[personnage.id] = personnage


func retirer(id: int) -> void:
	personnages.erase(id)
	if personnages.is_empty():
		prochaine_decision = 0
		for g: GroupeMonstres in groupes.values():
			g.en_pause()


# Vérifie la demande et déplace le personnage.
# Renvoie le chemin lissé (case de départ incluse), ou [] si refusé.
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
	return lisser_chemin(chemin)


# Un segment relie les centres de deux cases. On utilise le parcours
# géométrique de la grille, mais en exploration on interdit aussi de
# frôler le coin d'une case bloquée (contrairement à la ligne de vue).
func segment_praticable(depart: Vector2i, arrivee: Vector2i) -> bool:
	if grille.est_infranchissable(depart):
		return false

	var cases := grille.cellules_traversees(depart, arrivee)
	cases.append(arrivee)
	var precedente := depart
	for cellule in cases:
		if grille.est_infranchissable(cellule):
			return false
		if cellule.x != precedente.x and cellule.y != precedente.y:
			var cote_x := Vector2i(cellule.x, precedente.y)
			var cote_y := Vector2i(precedente.x, cellule.y)
			if grille.est_infranchissable(cote_x) \
					or grille.est_infranchissable(cote_y):
				return false
		precedente = cellule
	return true


# Conserve seulement les points nécessaires pour contourner les obstacles.
# Le chemin A* à quatre directions reste la référence de navigabilité.
# Ce lissage est propre à l'instance MMO : Grille (combat) reste intacte.
func lisser_chemin(chemin: Array[Vector2i]) -> Array[Vector2i]:
	if chemin.size() < 2:
		return chemin

	var resultat: Array[Vector2i] = [chemin[0]]
	var index := 0
	while index < chemin.size() - 1:
		var suivant := chemin.size() - 1
		while suivant > index + 1:
			if segment_praticable(chemin[index], chemin[suivant]):
				break
			suivant -= 1
		resultat.append(chemin[suivant])
		index = suivant
	return resultat
