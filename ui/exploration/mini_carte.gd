extends Control

signal carte_demandee

const VUE := preload("res://ui/exploration/vue_carte.gd")
const CERCLE := preload("res://ui/exploration/cercle_minicarte.gdshader")
const DIAMETRE := 216.0
const CUIVRE := Color("#a87d54")
const DORE := Color("#e8bf83")

var vue: Control
var etiquette: Label
var zone_actuelle := ""


func initialiser(cartographie: Node) -> void:
	custom_minimum_size = Vector2(DIAMETRE + 16, DIAMETRE + 60)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Ouvrir la carte du monde (M)"
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(DIAMETRE), int(DIAMETRE))
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	vue = VUE.new()
	vue.size = Vector2.ONE * DIAMETRE
	viewport.add_child(vue)
	vue.initialiser(cartographie, true)
	vue.zoom = DIAMETRE * 0.9
	var texture := TextureRect.new()
	texture.texture = viewport.get_texture()
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.stretch_mode = TextureRect.STRETCH_SCALE
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture.position = Vector2(8, 8)
	texture.size = Vector2.ONE * DIAMETRE
	var shader := ShaderMaterial.new()
	shader.shader = CERCLE
	texture.material = shader
	add_child(texture)
	# Le cadre est dessiné au-dessus de la texture (sans masque sur le
	# cuivre) dans un Control indépendant.
	var cadre := Control.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.size = size
	add_child(cadre)
	cadre.draw.connect(_dessiner_cadre.bind(cadre))

	etiquette = Label.new()
	etiquette.position = Vector2(0, DIAMETRE + 15)
	etiquette.size = Vector2(DIAMETRE + 16, 43)
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiquette.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiquette.add_theme_font_size_override("font_size", 17)
	etiquette.add_theme_color_override("font_color", Color("#f0e2c8"))
	etiquette.add_theme_color_override("font_outline_color", Color("#1c1620"))
	etiquette.add_theme_constant_override("outline_size", 5)
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(etiquette)


func situer(carte: CarteMonde, position: Vector3) -> void:
	vue.situer(carte.coordonnees, position)
	var texte := "%s  ·  %d, %d" % [carte.zone, carte.coordonnees.x, carte.coordonnees.y]
	if texte != zone_actuelle:
		etiquette.text = texte
		zone_actuelle = texte


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed 			and event.button_index == MOUSE_BUTTON_LEFT:
		carte_demandee.emit()
		accept_event()


func _dessiner_cadre(cadre: Control) -> void:
	var centre := Vector2.ONE * (DIAMETRE * 0.5 + 8.0)
	var rayon := DIAMETRE * 0.5
	cadre.draw_arc(centre + Vector2(0, 3), rayon + 4, 0, TAU, 96,
		Color("#130e19b8"), 7, true)
	cadre.draw_arc(centre, rayon + 1, 0, TAU, 128, Color("#33252b"), 7, true)
	cadre.draw_arc(centre, rayon + 1, 0, TAU, 128, CUIVRE, 3, true)
	cadre.draw_arc(centre, rayon - 3, 0, TAU, 128, Color("#e9c18c"), 1.2, true)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var direction := Vector2(cos(angle), sin(angle))
		var p := centre + direction * (rayon + 1.0)
		cadre.draw_circle(p, 2.4, DORE, true, -1.0, true)
		cadre.draw_circle(p, 1.0, Color("#6a4837"), true, -1.0, true)
	# Repère nord identique à la projection cartographique.
	var nord := centre - Vector2(0, rayon - 13)
	cadre.draw_circle(nord, 9.0, Color("#251a22de"), true, -1.0, true)
	cadre.draw_string(ThemeDB.fallback_font, nord + Vector2(-4, 5),
		"N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DORE)
