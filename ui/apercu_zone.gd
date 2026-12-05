class_name ApercuZone
extends Control

const COULEUR_VIDE := Color("#35263f")
const COULEUR_ZONE := Color("#a855c4")
const COULEUR_CENTRE := Color("#f0b5ff")
const COULEUR_BORD := Color("#574263")
const COULEUR_BORD_ZONE := Color("#dc8df1")

var rayon := 0


func _init(p_rayon: int = 0):
	rayon = maxi(0, p_rayon)
	custom_minimum_size = Vector2(110, 110)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready():
	resized.connect(queue_redraw)
	queue_redraw()


func _draw():
	var demi := maxi(2, rayon)
	var dimension := demi * 2 + 1

	var taille_case := minf(
		size.x, size.y
	) / float(dimension)

	var centre := size / 2.0

	for x in range(-demi, demi + 1):
		for y in range(-demi, demi + 1):
			var distance := absi(x) + absi(y)
			var dans_zone := distance <= rayon

			var couleur := COULEUR_VIDE
			var bord := COULEUR_BORD

			if dans_zone:
				couleur = COULEUR_ZONE
				bord = COULEUR_BORD_ZONE

			if x == 0 and y == 0:
				couleur = COULEUR_CENTRE

			var origine := (
				centre
				+ Vector2(x, y) * taille_case
				- Vector2.ONE * taille_case / 2.0
				+ Vector2.ONE
			)

			var rectangle := Rect2(
				origine,
				Vector2.ONE * (taille_case - 2.0)
			)

			draw_rect(rectangle, couleur)
			draw_rect(rectangle, bord, false, 1.0)
