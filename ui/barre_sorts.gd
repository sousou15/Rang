class_name BarreSorts
extends HBoxContainer

signal sort_clique(sort: Sort)

const TAILLE_CASE := 64
const MARGE_BAS := 88
const TEINTE_SELECTION := Color(1.0, 0.85, 0.5)

var boutons := {}


func _ready():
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

	set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, MARGE_BAS
	)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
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
