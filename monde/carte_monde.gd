@tool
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
@export var zone := "Rangi"
# Même bestiaire pour toutes les cartes de la zone. Désactiver ici pour
# une ville, un sanctuaire ou toute carte sans rencontres.
@export var groupes_monstres_actifs := true
# Chaîne plutôt que PackedScene : le serveur ne charge pas les décors 3D.
@export_file("*.tscn") var scene_decor := ""
@export var sorties_configurees := false
@export var sorties: Array[Vector2i] = []

func est_case_libre(cellule: Vector2i) -> bool:
	var ls := lignes()
	if cellule.y < 0 or cellule.y >= ls.size():
		return false
	if cellule.x < 0 or cellule.x >= ls[cellule.y].length():
		return false
	return ls[cellule.y][cellule.x] in [".", "A", "B"]


# Direction de sortie d'une case du bord du losange :
# (0, -1) nord (haut-droite), (1, 0) est (bas-droite),
# (0, 1) sud (bas-gauche), (-1, 0) ouest (haut-gauche).
# (0, 0) si ce n'est pas une sortie. Les coins n'en sont pas :
# ils touchent deux côtés à la fois.
func direction_sortie(cellule: Vector2i) -> Vector2i:
	if not est_case_libre(cellule):
		return Vector2i.ZERO
	if sorties_configurees and cellule not in sorties:
		return Vector2i.ZERO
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


# Une transition n'existe que si les deux cartes possèdent une ouverture
# réciproque. Les marqueurs des futures cartes restent éditables.
func a_sortie(direction: Vector2i) -> bool:
	if direction == Vector2i.ZERO:
		return false
	if sorties_configurees:
		for cellule in sorties:
			if direction_sortie(cellule) == direction:
				return true
		return false
	for y in hauteur():
		for x in largeur():
			if direction_sortie(Vector2i(x, y)) == direction:
				return true
	return false


func directions_accessibles(cartes: Dictionary) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var voisine := cartes.get(coordonnees + direction) as CarteMonde
		if voisine != null and a_sortie(direction) and voisine.a_sortie(-direction):
			resultat.append(direction)
	return resultat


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

	# Si la carte voisine a une autre taille ou une ouverture décalée,
	# choisit la sortie réciproque la plus proche sur le bon bord.
	if direction_sortie(arrivee) == -direction:
		return arrivee
	var meilleure := case_arrivee
	var distance := 2147483647
	for y in hauteur():
		for x in largeur():
			var cellule := Vector2i(x, y)
			if direction_sortie(cellule) != -direction:
				continue
			var ecart := absi(cellule.x - arrivee.x) + absi(cellule.y - arrivee.y)
			if ecart < distance:
				distance = ecart
				meilleure = cellule
	return meilleure


# Charge aussi les sous-dossiers de zones (serveur et clients).
static func charger_dossier(dossier: String) -> Dictionary:
	var cartes := {}
	_charger_recursif(dossier, cartes)
	return cartes


static func _charger_recursif(dossier: String, cartes: Dictionary) -> void:
	for fichier in ResourceLoader.list_directory(dossier):
		var chemin := dossier.path_join(fichier)
		if fichier.ends_with("/"):
			_charger_recursif(chemin.trim_suffix("/"), cartes)
		elif fichier.ends_with(".tres"):
			var carte := load(chemin) as CarteMonde
			if carte == null:
				continue
			if cartes.has(carte.coordonnees):
				push_error("Coordonnées de carte en double : %s" % carte.coordonnees)
				continue
			cartes[carte.coordonnees] = carte
