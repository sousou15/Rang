extends RefCounted
## Style commun aux fenêtres MMO, distinct de la présentation du combat.

const DORE := Color("#efd0a0")
const CUIVRE := Color("#98704e")
const TEXTE := Color("#f3e8ec")
const SECONDAIRE := Color("#bfaacb")
const VERT := Color("#95ce8a")

static func style(fond: Color, bord: Color, epaisseur := 1, rayon := 8, marge := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(epaisseur)
	s.set_corner_radius_all(rayon)
	s.set_content_margin_all(marge)
	return s


static func texte(parent: Node, contenu: String, taille := 19, couleur := TEXTE) -> Label:
	var l := Label.new()
	l.text = contenu
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func bouton(contenu: String) -> Button:
	var b := Button.new()
	b.text = contenu
	b.custom_minimum_size.y = 42
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", TEXTE)
	b.add_theme_color_override("font_pressed_color", DORE)
	b.add_theme_color_override("font_hover_color", DORE)
	b.add_theme_color_override("font_disabled_color", SECONDAIRE.darkened(0.35))
	b.add_theme_stylebox_override("normal", style(Color("#282032"), CUIVRE.darkened(0.3)))
	b.add_theme_stylebox_override("hover", style(Color("#48334e"), DORE))
	b.add_theme_stylebox_override("pressed", style(Color("#543a50"), DORE, 2))
	b.add_theme_stylebox_override("disabled", style(Color("#211d29"), Color("#514954")))
	return b


static func panneau(parent: Node, couleur := Color("#231b2ce8")) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(couleur, CUIVRE.darkened(0.32)))
	parent.add_child(p)
	return p


static func emplacement(parent: Node, espacement := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", espacement)
	parent.add_child(c)
	return c


static func ligne(parent: Node, espacement := 10) -> HBoxContainer:
	var c := HBoxContainer.new()
	c.add_theme_constant_override("separation", espacement)
	parent.add_child(c)
	return c


static func embleme(parent: Node, forme: Embleme.Forme, couleur: Color, taille := 30.0) -> Control:
	var support := Control.new()
	support.custom_minimum_size = Vector2(taille, taille)
	support.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(support)
	var e := Embleme.new(forme)
	e.teinte = couleur
	e.position = Vector2.ONE * taille / 2.0
	e.scale = Vector2.ONE * taille / 480.0
	support.add_child(e)
	return support


static func cristal(parent: Node, couleur: Color, taille := 29.0) -> void:
	var support := Control.new()
	support.custom_minimum_size = Vector2.ONE * taille
	support.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(support)
	support.draw.connect(func():
		var c := Vector2.ONE * taille / 2
		var p := PackedVector2Array([c + Vector2(0, -taille * 0.43),
			c + Vector2(taille * 0.32, -taille * 0.12),
			c + Vector2(0, taille * 0.43), c + Vector2(-taille * 0.32, -taille * 0.12)])
		support.draw_colored_polygon(p, couleur.darkened(0.25))
		support.draw_colored_polygon(PackedVector2Array([p[0], p[3], c, p[2]]), couleur.lightened(0.28))
		support.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), couleur.lightened(0.5), 1.2, true))


static func fond_degrade(parent: Control) -> void:
	var fond := TextureRect.new()
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fond.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#42304b"), Color("#201929"), Color("#191b2a")])
	gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(1.0, 1.0)
	fond.texture = tex
	parent.add_child(fond)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fond.offset_left = 2
	fond.offset_top = 2
	fond.offset_right = -2
	fond.offset_bottom = -2
	var rune := Control.new()
	rune.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rune)
	rune.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rune.resized.connect(rune.queue_redraw)
	rune.draw.connect(func():
		var c := rune.size * Vector2(0.73, 0.55)
		var r := minf(rune.size.x, rune.size.y) * 0.38
		var couleur := Color(0.83, 0.78, 0.87, 0.105)
		for fraction in [0.72, 0.83, 1.0]:
			rune.draw_arc(c, r * fraction, 0, TAU, 96, couleur, 2.0, true)
		for i in range(6):
			var a := i * TAU / 6.0
			var b := a + TAU / 6.0
			rune.draw_line(c + Vector2.from_angle(a) * r,
				c + Vector2.from_angle(b) * r, couleur, 2.0, true)
			rune.draw_line(c + Vector2.from_angle(a) * r * 0.35,
				c + Vector2.from_angle(a) * r * 0.83, couleur, 2.0, true)
			rune.draw_circle(c + Vector2.from_angle(a) * r * 0.92, 4, couleur)
		var diamant := PackedVector2Array([c + Vector2(0, -r * 0.65),
			c + Vector2(r * 0.34, 0), c + Vector2(0, r * 0.65),
			c + Vector2(-r * 0.34, 0), c + Vector2(0, -r * 0.65)])
		rune.draw_polyline(diamant, couleur, 3.0, true))


static func fenetre(parent: Control, largeur: float, hauteur: float) -> Control:
	var voile := ColorRect.new()
	voile.color = Color("#120f19b8")
	voile.mouse_filter = Control.MOUSE_FILTER_STOP
	voile.z_index = 80
	parent.add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := Panel.new()
	cadre.clip_contents = true
	cadre.add_theme_stylebox_override("panel", style(Color("#1b1721"), CUIVRE, 2, 10, 0))
	voile.add_child(cadre)
	# Sur les petits écrans, conserver les marges et permettre le défilement.
	var redimensionner := func():
		cadre.size = Vector2(minf(largeur, voile.size.x - 56), minf(hauteur, voile.size.y - 56))
		cadre.position = (voile.size - cadre.size) * 0.5
	voile.resized.connect(redimensionner)
	redimensionner.call()
	fond_degrade(cadre)
	return voile


static func contenu_fenetre(voile: Control) -> VBoxContainer:
	var cadre: Control = voile.get_child(0)
	var marge := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 26)
	cadre.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return emplacement(marge, 13)


static func entete(parent: Node, titre: String, fermer: Callable, touche: String) -> void:
	var h := ligne(parent)
	var l := texte(h, titre, 32, DORE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := bouton("×")
	b.custom_minimum_size.x = 48
	b.tooltip_text = "Fermer (%s / Échap)" % touche
	h.add_child(b)
	b.pressed.connect(fermer)


static func onglets(parent: Node, noms: Array, action: Callable) -> Array[Button]:
	var h := ligne(parent, 8)
	var groupe := ButtonGroup.new()
	var resultat: Array[Button] = []
	for i in range(noms.size()):
		var b := bouton(noms[i])
		b.toggle_mode = true
		b.button_group = groupe
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
		b.pressed.connect(action.bind(i))
		resultat.append(b)
	resultat[0].button_pressed = true
	return resultat


static func zone_defilante(parent: Node) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(s)
	return s
