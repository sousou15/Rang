class_name BarreSorts
extends HBoxContainer

signal sort_clique(sort: Sort)

const COLONNES := 10
const RANGEES := 2
const TAILLE_CASE := 52
const ESPACE_CASES := 4
const LARGEUR_GRILLE := COLONNES * TAILLE_CASE + (COLONNES - 1) * ESPACE_CASES
const HAUTEUR_GRILLE := RANGEES * TAILLE_CASE + (RANGEES - 1) * ESPACE_CASES
# Cadre peint autour des cases : cadre_sorts.png réduit à l'écran
const TEXTURE_CADRE := preload("res://ui/cadre_sorts.png")
const ECHELLE_CADRE := 0.365
const LARGEUR_CADRE := 2142 * ECHELLE_CADRE
# Centre du vide intérieur, et taille du fond, en pixels de l'image
const CENTRE_CADRE := Vector2(1071, 246.5)
const TAILLE_FOND := Vector2(1815, 335)
const RAYON_FOND := 46
# Le bord gauche du cadre se rapproche un peu de la fiole de PM
const RECUL_CADRE := 18
# Hauteur du centre de la barre au-dessus du bas de l'écran
const HAUTEUR_CENTRE := 114
const COULEUR_CUIVRE_CLAIR := Color(0.95, 0.82, 0.55)
const COULEUR_FOND := Color(0.2, 0.14, 0.26, 0.96)
const COULEUR_CASE := Color(0.12, 0.08, 0.17)
const COULEUR_CASE_SURVOL := Color(0.26, 0.18, 0.34)
const COULEUR_BORD_CASE := Color(0.46, 0.34, 0.58)
const COULEUR_BORD_VIDE := Color(0.3, 0.23, 0.38)
const COULEUR_SELECTION := Color(1.0, 0.82, 0.3)

var boutons := {}
var grille_cases := GridContainer.new()
var texture_cadre: ImageTexture
var style_fond := StyleBoxFlat.new()
var style_normal := creer_style_case(COULEUR_CASE, COULEUR_BORD_CASE, 2)
var style_survol := creer_style_case(COULEUR_CASE_SURVOL, COULEUR_CUIVRE_CLAIR, 2)
var style_choisi := creer_style_case(COULEUR_CASE_SURVOL, COULEUR_SELECTION, 3)
var style_vide := creer_style_case(COULEUR_CASE, COULEUR_BORD_VIDE, 1)


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	style_fond.bg_color = COULEUR_FOND
	style_fond.set_corner_radius_all(RAYON_FOND)

	# Versions réduites de l'image : le cadre reste net une fois rétréci
	var image := TEXTURE_CADRE.get_image()
	image.generate_mipmaps()
	texture_cadre = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	grille_cases.columns = COLONNES
	grille_cases.add_theme_constant_override("h_separation", ESPACE_CASES)
	grille_cases.add_theme_constant_override("v_separation", ESPACE_CASES)
	# Les cases gardent un filtrage ordinaire
	grille_cases.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(grille_cases)
	resized.connect(queue_redraw)


# Dessiné derrière les cases : le fond violet puis le cadre en cuivre
func _draw():
	var centre := size / 2.0
	var taille_fond := TAILLE_FOND * ECHELLE_CADRE
	draw_style_box(style_fond, Rect2(centre - taille_fond / 2.0, taille_fond))
	draw_texture_rect(
		texture_cadre,
		Rect2(
			centre - CENTRE_CADRE * ECHELLE_CADRE,
			texture_cadre.get_size() * ECHELLE_CADRE
		),
		false
	)


func afficher_sorts(sorts: Array[Sort]):
	for enfant in grille_cases.get_children():
		grille_cases.remove_child(enfant)
		enfant.queue_free()
	boutons.clear()

	for i in COLONNES * RANGEES:
		if i < sorts.size():
			var bouton := creer_case_sort(sorts[i])
			boutons[sorts[i]] = bouton
			grille_cases.add_child(bouton)
		else:
			grille_cases.add_child(creer_case_vide())
		if i < COLONNES:
			ajouter_touche(grille_cases.get_child(i), str((i + 1) % 10))

	placer()


func creer_case_sort(sort: Sort) -> Button:
	var bouton := Button.new()
	bouton.custom_minimum_size = Vector2(TAILLE_CASE, TAILLE_CASE)
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.text = sort.nom
	bouton.clip_text = true
	bouton.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bouton.add_theme_font_size_override("font_size", 10)
	appliquer_style(bouton, style_normal, style_survol)
	bouton.add_theme_stylebox_override("disabled", style_vide)
	bouton.pressed.connect(func(): sort_clique.emit(sort))
	return bouton


func creer_case_vide() -> Panel:
	var case_vide := Panel.new()
	case_vide.custom_minimum_size = Vector2(TAILLE_CASE, TAILLE_CASE)
	case_vide.add_theme_stylebox_override("panel", style_vide)
	return case_vide


func ajouter_touche(case_barre: Control, texte: String):
	var touche := Label.new()
	touche.text = texte
	touche.position = Vector2(4, 0)
	touche.add_theme_font_size_override("font_size", 10)
	touche.add_theme_color_override("font_color", COULEUR_CUIVRE_CLAIR)
	case_barre.add_child(touche)


func creer_style_case(fond: Color, bord: Color, epaisseur: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.border_color = bord
	style.set_border_width_all(epaisseur)
	style.set_corner_radius_all(6)
	# Même marge pour tous les états : le texte ne bouge pas à la sélection
	style.set_content_margin_all(1)
	return style


func appliquer_style(bouton: Button, normal: StyleBox, survol: StyleBox):
	bouton.add_theme_stylebox_override("normal", normal)
	bouton.add_theme_stylebox_override("hover", survol)
	bouton.add_theme_stylebox_override("pressed", survol)


# À droite des fioles : on place les cases, le cadre se dessine autour
func placer():
	var centre_x := Hud.DECALAGE_COTES - RECUL_CADRE + LARGEUR_CADRE / 2.0
	var gauche := centre_x - LARGEUR_GRILLE / 2.0
	var bas := HAUTEUR_CENTRE - HAUTEUR_GRILLE / 2.0
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = gauche
	offset_right = gauche
	offset_top = -bas
	offset_bottom = -bas
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func mettre_a_jour(etat: EtatCombat, lanceur: Entite, selectionne: Sort):
	for sort in boutons:
		var bouton: Button = boutons[sort]
		bouton.disabled = not etat.peut_lancer(lanceur, sort)

		var tours: int = lanceur.relances.get(sort, 0)
		if tours > 0:
			bouton.text = str(tours)
		else:
			bouton.text = sort.nom

		if sort == selectionne:
			appliquer_style(bouton, style_choisi, style_choisi)
		else:
			appliquer_style(bouton, style_normal, style_survol)
