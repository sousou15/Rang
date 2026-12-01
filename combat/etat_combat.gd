class_name EtatCombat
extends RefCounted

var grille: Grille
var entites: Array[Entite] = []
var index_tour := 0


func _init(p_grille: Grille, p_entites: Array[Entite]):
	grille = p_grille
	entites = p_entites
	mettre_a_jour_obstacles()


func entite_active() -> Entite:
	return entites[index_tour]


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


func cellules_a_portee(sort: Sort) -> Array[Vector2i]:
	var lanceur := entite_active()
	return grille.cellules_dans_rayon(
		lanceur.cellule, sort.portee_min, sort.portee_max
	)


func lancer_sort(sort: Sort, cellule: Vector2i) -> bool:
	var lanceur := entite_active()
	if lanceur.pa < sort.cout_pa:
		return false
	if cellule not in cellules_a_portee(sort):
		return false
	lanceur.pa -= sort.cout_pa

	var zone := grille.cellules_dans_rayon(cellule, 0, sort.rayon_zone)
	var touchees: Array[Entite] = []
	for entite in entites:
		if entite.cellule in zone:
			touchees.append(entite)

	for entite in touchees:
		for effet in sort.effets:
			if effet.concerne(lanceur, entite):
				effet.appliquer(lanceur, entite)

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
	index_tour = (index_tour + 1) % entites.size()
	var entite := entite_active()
	entite.pa = entite.pa_max
	entite.pm = entite.pm_max
	mettre_a_jour_obstacles()


func mettre_a_jour_obstacles():
	for entite in entites:
		grille.bloquer(entite.cellule, entite != entite_active())
