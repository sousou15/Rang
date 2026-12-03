class_name BarreSorts
extends HBoxContainer

signal sort_clique(sort: Sort)

const COLONNES := 10
const RANGEES := 2

# --- Position générale de la barre ---
# Le « repère » est le point commun au cadre, au fond et à la grille.
# X : distance après Hud.DECALAGE_COTES. Hauteur : au-dessus du bas de l'écran.
const REPERE_X := 351.5
const HAUTEUR_CENTRE := 107

# Chaque décalage est en pixels d'écran par rapport au repère :
# X positif = vers la droite, Y positif = vers le bas.

# --- Cadre en cuivre ---
const TEXTURE_CADRE := preload("res://ui/cadre_sorts.png")
const CADRE_POSITION := Vector2(0, 0)
const CADRE_TAILLE := Vector2(749.3, 278.7)  # image PNG entière, marges comprises
# Centre du vide intérieur, mesuré en pixels de l'image
const CENTRE_CADRE := Vector2(1088, 339)

# --- Fond violet ---
const FOND_POSITION := Vector2(0, 0)
const FOND_TAILLE := Vector2(672, 132)  # les bords passent sous le cadre
const RAYON_FOND := 54

# --- Ombre du cadre sur le fond (effet encastré) ---
const OMBRE_DECALAGES: Array[Vector2] = [Vector2(0, 5), Vector2(0, -2)]
const COULEUR_OMBRE := Color(0, 0, 0, 0.4)

# --- Grille des cases ---
const GRILLE_POSITION := Vector2(0, 0)
const TAILLE_CASE := 52  # les cases restent carrées
const ESPACE_CASES_H := 5
const ESPACE_CASES_V := 5
const LARGEUR_GRILLE := COLONNES * TAILLE_CASE + (COLONNES - 1) * ESPACE_CASES_H
const HAUTEUR_GRILLE := RANGEES * TAILLE_CASE + (RANGEES - 1) * ESPACE_CASES_V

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
	grille_cases.add_theme_constant_override("h_separation", ESPACE_CASES_H)
	grille_cases.add_theme_constant_override("v_separation", ESPACE_CASES_V)
	# Les cases gardent un filtrage ordinaire
	grille_cases.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(grille_cases)
	resized.connect(queue_redraw)


# Dessiné derrière les cases : le fond violet, l'ombre, puis le cadre en cuivre
func _draw():
	# La barre est centrée sur la grille : on retrouve le repère commun
	var repere := size / 2.0 - GRILLE_POSITION
	var echelle := CADRE_TAILLE / texture_cadre.get_size()
	var zone_cadre := Rect2(
		repere + CADRE_POSITION - CENTRE_CADRE * echelle, CADRE_TAILLE
	)
	draw_style_box(
		style_fond,
		Rect2(repere + FOND_POSITION - FOND_TAILLE / 2.0, FOND_TAILLE)
	)
	# La silhouette du cadre, assombrie et décalée, donne la profondeur
	for decalage in OMBRE_DECALAGES:
		var zone_ombre := Rect2(zone_cadre.position + decalage, zone_cadre.size)
		draw_texture_rect(texture_cadre, zone_ombre, false, COULEUR_OMBRE)
	draw_texture_rect(texture_cadre, zone_cadre, false)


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


# À droite des fioles : on place la grille par rapport au repère
func placer():
	var centre_x := Hud.DECALAGE_COTES + REPERE_X + GRILLE_POSITION.x
	var centre_y := -HAUTEUR_CENTRE + GRILLE_POSITION.y
	var gauche := centre_x - LARGEUR_GRILLE / 2.0
	var haut := centre_y - HAUTEUR_GRILLE / 2.0
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = gauche
	offset_right = gauche
	offset_top = haut
	offset_bottom = haut
	grow_horizontal = Control.GROW_DIRECTION_END
	grow_vertical = Control.GROW_DIRECTION_END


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
