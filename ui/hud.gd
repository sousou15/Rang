class_name Hud
extends HBoxContainer

const COULEUR_VIE := Color(0.85, 0.2, 0.25)
const COULEUR_PA := Color(1.0, 0.8, 0.25)
const COULEUR_PM := Color(0.35, 0.8, 0.4)
const COULEUR_ETEINTE := Color(0.3, 0.3, 0.3)
const TEXTE_CLAIR := Color(1, 1, 1)
const TEXTE_SOMBRE := Color(0.1, 0.1, 0.1)
const MARGE := 16

var sphere_vie: Panel
var texte_vie: Label
var texte_pa: Label
var texte_pm: Label


func _ready():
	add_theme_constant_override("separation", 16)

	sphere_vie = creer_pastille(56)
	texte_vie = ajouter_texte(sphere_vie, TEXTE_CLAIR)
	add_child(sphere_vie)

	var pastille_pa := creer_pastille(40)
	pastille_pa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	colorer(pastille_pa, COULEUR_PA)
	texte_pa = ajouter_texte(pastille_pa, TEXTE_SOMBRE)
	add_child(pastille_pa)

	var pastille_pm := creer_pastille(40)
	pastille_pm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	colorer(pastille_pm, COULEUR_PM)
	texte_pm = ajouter_texte(pastille_pm, TEXTE_SOMBRE)
	add_child(pastille_pm)

	set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGE
	)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func afficher(entite: Entite):
	var ratio := float(entite.pv) / entite.pv_max
	colorer(sphere_vie, COULEUR_ETEINTE.lerp(COULEUR_VIE, ratio))
	texte_vie.text = str(entite.pv)
	texte_pa.text = str(entite.pa)
	texte_pm.text = str(entite.pm)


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
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(taille / 2)
	pastille.add_theme_stylebox_override("panel", style)
	return pastille


func colorer(pastille: Panel, couleur: Color):
	var style: StyleBoxFlat = pastille.get_theme_stylebox("panel")
	style.bg_color = couleur
