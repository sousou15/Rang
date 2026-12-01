class_name Grille
extends RefCounted

var taille: int
var astar := AStarGrid2D.new()


func _init(p_taille: int):
	taille = p_taille
	astar.region = Rect2i(0, 0, taille, taille)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()


func toutes_les_cellules() -> Array[Vector2i]:
	var cellules: Array[Vector2i] = []
	for x in taille:
		for z in taille:
			cellules.append(Vector2i(x, z))
	return cellules


func distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func cellules_dans_rayon(
	centre: Vector2i, rayon_min: int, rayon_max: int
) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	for cellule in toutes_les_cellules():
		var d := distance(centre, cellule)
		if d >= rayon_min and d <= rayon_max:
			resultat.append(cellule)
	return resultat


func bloquer(cellule: Vector2i, bloquee: bool):
	astar.set_point_solid(cellule, bloquee)


func chemin(depart: Vector2i, arrivee: Vector2i) -> Array[Vector2i]:
	return astar.get_id_path(depart, arrivee)


func accessibles(depart: Vector2i, pm: int) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	for cellule in toutes_les_cellules():
		var d := chemin(depart, cellule).size() - 1
		if d >= 1 and d <= pm:
			resultat.append(cellule)
	return resultat


func cellule_vers_position(cellule: Vector2i) -> Vector3:
	var demi := taille / 2.0
	return Vector3(cellule.x - demi + 0.5, 0, cellule.y - demi + 0.5)


func position_vers_cellule(pos: Vector3) -> Vector2i:
	var demi := taille / 2.0
	return Vector2i(floori(pos.x + demi), floori(pos.z + demi))
