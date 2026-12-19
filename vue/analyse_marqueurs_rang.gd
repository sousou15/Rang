@tool
extends RefCounted
## Analyse pure des marqueurs. Partagée par l'éditeur, F6 et le futur
## générateur de CarteMonde, sans changer les fichiers de carte.

const MARQUEUR := preload("res://vue/marqueur_carte_rang.gd")
const ROLE := MARQUEUR.Role


static func analyser(carte: Node3D, dimensions: Vector2i, marqueurs: Array[Node3D],
		obstacles: Dictionary, eau: Dictionary) -> Dictionary:
	var region := Rect2i(Vector2i.ZERO, dimensions)
	var roles: Array[Dictionary] = [{}, {}, {}, {}]
	var invalides := {}
	var erreurs := PackedStringArray()
	var nombre_arrivees := 0

	for marqueur in marqueurs:
		var role: int = marqueur.role
		if role < ROLE.SORTIE or role > ROLE.ARRIVEE:
			continue
		if role == ROLE.ARRIVEE:
			nombre_arrivees += 1
		var refusees := 0
		for c in marqueur.cellules(carte, dimensions):
			if not region.has_point(c) or obstacles.has(c) or eau.has(c):
				invalides[c] = true
				refusees += 1
			else:
				roles[role][c] = true
		if refusees > 0:
			erreurs.append("%s : %d case(s) hors carte ou occupée(s)." % [marqueur.name, refusees])

	var sorties := roles[ROLE.SORTIE]
	var allies := roles[ROLE.ALLIE]
	var ennemis := roles[ROLE.ENNEMI]
	var arrivees := roles[ROLE.ARRIVEE]

	# Une sortie est prioritaire sur les placements. Jamais de case A et B
	# à la fois : signaler le conflit et exclure la case des deux équipes.
	var conflit_sorties := 0
	for c in sorties:
		var a := allies.erase(c)
		var b := ennemis.erase(c)
		if a or b:
			invalides[c] = true
			conflit_sorties += 1
	if conflit_sorties > 0:
		erreurs.append("%d case(s) de placement chevauchent une sortie." % conflit_sorties)

	var conflit_equipes := 0
	for c in allies.keys():
		if ennemis.has(c):
			allies.erase(c)
			ennemis.erase(c)
			invalides[c] = true
			conflit_equipes += 1
	if conflit_equipes > 0:
		erreurs.append("%d case(s) de placement sont communes aux deux équipes." % conflit_equipes)

	if allies.is_empty():
		erreurs.append("Ajouter des cases de placement alliées.")
	if ennemis.is_empty():
		erreurs.append("Ajouter des cases de placement ennemies.")

	# Le point d'arrivée doit être unique, libre et distinct d'une sortie.
	# Pour F6 seulement, un repli vers une case centrale libre permet
	# de prévisualiser même une carte encore inachevée.
	var arrivee := Vector2i(-1, -1)
	if nombre_arrivees == 1 and arrivees.size() == 1:
		var c: Vector2i = arrivees.keys()[0]
		if not sorties.has(c):
			arrivee = c
		else:
			invalides[c] = true
			erreurs.append("Le point d'arrivée est sur une sortie.")
	elif nombre_arrivees == 0:
		erreurs.append("Ajouter un point d'arrivée du joueur.")
	elif nombre_arrivees > 1:
		erreurs.append("Conserver un seul point d'arrivée du joueur.")
		for c in arrivees:
			invalides[c] = true
	var arrivee_valide := arrivee != Vector2i(-1, -1)
	if not arrivee_valide:
		var centre := Vector2i(floori(dimensions.x * 0.5), floori(dimensions.y * 0.5))
		var distance := 2147483647
		for z in dimensions.y:
			for x in dimensions.x:
				var c := Vector2i(x, z)
				if obstacles.has(c) or eau.has(c) or sorties.has(c):
					continue
				var d := absi(c.x - centre.x) + absi(c.y - centre.y)
				if d < distance:
					distance = d
					arrivee = c
		if arrivee == Vector2i(-1, -1):
			erreurs.append("Aucune case libre pour l'arrivée.")

	return {
		"sorties": _ordonner(sorties, dimensions),
		"allies": _ordonner(allies, dimensions),
		"ennemis": _ordonner(ennemis, dimensions),
		"arrivee": arrivee,
		"arrivee_valide": arrivee_valide,
		"invalides": invalides,
		"erreurs": erreurs,
	}


static func _ordonner(ensemble: Dictionary, dimensions: Vector2i) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	for z in dimensions.y:
		for x in dimensions.x:
			var c := Vector2i(x, z)
			if ensemble.has(c):
				resultat.append(c)
	return resultat
