class_name InfoSurvol
extends PanelContainer
# Cadre affiché au survol d'une entité : son nom et ses PV, au-dessus de sa tête.

var etiquette := Label.new()


func _ready():
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette.add_theme_font_size_override("font_size", 16)
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(0.12, 0.12, 0.14, 0.92)
	fond.set_corner_radius_all(4)
	fond.set_content_margin_all(8)
	add_theme_stylebox_override("panel", fond)
	add_child(etiquette)


# point_ecran : position à l'écran du sommet de la tête de l'entité
func afficher(entite: Entite, point_ecran: Vector2):
	var texte := "%s\n%d / %d PV" % [
		entite.nom,
		entite.pv,
		entite.pv_max
	]

	var bouclier := entite.total_bouclier()

	if bouclier > 0:
		texte += "\n%d Bouclier" % bouclier

	etiquette.text = texte

	visible = true
	size = get_combined_minimum_size()

	var pos := point_ecran - Vector2(
		size.x / 2.0,
		size.y + 6.0
	)

	var ecran := get_viewport_rect().size

	pos.x = clampf(
		pos.x, 0.0, ecran.x - size.x
	)

	pos.y = clampf(
		pos.y, 0.0, ecran.y - size.y
	)

	position = pos


func masquer():
	visible = false
