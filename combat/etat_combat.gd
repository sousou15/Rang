class_name EtatCombat
extends RefCounted


# Un "signal" Godot : un événement auquel d'autres objets s'abonnent
signal coups_infliges(coups: Array[Coup])
signal deplacement_force(
	entite: Entite,
	depart: Vector2i,
	destination: Vector2i,
	instantane: bool
)

var grille: Grille
var entites: Array[Entite] = []
var index_tour := 0
var numero_tour := 1


func _init(p_grille: Grille, p_entites: Array[Entite]):
	grille = p_grille
	entites = p_entites.duplicate()

	entites.sort_custom(func(a: Entite, b: Entite) -> bool:
		var concentration_a := a.caracteristiques.concentration
		var concentration_b := b.caracteristiques.concentration

		if concentration_a == concentration_b:
			return p_entites.find(a) < p_entites.find(b)

		return concentration_a > concentration_b
	)

	mettre_a_jour_obstacles()


func entite_active() -> Entite:
	return entites[index_tour]
	
func ordre_de_jeu() -> Array[Entite]:
	var ordre: Array[Entite] = []
	for i in entites.size():
		ordre.append(entites[(index_tour + i) % entites.size()])
	return ordre

func entite_sur(cellule: Vector2i) -> Entite:
	for entite in entites:
		if entite.cellule == cellule:
			return entite
	return null


func accessibles() -> Array[Vector2i]:
	var entite := entite_active()
	return grille.accessibles(entite.cellule, entite.pm)


func deplacer(destination: Vector2i) -> Array[Vector2i]:
	var entite := entite_active()
	var chemin := grille.chemin(entite.cellule, destination)
	var cout := chemin.size() - 1
	if cout < 1 or cout > entite.pm:
		return []
	entite.pm -= cout
	entite.cellule = destination
	mettre_a_jour_obstacles()
	return chemin


func cellule_libre(cellule: Vector2i) -> bool:
	if cellule.x < 0 or cellule.x >= grille.largeur:
		return false

	if cellule.y < 0 or cellule.y >= grille.hauteur:
		return false

	if grille.est_infranchissable(cellule):
		return false

	return entite_sur(cellule) == null


func deplacer_force(
	entite: Entite,
	destination: Vector2i,
	instantane: bool = false
) -> bool:
	if entite not in entites:
		return false

	if not cellule_libre(destination):
		return false

	var depart := entite.cellule

	grille.bloquer(depart, false)
	entite.cellule = destination
	mettre_a_jour_obstacles()

	deplacement_force.emit(
		entite, depart, destination, instantane
	)

	return true


func deplacer_en_ligne(
	entite: Entite,
	direction: Vector2i,
	nombre_cases: int
) -> void:
	if absi(direction.x) + absi(direction.y) != 1:
		return

	var destination := entite.cellule

	for i in maxi(0, nombre_cases):
		var suivante := destination + direction

		if not cellule_libre(suivante):
			break

		destination = suivante

	if destination != entite.cellule:
		deplacer_force(entite, destination)
		
		
func portee_max_effective(sort: Sort, lanceur: Entite) -> int:
	if not sort.portee_flexible:
		return sort.portee_max

	return maxi(
		sort.portee_min,
		sort.portee_max + lanceur.caracteristiques.portee
	)
	
	
func cellules_a_portee(sort: Sort) -> Array[Vector2i]:
	var lanceur := entite_active()
	var resultat: Array[Vector2i] = []

	for cellule in grille.cellules_dans_rayon(
		lanceur.cellule,
		sort.portee_min,
		portee_max_effective(sort, lanceur)
	):
		if cellule in grille.obstacles:
			continue

		if sort.lancer_en_ligne:
			if cellule.x != lanceur.cellule.x and cellule.y != lanceur.cellule.y:
				continue

		var valide := true

		for effet in sort.effets:
			if not effet.case_valide(self, lanceur, cellule):
				valide = false
				break

		if valide:
			resultat.append(cellule)

	return resultat


func a_ligne_de_vue(sort: Sort, cellule: Vector2i) -> bool:
	if not sort.ligne_de_vue:
		return true
	var lanceur := entite_active()
	var bloqueurs: Array[Vector2i] = grille.obstacles.duplicate()
	for entite in entites:
		if entite != lanceur:
			bloqueurs.append(entite.cellule)
	return grille.vue_degagee(lanceur.cellule, cellule, bloqueurs)


func cellules_ciblables(sort: Sort) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	for cellule in cellules_a_portee(sort):
		if a_ligne_de_vue(sort, cellule):
			resultat.append(cellule)
	return resultat


func peut_lancer(lanceur: Entite, sort: Sort) -> bool:
	if lanceur.pa < sort.cout_pa:
		return false
	if lanceur.relances.get(sort, 0) > 0:
		return false
	var deja_lances: int = lanceur.lancers_ce_tour.get(sort, 0)
	if sort.lancers_par_tour > 0 and deja_lances >= sort.lancers_par_tour:
		return false
	return true


func lancer_sort(sort: Sort, cellule: Vector2i) -> bool:
	var lanceur := entite_active()

	if not peut_lancer(lanceur, sort):
		return false

	if cellule not in cellules_ciblables(sort):
		return false

	lanceur.pa -= sort.cout_pa
	lanceur.lancers_ce_tour[sort] = lanceur.lancers_ce_tour.get(sort, 0) + 1

	if sort.relance > 0:
		lanceur.relances[sort] = sort.relance

	var zone := grille.cellules_dans_rayon(
		cellule, 0, sort.rayon_zone
	)

	var touchees: Array[Entite] = []

	for entite in entites:
		if entite.cellule in zone:
			touchees.append(entite)

	var coups: Array[Coup] = []

	for entite in touchees:
		for effet in sort.effets:
			if effet.concerne(lanceur, entite):
				var coup := effet.appliquer_en_combat(
					self, lanceur, entite
				)

				if coup != null:
					coups.append(coup)

	# Effets qui ciblent une case, même vide
	for effet in sort.effets:
		effet.appliquer_sur_case(self, lanceur, cellule)

	coups_infliges.emit(coups)

	for entite in touchees:
		if entite.pv <= 0:
			retirer(entite)

	return true


func retirer(entite: Entite):
	var index := entites.find(entite)
	entites.erase(entite)
	if index < index_tour:
		index_tour -= 1
	grille.bloquer(entite.cellule, false)
	mettre_a_jour_obstacles()


func fin_de_tour():
	# Celui qui termine récupère ses PA, PM et lancers, comme dans Dofus
	var sortant := entite_active()
	sortant.pa = sortant.pa_max
	sortant.pm = sortant.pm_max
	sortant.lancers_ce_tour.clear()

	index_tour = (index_tour + 1) % entites.size()
	if index_tour == 0:
		numero_tour += 1
	# Celui qui commence : relances et durée des états
	var entite := entite_active()
	for sort in entite.relances.keys():
		entite.relances[sort] -= 1
		if entite.relances[sort] <= 0:
			entite.relances.erase(sort)
	for etat_actif in entite.etats.duplicate():
		etat_actif.tours_restants -= 1
		if etat_actif.tours_restants <= 0:
			entite.etats.erase(etat_actif)
	mettre_a_jour_obstacles()


func mettre_a_jour_obstacles():
	for entite in entites:
		grille.bloquer(entite.cellule, entite != entite_active())
