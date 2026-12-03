class_name BarreSorts
extends HBoxContainer

signal sort_clique(sort: Sort)

const TAILLE_CASE := 64
const TEINTE_SELECTION := Color(1.0, 0.85, 0.5)

var boutons := {}


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)


func afficher_sorts(sorts: Array[Sort]):
	for enfant in get_children():
		remove_child(enfant)
		enfant.queue_free()
	boutons.clear()

	for i in sorts.size():
		var sort := sorts[i]
		var bouton := Button.new()
		bouton.custom_minimum_size = Vector2(TAILLE_CASE, TAILLE_CASE)
		bouton.focus_mode = Control.FOCUS_NONE
		bouton.text = sort.nom
		bouton.clip_text = true
		bouton.add_theme_font_size_override("font_size", 11)
		bouton.pressed.connect(func(): sort_clique.emit(sort))

		var touche := Label.new()
		touche.text = str(i + 1)
		touche.position = Vector2(4, 2)
		touche.add_theme_font_size_override("font_size", 12)
		bouton.add_child(touche)

		add_child(bouton)
		boutons[sort] = bouton

	placer()


# À droite de la fiole, centrée sur la hauteur du verre
func placer():
	var bas := Hud.HAUTEUR_VERRE - TAILLE_CASE / 2.0
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = Hud.DECALAGE_COTES
	offset_right = Hud.DECALAGE_COTES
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
			bouton.modulate = TEINTE_SELECTION
		else:
			bouton.modulate = Color.WHITE
