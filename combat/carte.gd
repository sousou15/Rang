class_name Carte
extends Resource

@export var nom := ""
@export_multiline var plan := ""


func lignes() -> PackedStringArray:
	var resultat := PackedStringArray()
	for ligne in plan.split("\n"):
		var propre := ligne.strip_edges()
		if not propre.is_empty():
			resultat.append(propre)
	return resultat


func hauteur() -> int:
	return lignes().size()


func largeur() -> int:
	var plus_longue := 0
	for ligne in lignes():
		plus_longue = maxi(plus_longue, ligne.length())
	return plus_longue


func cases_de(symbole: String) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	var lignes_plan := lignes()
	for z in lignes_plan.size():
		var ligne := lignes_plan[z]
		for x in ligne.length():
			if ligne[x] == symbole:
				resultat.append(Vector2i(x, z))
	return resultat
