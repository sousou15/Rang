extends RefCounted
## Génération ponctuelle. Pas de timer, pas de calcul de trajectoire par
## monstre et aucun changement de la grille de combat.

const ERRANCE := preload("res://monde/errance.gd")
const TAILLES := [6, 4, 2] # On réserve d'abord l'espace du plus grand groupe.
const RAYON := 3
const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT
]


static func generer(carte: CarteMonde, grille: Grille, personnages: Dictionary,
		definitions: Array[DefinitionMonstre], hasard: RandomNumberGenerator,
		tailles: Array = TAILLES, reservees: Array[Vector2i] = []) -> Array[GroupeMonstres]:
	var resultat: Array[GroupeMonstres] = []
	if not carte.groupes_monstres_actifs or definitions.is_empty():
		return resultat

	# Une composante accessible depuis l'arrivée ; on ne place pas de
	# monstres dans une île de terrain séparée par l'eau ou les obstacles.
	var accessibles := composante_accessible(carte, grille)
	var candidates: Array[Vector2i] = []
	var joueurs := {}
	for p: Personnage in personnages.values():
		joueurs[p.cellule] = true

	for cellule: Vector2i in accessibles:
		# Laisser les transitions, le bord et la zone d'arrivée dégagés.
		if cellule.x <= 0 or cellule.y <= 0 \
				or cellule.x >= grille.largeur - 1 or cellule.y >= grille.hauteur - 1:
			continue
		if grille.distance(cellule, carte.case_arrivee) <= 2 or joueurs.has(cellule):
			continue
		if carte.direction_sortie(cellule) != Vector2i.ZERO:
			continue
		candidates.append(cellule)

	var occupees: Array[Vector2i] = reservees.duplicate()
	for taille: int in tailles:
		var cellules := choisir_cellules(candidates, occupees, taille, grille, hasard)
		if cellules.size() != taille:
			# Carte trop petite ou trop encombrée : ne jamais créer un groupe
			# incomplet, superposé ou placé dans un obstacle.
			push_warning("Carte %s : pas de place pour le groupe de %d." % [carte.coordonnees, taille])
			continue
		var groupe := GroupeMonstres.new()
		groupe.taille = taille
		groupe.ancre = cellules[0]
		for cellule: Vector2i in cellules:
			# Tirages indépendants et uniformes, répétitions autorisées.
			var definition := definitions[hasard.randi_range(0, definitions.size() - 1)]
			groupe.membres.append({
				"definition": definition,
				"cellule": cellule,
				"direction": DIRECTIONS[hasard.randi_range(0, DIRECTIONS.size() - 1)],
			})
			occupees.append(cellule)
		resultat.append(groupe)
	return resultat


static func composante_accessible(carte: CarteMonde, grille: Grille) -> Dictionary:
	var visites := {}
	if not carte.est_case_libre(carte.case_arrivee) \
			or grille.est_infranchissable(carte.case_arrivee):
		return visites
	var file: Array[Vector2i] = [carte.case_arrivee]
	visites[carte.case_arrivee] = true
	var i := 0
	while i < file.size():
		var cellule := file[i]
		i += 1
		for d in DIRECTIONS:
			var voisine := cellule + d
			if visites.has(voisine) or grille.est_infranchissable(voisine) \
					or not carte.est_case_libre(voisine):
				continue
			visites[voisine] = true
			file.append(voisine)
	return visites


# Compact mais irrégulier. Chaque membre se trouve à trois pas au maximum
# du point d'ancrage et peut le rejoindre sans traverser un obstacle.
static func choisir_cellules(candidates: Array[Vector2i], occupees: Array[Vector2i],
		taille: int, grille: Grille, hasard: RandomNumberGenerator) -> Array[Vector2i]:
	# Préférer un espacement généreux, puis accepter des cases adjacentes
	# entre membres sur une carte serrée (jamais une superposition).
	for distance_groupes: int in [3, 2]:
		var valides := {}
		var ancres: Array[Vector2i] = []
		for cellule in candidates:
			if assez_eloignee(cellule, occupees, distance_groupes, grille):
				valides[cellule] = true
				ancres.append(cellule)
		melanger(ancres, hasard)
		for distance_membres: int in [2, 1]:
			for ancre in ancres:
				var voisines := cellules_proches(ancre, valides)
				if voisines.size() < taille:
					continue
				melanger(voisines, hasard)
				var groupe: Array[Vector2i] = [ancre]
				for cellule in voisines:
					if assez_eloignee(cellule, groupe, distance_membres, grille) \
							and ERRANCE.compact(groupe + [cellule]):
						groupe.append(cellule)
					if groupe.size() == taille:
						return groupe
	return []


static func cellules_proches(ancre: Vector2i, valides: Dictionary) -> Array[Vector2i]:
	var file: Array[Vector2i] = [ancre]
	var distances := {ancre: 0}
	var i := 0
	while i < file.size():
		var c := file[i]
		i += 1
		if distances[c] >= RAYON:
			continue
		for d in DIRECTIONS:
			var v := c + d
			if valides.has(v) and not distances.has(v):
				distances[v] = distances[c] + 1
				file.append(v)
	return file


static func assez_eloignee(cellule: Vector2i, autres: Array[Vector2i],
		distance_min: int, grille: Grille) -> bool:
	for autre in autres:
		if grille.distance(cellule, autre) < distance_min:
			return false
	return true


# Fisher-Yates avec le générateur serveur (testable par graine).
static func melanger(tableau: Array[Vector2i], hasard: RandomNumberGenerator) -> void:
	for i in range(tableau.size() - 1, 0, -1):
		var j := hasard.randi_range(0, i)
		var valeur := tableau[i]
		tableau[i] = tableau[j]
		tableau[j] = valeur
