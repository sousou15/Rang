class_name CarteMonde
extends Carte
# Une carte du monde (exploration), repérée par ses coordonnées [x, y].
# Le plan texte vient de Carte : "." libre, "#" obstacle, "o" eau ou trou.

# Position dans le monde : x vers l'est, y vers le sud. [0, 0] = la Place.
@export var coordonnees := Vector2i.ZERO
# Fond peint de la carte. Vide = damier, cubes et eau, comme en combat.
@export var image: Texture2D
# Case où apparaît un joueur qui arrive sans venir d'une carte voisine.
@export var case_arrivee := Vector2i(7, 7)


# Direction de sortie d'une case du bord du losange :
# (0, -1) nord (haut-droite), (1, 0) est (bas-droite),
# (0, 1) sud (bas-gauche), (-1, 0) ouest (haut-gauche).
# (0, 0) si ce n'est pas une sortie. Les coins n'en sont pas :
# ils touchent deux côtés à la fois.
func direction_sortie(cellule: Vector2i) -> Vector2i:
	var dernier_x := largeur() - 1
	var dernier_y := hauteur() - 1
	var bord_x := cellule.x == 0 or cellule.x == dernier_x
	var bord_y := cellule.y == 0 or cellule.y == dernier_y

	# Ni l'un ni l'autre = intérieur ; les deux = coin.
	if bord_x == bord_y:
		return Vector2i.ZERO

	if cellule.x == 0:
		return Vector2i(-1, 0)
	if cellule.x == dernier_x:
		return Vector2i(1, 0)
	if cellule.y == 0:
		return Vector2i(0, -1)
	return Vector2i(0, 1)


# Case où l'on arrive sur CETTE carte en venant d'une voisine,
# en face de la case de sortie. Ex. sortie à l'est en (14, 5)
# -> arrivée à l'ouest en (0, 5).
func case_en_face(sortie: Vector2i, direction: Vector2i) -> Vector2i:
	var arrivee := sortie

	match direction:
		Vector2i(1, 0):
			arrivee.x = 0
		Vector2i(-1, 0):
			arrivee.x = largeur() - 1
		Vector2i(0, 1):
			arrivee.y = 0
		Vector2i(0, -1):
			arrivee.y = hauteur() - 1

	# Case bloquée en face : on retombe sur la case d'arrivée par défaut.
	if arrivee in cases_de("#") or arrivee in cases_de("o"):
		return case_arrivee

	return arrivee


# Charge toutes les cartes d'un dossier : coordonnées -> CarteMonde.
# Utilisé par le serveur ET par le client (chacun a les fichiers).
static func charger_dossier(dossier: String) -> Dictionary:
	var cartes := {}
	for fichier in ResourceLoader.list_directory(dossier):
		if not fichier.ends_with(".tres"):
			continue
		var carte := load(dossier.path_join(fichier)) as CarteMonde
		if carte != null:
			cartes[carte.coordonnees] = carte
	return cartes
