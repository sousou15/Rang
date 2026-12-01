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


func fin_de_tour():
	index_tour = (index_tour + 1) % entites.size()
	var entite := entite_active()
	entite.pa = entite.pa_max
	entite.pm = entite.pm_max
	mettre_a_jour_obstacles()


func mettre_a_jour_obstacles():
	for entite in entites:
		grille.bloquer(entite.cellule, entite != entite_active())
