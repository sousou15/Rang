class_name Fiole
extends Control

const TEXTURE := preload("res://ui/fiole_vide.png")
const SHADER := preload("res://ui/liquide.gdshader")
# Zone utile de l'image (sans les marges transparentes)
const REGION := Rect2(350, 20, 820, 931)
const ECHELLE := 0.15
# Taille affichée à l'écran
const LARGEUR := 820 * ECHELLE
const HAUTEUR := 931 * ECHELLE
const DUREE_ANIMATION := 0.5
# Centre du verre dans l'image recadrée, et taille du chiffre
const CENTRE_TEXTE := Vector2(403, 565)
const TAILLE_TEXTE := 24

var materiau := ShaderMaterial.new()
var niveau := 1.0
var tween: Tween
var label_pv := Label.new()


func _ready():
	size = REGION.size * ECHELLE
	custom_minimum_size = size
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.02
	var texture_bruit := NoiseTexture2D.new()
	texture_bruit.noise = bruit
	texture_bruit.seamless = true
	texture_bruit.width = 256
	texture_bruit.height = 256
	materiau.shader = SHADER
	materiau.set_shader_parameter("bruit", texture_bruit)
	materiau.set_shader_parameter("niveau", niveau)

	# Calque du dessous : le liquide
	var liquide := ColorRect.new()
	liquide.size = size
	liquide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	liquide.material = materiau
	add_child(liquide)

	# Calque du milieu : la fiole vide (verre transparent)
	var atlas := AtlasTexture.new()
	atlas.atlas = TEXTURE
	atlas.region = REGION
	var cadre := TextureRect.new()
	cadre.texture = atlas
	cadre.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cadre.stretch_mode = TextureRect.STRETCH_SCALE
	cadre.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.size = size
	add_child(cadre)

	# Calque du dessus : les PV en chiffre blanc gras
	var police := FontVariation.new()
	police.base_font = ThemeDB.fallback_font
	police.variation_embolden = 0.8
	label_pv.add_theme_font_override("font", police)
	label_pv.add_theme_font_size_override("font_size", TAILLE_TEXTE)
	label_pv.add_theme_color_override("font_color", Color.WHITE)
	label_pv.add_theme_color_override(
		"font_outline_color", Color(0.15, 0.0, 0.2, 0.9)
	)
	label_pv.add_theme_constant_override("outline_size", 5)
	label_pv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label_pv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label_pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_pv.size = Vector2(120, 50)
	label_pv.position = CENTRE_TEXTE * ECHELLE - label_pv.size / 2.0
	add_child(label_pv)


func afficher(pv: int, pv_max: int):
	label_pv.text = str(pv)
	var cible := clampf(float(pv) / maxf(float(pv_max), 1.0), 0.0, 1.0)
	if tween != null and tween.is_valid():
		tween.kill()
	tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.tween_method(appliquer_niveau, niveau, cible, DUREE_ANIMATION)


func appliquer_niveau(valeur: float):
	niveau = valeur
	materiau.set_shader_parameter("niveau", valeur)
