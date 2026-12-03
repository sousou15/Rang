class_name BarreSorts
extends HBoxContainer

signal sort_clique(sort: Sort)

const COLONNES := 10
const RANGEES := 2
const TAILLE_CASE := 52
const ESPACE_CASES := 4
const MARGE_CADRE := 10
const BORD_CADRE := 3
const TAILLE_RIVET := 6
const COULEUR_CUIVRE := Color(0.72, 0.5, 0.24)
const COULEUR_CUIVRE_CLAIR := Color(0.95, 0.82, 0.55)
const COULEUR_FOND := Color(0.2, 0.14, 0.26, 0.96)
const COULEUR_CASE := Color(0.12, 0.08, 0.17)
const COULEUR_CASE_SURVOL := Color(0.26, 0.18, 0.34)
const COULEUR_BORD_CASE := Color(0.46, 0.34, 0.58)
const COULEUR_BORD_VIDE := Color(0.3, 0.23, 0.38)
const COULEUR_SELECTION := Color(1.0, 0.82, 0.3)

var boutons := {}
var grille_cases := GridContainer.new()
var style_normal := creer_style_case(COULEUR_CASE, COULEUR_BORD_CASE, 2)
var style_survol := creer_style_case(COULEUR_CASE_SURVOL, COULEUR_CUIVRE_CLAIR, 2)
var style_choisi := creer_style_case(COULEUR_CASE_SURVOL, COULEUR_SELECTION, 3)
var style_vide := creer_style_case(COULEUR_CASE, COULEUR_BORD_VIDE, 1)


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cadre := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COULEUR_FOND
	style.border_color = COULEUR_CUIVRE
	style.set_border_width_all(BORD_CADRE)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(MARGE_CADRE)
	cadre.add_theme_stylebox_override("panel", style)
	add_child(cadre)

	grille_cases.columns = COLONNES
	grille_cases.add_theme_constant_override("h_separation", ESPACE_CASES)
	grille_cases.add_theme_constant_override("v_separation", ESPACE_CASES)
	cadre.add_child(grille_cases)
	cadre.draw.connect(dessiner_rivets.bind(cadre))


# Un rivet dans chaque coin du cadre
func dessiner_rivets(cadre: Control):
	var recul := BORD_CADRE + 3.0
	for x in [recul, cadre.size.x - recul]:
		for y in [recul, cadre.size.y - recul]:
			cadre.draw_circle(
				Vector2(x, y), TAILLE_RIVET / 2.0, COULEUR_CUIVRE_CLAIR, true, -1.0, true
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


# À droite des fioles, posée sur la même ligne de base
func placer():
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = Hud.DECALAGE_COTES
	offset_right = Hud.DECALAGE_COTES
	offset_top = -Hud.MARGE_BAS
	offset_bottom = -Hud.MARGE_BAS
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
