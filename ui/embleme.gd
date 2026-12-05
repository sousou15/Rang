class_name Embleme
extends Node2D
# Symbole dessiné au fond du verre d'une fiole. Les points sont exprimés en
# pixels de fiole_vide.png, avec (0, 0) au centre du verre.

enum Forme { ETOILE, BOTTE, BOUCLIER }

const REMPLISSAGE := Color(1.0, 0.96, 0.85, 0.5)
const REVERS := Color(1.0, 0.96, 0.85, 0.75)
const SEMELLE := Color(0.25, 0.13, 0.06, 0.75)
const CONTOUR := Color(0.25, 0.13, 0.06, 0.8)
const EPAISSEUR := 14.0
const RAYON_ETOILE := 220.0
const RAYON_CREUX := 105.0

var forme: Forme
var teinte := Color.TRANSPARENT


func _init(p_forme: Forme):
	forme = p_forme


func _draw():
	match forme:
		Forme.ETOILE:
			dessiner_etoile()
		Forme.BOTTE:
			dessiner_botte()
		Forme.BOUCLIER:
			dessiner_bouclier()


func dessiner_etoile():
	var points := PackedVector2Array()
	for i in 10:
		var rayon := RAYON_ETOILE if i % 2 == 0 else RAYON_CREUX
		points.append(Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * rayon)
	dessiner_piece(points, REMPLISSAGE)


func dessiner_botte():
	# Tige et pied, bout arrondi vers la droite
	dessiner_piece(PackedVector2Array([
		Vector2(-120, -130), Vector2(50, -130), Vector2(38, -50),
		Vector2(45, 5), Vector2(80, 35), Vector2(145, 50),
		Vector2(190, 72), Vector2(212, 105), Vector2(215, 140),
		Vector2(-125, 140), Vector2(-135, 85), Vector2(-112, 20),
		Vector2(-110, -50),
	]), REMPLISSAGE)
	# Revers en haut de la tige
	dessiner_piece(PackedVector2Array([
		Vector2(-145, -200), Vector2(75, -200),
		Vector2(65, -125), Vector2(-135, -125),
	]), REVERS)
	# Semelle et talon
	dessiner_piece(PackedVector2Array([
		Vector2(-135, 140), Vector2(220, 140), Vector2(215, 178),
		Vector2(5, 178), Vector2(-10, 165), Vector2(-40, 165),
		Vector2(-45, 195), Vector2(-135, 195),
	]), SEMELLE)
	# Lacets
	for y in [-80.0, -35.0, 10.0]:
		draw_line(
			Vector2(-5, y), Vector2(42, y + 12), CONTOUR, EPAISSEUR, true
		)


func dessiner_piece(
	points: PackedVector2Array,
	couleur: Color
):
	var remplissage := couleur
	var bord := CONTOUR
	var epaisseur := EPAISSEUR

	if teinte.a > 0.0:
		remplissage = teinte
		bord = Color(0.1, 0.06, 0.12)
		epaisseur = 28.0

		if couleur == SEMELLE:
			remplissage = teinte.darkened(0.35)

	draw_colored_polygon(points, remplissage)

	var contour := points.duplicate()
	contour.append(points[0])
	draw_polyline(contour, bord, epaisseur, true)

func dessiner_bouclier() -> void:
	dessiner_piece(PackedVector2Array([
		Vector2(-170, -180),
		Vector2(170, -180),
		Vector2(155, 20),
		Vector2(100, 120),
		Vector2(0, 200),
		Vector2(-100, 120),
		Vector2(-155, 20)
	]), REMPLISSAGE)
