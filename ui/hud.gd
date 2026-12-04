class_name Hud
extends HBoxContainer

const LIQUIDE_PA := Color(0.95, 0.62, 0.05)
const CLAIR_PA := Color(1.0, 0.85, 0.3)
const LIQUIDE_PM := Color(0.12, 0.65, 0.25)
const CLAIR_PM := Color(0.5, 0.92, 0.4)
const MARGE_BAS := 28
# Longueur visible des tubes entre les petites fioles et la grande
const LONGUEUR_TUBE := 12.0
# Vide transparent des petites fioles à la hauteur du tube,
# mesuré dans fiole_vide.png (bord du cuivre à 32 et 763 px sur 820)
const MARGE_GAUCHE_PETITE := 32 * Fiole.ECHELLE_PETITE
const MARGE_DROITE_PETITE := (820 - 763) * Fiole.ECHELLE_PETITE
# Écart entre le bloc central et ses voisins (fin de tour, sorts)
const ECART_COTES := 24
# Distance entre le centre de l'écran et le début des éléments voisins
const DECALAGE_COTES := (
	Fiole.LARGEUR / 2.0 + LONGUEUR_TUBE - MARGE_GAUCHE_PETITE
	+ Fiole.LARGEUR_PETITE + ECART_COTES
)
# Hauteur du centre du grand verre au-dessus du bas de l'écran
const HAUTEUR_VERRE := MARGE_BAS + Fiole.HAUTEUR - Fiole.CENTRE_TEXTE.y * Fiole.ECHELLE

var fiole_pa := Fiole.petite(LIQUIDE_PA, CLAIR_PA, Embleme.Forme.ETOILE)
var fiole_vie := Fiole.new()
var fiole_pm := Fiole.petite(LIQUIDE_PM, CLAIR_PM, Embleme.Forme.BOTTE)
var tube_pa := Tube.new(
	LIQUIDE_PA, CLAIR_PA,
	LONGUEUR_TUBE - MARGE_DROITE_PETITE, MARGE_DROITE_PETITE, 0.0
)
var tube_pm := Tube.new(
	LIQUIDE_PM, CLAIR_PM,
	LONGUEUR_TUBE - MARGE_GAUCHE_PETITE, 0.0, MARGE_GAUCHE_PETITE
)


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 0)

	# Les fioles reposent sur la même ligne de base, reliées par les tubes
	for fiole in [fiole_pa, fiole_vie, fiole_pm]:
		fiole.size_flags_vertical = Control.SIZE_SHRINK_END
	for element in [fiole_pa, tube_pa, fiole_vie, tube_pm, fiole_pm]:
		add_child(element)

	set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGE_BAS
	)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func afficher(entite: Entite):
	fiole_pa.afficher(entite.pa, entite.pa_max)
	fiole_vie.afficher(entite.pv, entite.pv_max)
	fiole_pm.afficher(entite.pm, entite.pm_max)
