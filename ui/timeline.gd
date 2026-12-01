class_name Timeline
extends HBoxContainer

const SHADER_DESATURATION := preload("res://ui/desaturation.gdshader")
const TAILLE_NORMALE := 48
const TAILLE_ACTIF := 64
const LARGEUR_BARRE := 8
const ESPACE := 3
const MARGE := 16
const COULEUR_FOND := Color(0.15, 0.15, 0.18)
const COULEUR_BORD := Color(0.35, 0.35, 0.4)
const COULEUR_ACTIF := Color(1.0, 0.85, 0.3)
const COULEUR_ALLIE := Color(0.3, 0.55, 0.9)
const COULEUR_ENNEMI := Color(0.85, 0.3, 0.3)
const COULEUR_FOND_VIE := Color(0, 0, 0, 0.6)


func _ready():
	add_theme_constant_override("separation", 6)


func afficher(ordre: Array[Entite], portraits: Dictionary):
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()

	for i in ordre.size():
		var entite := ordre[i]
		add_child(creer_case(entite, i == 0, portraits.get(entite)))

	set_anchors_and_offsets_preset(
		Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, MARGE
	)


func creer_case(entite: Entite, actif: bool, image: Texture2D) -> Panel:
	var taille := TAILLE_ACTIF if actif else TAILLE_NORMALE
	var bord := 3 if actif else 1
	var ratio := float(entite.pv) / entite.pv_max

	var case_entite := Panel.new()
	case_entite.custom_minimum_size = Vector2(
		bord * 2 + taille + ESPACE + LARGEUR_BARRE, bord * 2 + taille
	)
	case_entite.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = COULEUR_FOND
	style.set_corner_radius_all(4)
	style.set_border_width_all(bord)
	style.border_color = COULEUR_ACTIF if actif else COULEUR_BORD
	case_entite.add_theme_stylebox_override("panel", style)

	if image != null:
		var portrait := TextureRect.new()
		portrait.texture = image
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		portrait.position = Vector2(bord, bord)
		portrait.size = Vector2(taille, taille)
		var materiau := ShaderMaterial.new()
		materiau.shader = SHADER_DESATURATION
		materiau.set_shader_parameter("saturation", ratio)
		portrait.material = materiau
		case_entite.add_child(portrait)
	else:
		var initiale := Label.new()
		initiale.text = entite.nom.left(1)
		initiale.position = Vector2(bord, bord)
		initiale.size = Vector2(taille, taille)
		initiale.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initiale.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		initiale.add_theme_font_size_override("font_size", 24)
		case_entite.add_child(initiale)

	var fond_vie := ColorRect.new()
	fond_vie.color = COULEUR_FOND_VIE
	fond_vie.position = Vector2(bord + taille + ESPACE, bord)
	fond_vie.size = Vector2(LARGEUR_BARRE, taille)
	case_entite.add_child(fond_vie)

	var vie := ColorRect.new()
	if entite.equipe == 0:
		vie.color = COULEUR_ALLIE
	else:
		vie.color = COULEUR_ENNEMI
	vie.position = Vector2(0, taille * (1.0 - ratio))
	vie.size = Vector2(LARGEUR_BARRE, taille * ratio)
	fond_vie.add_child(vie)

	return case_entite
