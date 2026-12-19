class_name EauOrganique
extends MeshInstance3D
## Conserve le maillage des cases et construit un aperçu organique au lancement.
## À attacher aux MeshInstance3D d'eau. Aucune modification du plan logique.

const SHADER := preload("res://vue/eau_organique.gdshader")
const PRECISION := 32.0
const DIMENSION_MAX := 768
const MARGE := 1.25
const DISTANCE_MAX := 2.0
const DIAGONALE := 1.41421356
const PARAMETRES_COULEUR: Array[StringName] = [
	&"couleur_centre", &"couleur_berge", &"couleur_irisation", &"couleur_reflet",
	&"vitesse_courant", &"echelle_courant", &"intensite_irisation",
	&"intensite_reflets", &"lueur_eau", &"relief_vagues", &"influence_berge",
]

@export_range(0.0, 0.55, 0.01) var arrondi := 0.42
@export_range(0.10, 1.20, 0.01) var largeur_berge := 0.60
@export_range(0.03, 0.25, 0.01) var largeur_fondu := 0.12
@export_range(0.0, 0.45, 0.01) var largeur_sol_humide := 0.27
@export_range(0.0, 0.16, 0.01) var irregularite := 0.09
@export var couleur_sol_humide := Color(0.035, 0.09, 0.13)
## Une charca de décor reste organique même pendant le combat.
@export var decoratif := false

var maillage_initial: Mesh
var maillage_organique: PlaneMesh
var materiau_eau: ShaderMaterial
var champ_berges: ImageTexture
var origine_champ: Vector2
var taille_champ: Vector2


func _ready() -> void:
	preparer()


func preparer() -> void:
	if materiau_eau != null:
		return
	if mesh == null:
		push_warning("Eau organique sans maillage : " + name)
		return
	var faces := mesh.get_faces()
	var boite := mesh.get_aabb()
	if faces.size() < 3 or boite.size.x <= 0.0 or boite.size.z <= 0.0:
		push_warning("Eau organique : maillage horizontal invalide pour " + name)
		return

	# Tous les calculs sont en coordonnées locales, y compris pour un lac
	# dupliqué, tourné ou redimensionné (Eau2, par exemple).
	origine_champ = Vector2(boite.position.x, boite.position.z) - Vector2.ONE * MARGE
	var etendue := Vector2(boite.size.x, boite.size.z) + Vector2.ONE * 2.0 * MARGE
	var pas := maxf(1.0 / PRECISION, maxf(etendue.x, etendue.y) / float(DIMENSION_MAX))
	var dimensions := Vector2i(ceili(etendue.x / pas), ceili(etendue.y / pas))
	taille_champ = Vector2(dimensions) * pas
	var masque := rasteriser(faces, dimensions, pas)
	var rayon := maxi(0, roundi(arrondi * 0.8 / pas))
	if rayon > 0:
		# Deux flous séparables arrondissent les angles sans déformer le plan.
		for i in 2:
			masque = flouter(masque, dimensions, rayon, true)
			masque = flouter(masque, dimensions, rayon, false)
	var interieur := PackedByteArray()
	interieur.resize(masque.size())
	for i in masque.size():
		interieur[i] = 1 if masque[i] >= 0.5 else 0
	if not interieur.has(1):
		push_warning("Eau organique : le contour serait vide pour " + name)
		return
	var distances := calculer_distances(interieur, dimensions)
	var pixels := PackedByteArray()
	pixels.resize(interieur.size())
	for i in interieur.size():
		var distance := (distances[i] + 0.5) * pas
		if interieur[i] == 0:
			distance = -distance
		pixels[i] = roundi(clampf(0.5 + distance / (2.0 * DISTANCE_MAX), 0.0, 1.0) * 255.0)
	var image := Image.create_from_data(dimensions.x, dimensions.y, false, Image.FORMAT_R8, pixels)
	champ_berges = ImageTexture.create_from_image(image)

	# Le matériau initial reste intact ; on conserve sa palette irisée.
	var ancien := material_override as ShaderMaterial
	materiau_eau = ShaderMaterial.new()
	materiau_eau.shader = SHADER
	if ancien != null:
		for parametre in PARAMETRES_COULEUR:
			var valeur: Variant = ancien.get_shader_parameter(parametre)
			if valeur != null:
				materiau_eau.set_shader_parameter(parametre, valeur)
	materiau_eau.set_shader_parameter("champ_berges", champ_berges)
	materiau_eau.set_shader_parameter("origine_champ", origine_champ)
	materiau_eau.set_shader_parameter("taille_champ", taille_champ)
	materiau_eau.set_shader_parameter("distance_max", DISTANCE_MAX)
	materiau_eau.set_shader_parameter("largeur_berge", largeur_berge)
	materiau_eau.set_shader_parameter("largeur_fondu", largeur_fondu)
	materiau_eau.set_shader_parameter("largeur_sol_humide", largeur_sol_humide)
	materiau_eau.set_shader_parameter("irregularite", irregularite)
	materiau_eau.set_shader_parameter("couleur_sol_humide", couleur_sol_humide)
	materiau_eau.set_shader_parameter("origine_grille", Vector2(boite.position.x, boite.position.z))

	maillage_initial = mesh
	maillage_organique = PlaneMesh.new()
	maillage_organique.size = taille_champ
	var centre := origine_champ + taille_champ * 0.5
	maillage_organique.center_offset = Vector3(centre.x, boite.get_center().y, centre.y)
	material_override = materiau_eau
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	changer_mode_eau(false)


