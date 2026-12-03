class_name Hud
extends HBoxContainer

const COULEUR_PA := Color(1.0, 0.8, 0.25)
const COULEUR_PM := Color(0.35, 0.8, 0.4)
const TEXTE_SOMBRE := Color(0.1, 0.1, 0.1)
const MARGE_BAS := 12
const TAILLE_PASTILLE := 40
# Écart entre la fiole et les pastilles PA / PM
const ECART_PASTILLES := 18
# Écart entre le bloc central et ses voisins (fin de tour, sorts)
const ECART_COTES := 24
# Distance entre le centre de l'écran et le début des éléments voisins
const DECALAGE_COTES := (
	Fiole.LARGEUR / 2.0 + ECART_PASTILLES + TAILLE_PASTILLE + ECART_COTES
)
# Hauteur du centre du verre au-dessus du bas de l'écran
const HAUTEUR_VERRE := MARGE_BAS + Fiole.HAUTEUR - Fiole.CENTRE_TEXTE.y * Fiole.ECHELLE

var fiole := Fiole.new()
var texte_pa: Label
var texte_pm: Label


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", ECART_PASTILLES)

	texte_pa = ajouter_pastille(COULEUR_PA)
	fiole.size_flags_vertical = Control.SIZE_SHRINK_END
	add_child(fiole)
	texte_pm = ajouter_pastille(COULEUR_PM)

	set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGE_BAS
	)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func afficher(entite: Entite):
	fiole.afficher(entite.pv, entite.pv_max)
	texte_pa.text = str(entite.pa)
	texte_pm.text = str(entite.pm)


# Pastille alignée sur le centre du verre ; renvoie son texte
func ajouter_pastille(couleur: Color) -> Label:
	var support := Control.new()
	var sous_le_centre := Fiole.HAUTEUR - Fiole.CENTRE_TEXTE.y * Fiole.ECHELLE
	support.custom_minimum_size = Vector2(
		TAILLE_PASTILLE, sous_le_centre + TAILLE_PASTILLE / 2.0
	)
	support.size_flags_vertical = Control.SIZE_SHRINK_END
	support.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(support)

	var pastille := creer_pastille(TAILLE_PASTILLE)
	pastille.size = Vector2(TAILLE_PASTILLE, TAILLE_PASTILLE)
	colorer(pastille, couleur)
	support.add_child(pastille)
	return ajouter_texte(pastille, TEXTE_SOMBRE)


func ajouter_texte(pastille: Panel, couleur: Color) -> Label:
	var texte := Label.new()
	texte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texte.add_theme_color_override("font_color", couleur)
	pastille.add_child(texte)
	return texte


func creer_pastille(taille: int) -> Panel:
	var pastille := Panel.new()
	pastille.custom_minimum_size = Vector2(taille, taille)
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(taille / 2)
	pastille.add_theme_stylebox_override("panel", style)
	return pastille


func colorer(pastille: Panel, couleur: Color):
	var style: StyleBoxFlat = pastille.get_theme_stylebox("panel")
	style.bg_color = couleur
