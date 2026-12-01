class_name BoutonFinTour
extends Control

signal fin_demandee

const LARGEUR := 190
const HAUTEUR := 48
const MARGE := 16
const SEUIL_ALERTE := 15.0
const COULEUR_NORMALE := Color(0.72, 0.85, 0.45)
const COULEUR_ALERTE := Color(0.62, 0.42, 0.85)
const COULEUR_FOND := Color(0.15, 0.15, 0.18)

var jauge: ProgressBar
var bouton: Button
var style_jauge: StyleBoxFlat


func _ready():
	custom_minimum_size = Vector2(LARGEUR, HAUTEUR)

	jauge = ProgressBar.new()
	jauge.show_percentage = false
	jauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style_fond := StyleBoxFlat.new()
	style_fond.bg_color = COULEUR_FOND
	style_fond.set_corner_radius_all(6)
	style_jauge = StyleBoxFlat.new()
	style_jauge.bg_color = COULEUR_NORMALE
	style_jauge.set_corner_radius_all(6)
	jauge.add_theme_stylebox_override("background", style_fond)
	jauge.add_theme_stylebox_override("fill", style_jauge)
	add_child(jauge)

	bouton = Button.new()
	bouton.flat = true
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bouton.add_theme_color_override("font_color", Color.WHITE)
	bouton.add_theme_color_override("font_outline_color", Color.BLACK)
	bouton.add_theme_constant_override("outline_size", 4)
	bouton.pressed.connect(func(): fin_demandee.emit())
	add_child(bouton)

	set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, MARGE
	)


func mettre_a_jour(restant: float, total: float, actif: bool):
	jauge.max_value = total
	jauge.value = restant
	if restant <= SEUIL_ALERTE:
		style_jauge.bg_color = COULEUR_ALERTE
	else:
		style_jauge.bg_color = COULEUR_NORMALE
	bouton.disabled = not actif
	if actif:
		bouton.text = "Fin de tour · %d" % ceili(restant)
	else:
		bouton.text = "Tour adverse"
