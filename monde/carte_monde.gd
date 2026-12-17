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
