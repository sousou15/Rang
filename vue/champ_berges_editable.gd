@tool
extends RefCounted
## Champ de distance arrondi à partir de cases unitaires. Même traitement
## que l'eau organique existante, utilisable également dans l'éditeur.

const PRECISION := 32.0
const DIMENSION_MAX := 768
const MARGE := 1.25
const DISTANCE_MAX := 2.0
const DIAGONALE := 1.41421356


static func construire(cases: Array[Vector2i], demi_taille: Vector2, arrondi: float) -> Dictionary:
	if cases.is_empty():
		return {}
	var min_c := cases[0]
	var max_c := cases[0]
	var ensemble := {}
	for c in cases:
		ensemble[c] = true
		min_c = Vector2i(mini(min_c.x, c.x), mini(min_c.y, c.y))
		max_c = Vector2i(maxi(max_c.x, c.x), maxi(max_c.y, c.y))
	var origine := Vector2(min_c) - demi_taille - Vector2.ONE * MARGE
	var etendue := Vector2(max_c - min_c + Vector2i.ONE) + Vector2.ONE * 2.0 * MARGE
	var pas := maxf(1.0 / PRECISION, maxf(etendue.x, etendue.y) / float(DIMENSION_MAX))
	var dimensions := Vector2i(ceili(etendue.x / pas), ceili(etendue.y / pas))
	var taille := Vector2(dimensions) * pas
	var masque := PackedFloat32Array()
	masque.resize(dimensions.x * dimensions.y)

	# Rasterisation directe des cases : pas de triangles à tester par pixel.
	for y in dimensions.y:
		for x in dimensions.x:
			var p := origine + demi_taille + Vector2(x + 0.5, y + 0.5) * pas
			if ensemble.has(Vector2i(floori(p.x), floori(p.y))):
				masque[y * dimensions.x + x] = 1.0
	var rayon := maxi(0, roundi(arrondi * 0.8 / pas))
	if rayon > 0:
		for i in 2:
			masque = flouter(masque, dimensions, rayon, true)
			masque = flouter(masque, dimensions, rayon, false)
	var interieur := PackedByteArray()
	interieur.resize(masque.size())
	for i in masque.size():
		interieur[i] = 1 if masque[i] >= 0.5 else 0
	if not interieur.has(1):
		# Une petite case ne doit jamais disparaître à cause des arrondis.
		for y in dimensions.y:
			for x in dimensions.x:
				var p := origine + demi_taille + Vector2(x + 0.5, y + 0.5) * pas
				interieur[y * dimensions.x + x] = int(ensemble.has(Vector2i(floori(p.x), floori(p.y))))
	var distances := calculer_distances(interieur, dimensions)
	var pixels := PackedByteArray()
	pixels.resize(interieur.size())
	for i in interieur.size():
		var distance := (distances[i] + 0.5) * pas
		if interieur[i] == 0:
			distance = -distance
		pixels[i] = roundi(clampf(0.5 + distance / (2.0 * DISTANCE_MAX), 0.0, 1.0) * 255.0)
	var image := Image.create_from_data(dimensions.x, dimensions.y, false, Image.FORMAT_R8, pixels)
	return {"texture": ImageTexture.create_from_image(image), "origine": origine, "taille": taille}


static func flouter(source: PackedFloat32Array, dimensions: Vector2i, rayon: int, horizontal: bool) -> PackedFloat32Array:
	var resultat := PackedFloat32Array()
	resultat.resize(source.size())
	var longueur := dimensions.x if horizontal else dimensions.y
	var lignes := dimensions.y if horizontal else dimensions.x
	var pas := 1 if horizontal else dimensions.x
	var inverse := 1.0 / float(rayon * 2 + 1)
	for ligne in lignes:
		var debut := ligne * dimensions.x if horizontal else ligne
		var somme := 0.0
		for d in range(-rayon, rayon + 1):
			somme += source[debut + clampi(d, 0, longueur - 1) * pas]
		for i in longueur:
			resultat[debut + i * pas] = somme * inverse
			somme += source[debut + clampi(i + rayon + 1, 0, longueur - 1) * pas]
			somme -= source[debut + clampi(i - rayon, 0, longueur - 1) * pas]
	return resultat


static func calculer_distances(interieur: PackedByteArray, dimensions: Vector2i) -> PackedFloat32Array:
	var w := dimensions.x
	var h := dimensions.y
	var distances := PackedFloat32Array()
	distances.resize(interieur.size())
	distances.fill(float(w + h))
	# Pixels voisins de part et d'autre du contour arrondi.
	for y in h:
		for x in w:
			var i := y * w + x
			var v := interieur[i]
			if (x > 0 and interieur[i - 1] != v) or (x + 1 < w and interieur[i + 1] != v) or (y > 0 and interieur[i - w] != v) or (y + 1 < h and interieur[i + w] != v):
				distances[i] = 0.0
	# Distance de chanfrein à huit voisins, deux passes en O(nombre de pixels).
	for y in h:
		for x in w:
			var i := y * w + x
			var d := distances[i]
			if x > 0:
				d = minf(d, distances[i - 1] + 1.0)
			if y > 0:
				d = minf(d, distances[i - w] + 1.0)
				if x > 0:
					d = minf(d, distances[i - w - 1] + DIAGONALE)
				if x + 1 < w:
					d = minf(d, distances[i - w + 1] + DIAGONALE)
			distances[i] = d
	for y in range(h - 1, -1, -1):
		for x in range(w - 1, -1, -1):
			var i := y * w + x
			var d := distances[i]
			if x + 1 < w:
				d = minf(d, distances[i + 1] + 1.0)
			if y + 1 < h:
				d = minf(d, distances[i + w] + 1.0)
				if x > 0:
					d = minf(d, distances[i + w - 1] + DIAGONALE)
				if x + 1 < w:
					d = minf(d, distances[i + w + 1] + DIAGONALE)
			distances[i] = d
	return distances