func changer_mode_eau(actif: bool) -> void:
	if materiau_eau == null:
		return
	var tactique := actif and not decoratif
	# En combat, les limites géométriques restent STRICTEMENT celles des cases.
	mesh = maillage_initial if tactique else maillage_organique
	materiau_eau.set_shader_parameter("mode_tactique", tactique)


func rasteriser(faces: PackedVector3Array, dimensions: Vector2i, pas: float) -> PackedFloat32Array:
	var masque := PackedFloat32Array()
	masque.resize(dimensions.x * dimensions.y)
	# Rasterisation locale de chaque triangle. Le coût dépend de la surface
	# des triangles, pas du nombre de cases multiplié par toute la texture.
	for i in range(0, faces.size(), 3):
		var a := (Vector2(faces[i].x, faces[i].z) - origine_champ) / pas
		var b := (Vector2(faces[i + 1].x, faces[i + 1].z) - origine_champ) / pas
		var c := (Vector2(faces[i + 2].x, faces[i + 2].z) - origine_champ) / pas
		if absf((b - a).cross(c - a)) < 0.00001:
			continue
		var xmin := clampi(floori(minf(a.x, minf(b.x, c.x))), 0, dimensions.x - 1)
		var xmax := clampi(ceili(maxf(a.x, maxf(b.x, c.x))), 0, dimensions.x - 1)
		var ymin := clampi(floori(minf(a.y, minf(b.y, c.y))), 0, dimensions.y - 1)
		var ymax := clampi(ceili(maxf(a.y, maxf(b.y, c.y))), 0, dimensions.y - 1)
		for y in range(ymin, ymax + 1):
			for x in range(xmin, xmax + 1):
				var p := Vector2(x + 0.5, y + 0.5)
				var ab := (b - a).cross(p - a)
				var bc := (c - b).cross(p - b)
				var ca := (a - c).cross(p - c)
				if (ab >= -0.0001 and bc >= -0.0001 and ca >= -0.0001) or (ab <= 0.0001 and bc <= 0.0001 and ca <= 0.0001):
					masque[y * dimensions.x + x] = 1.0
	return masque


func flouter(source: PackedFloat32Array, dimensions: Vector2i, rayon: int, horizontal: bool) -> PackedFloat32Array:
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


func calculer_distances(interieur: PackedByteArray, dimensions: Vector2i) -> PackedFloat32Array:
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
