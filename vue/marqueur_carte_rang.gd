@tool
extends Marker3D
## Marqueur logique déplaçable avec le gizmo Godot.
## Les dimensions sont toujours exprimées en cases, indépendamment de l'échelle.

enum Role { SORTIE, ALLIE, ENNEMI, ARRIVEE }

@export var role: Role = Role.SORTIE

@export_group("Sortie")
@export_enum("Auto (bord le plus proche)", "Nord (Z-)", "Est (X+)", "Sud (Z+)", "Ouest (X-)") var cote := 0
@export_range(1, 38, 1) var largeur_sortie := 3

@export_group("Placement")
@export_range(1, 16, 1) var cases_x := 2
@export_range(1, 16, 1) var cases_z := 2


func _position_grille(carte: Node3D, dimensions: Vector2i) -> Vector2:
	var p := carte.to_local(global_position)
	return Vector2(p.x, p.z) + Vector2(dimensions) * 0.5


func direction(carte: Node3D, dimensions: Vector2i) -> Vector2i:
	var directions := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	if cote >= 1 and cote <= 4:
		return directions[cote - 1]
	var p := _position_grille(carte, dimensions)
	var distances := [p.y, float(dimensions.x) - p.x, float(dimensions.y) - p.y, p.x]
	var index := 0
	for i in range(1, distances.size()):
		if distances[i] < distances[index]:
			index = i
	return directions[index]


func cellules(carte: Node3D, dimensions: Vector2i) -> Array[Vector2i]:
	var p := _position_grille(carte, dimensions)
	var resultat: Array[Vector2i] = []
	if role == Role.SORTIE:
		var dir := direction(carte, dimensions)
		var horizontal := dir.y != 0
		var longueur := dimensions.x if horizontal else dimensions.y
		var nombre := clampi(largeur_sortie, 1, longueur - 2)
		var centre := p.x if horizontal else p.y
		var debut := clampi(floori(centre - nombre * 0.5 + 0.5), 1, longueur - 1 - nombre)
		for n in range(debut, debut + nombre):
			# Les coins ne sont jamais des sorties dans CarteMonde.
			if horizontal:
				resultat.append(Vector2i(n, 0 if dir.y < 0 else dimensions.y - 1))
			else:
				resultat.append(Vector2i(0 if dir.x < 0 else dimensions.x - 1, n))
		return resultat

	var taille := Vector2i.ONE
	if role == Role.ALLIE or role == Role.ENNEMI:
		taille = Vector2i(clampi(cases_x, 1, 16), clampi(cases_z, 1, 16))
	var origine := p - Vector2(taille) * 0.5 + Vector2(0.5, 0.5)
	var debut := Vector2i(floori(origine.x), floori(origine.y))
	for z in range(taille.y):
		for x in range(taille.x):
			resultat.append(debut + Vector2i(x, z))
	return resultat


# Position réelle du gizmo au centre des mêmes cellules logiques.
# On ne centre pas sur les seules cellules valides : un conflit reste visible.
func position_alignee(carte: Node3D, dimensions: Vector2i) -> Vector3:
	var cases := cellules(carte, dimensions)
	if cases.is_empty():
		return position
	var centre := Vector2.ZERO
	for cellule in cases:
		centre += Vector2(cellule) + Vector2(0.5, 0.5)
	centre = centre / float(cases.size()) - Vector2(dimensions) * 0.5
	var cible := carte.to_global(Vector3(centre.x, 0.0, centre.y))
	return (get_parent() as Node3D).to_local(cible)
