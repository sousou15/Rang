extends Control
## Interface locale d'exploration. Les contrôles de combat ne sont pas
## instanciés ici : ni timeline, ni bouton de fin de tour.

const CARTOGRAPHIE := preload("res://ui/exploration/cartographie.gd")
const VUE_CARTE := preload("res://ui/exploration/vue_carte.gd")
const MINI_CARTE := preload("res://ui/exploration/mini_carte.gd")
const FICHE_PERSONNAGE := preload("res://ui/exploration/fiche_personnage.gd")
const MENU_RENOMMEE := preload("res://ui/exploration/menu_renommee.gd")
const FICHE_GROUPE := preload("res://ui/exploration/fiche_groupe.gd")
const CARTOUCHE := preload("res://ui/exploration/cartouche_renommee.gd")
const FOND := Color("#201729")
const CUIVRE := Color("#98744e")
const DORE := Color("#f0d4a3")
const TEXTE := Color("#eee5f5")

signal choix_renommee_demande(categorie: String, choix: String)

var cadre: CadreHud
var fioles: Hud
var barre_sorts: BarreSorts
var cartographie: Node
var mini_carte: Control
var carte_monde: Control
var fenetre_carte: Control
var titre_zone: Label
var menu_entrees: VBoxContainer
var bouton_menu: Button
var bouton_carte: Button
var bouton_fiche: Button
var bouton_renommee: Button
var fenetre_fiche: Control
var fenetre_renommee: Control
var fiche_personnage: RefCounted
var menu_renommee: RefCounted
var cartouche: Control
var fiche_groupe: PanelContainer
var dernier_survol := -1
var derniere_renommee: Array = []


func initialiser(personnage: Personnage, cartes: Dictionary) -> void:
	name = "HudExploration"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	creer_barre(personnage)
	cartographie = CARTOGRAPHIE.new()
	add_child(cartographie)
	cartographie.initialiser(cartes, personnage.carte)
	creer_minicarte()
	creer_menu()
	creer_fenetre_carte()
	fiche_personnage = FICHE_PERSONNAGE.new()
	fenetre_fiche = fiche_personnage.initialiser(self, personnage, basculer_fiche)
	menu_renommee = MENU_RENOMMEE.new()
	fenetre_renommee = menu_renommee.initialiser(self, personnage, basculer_renommee)
	menu_renommee.choix_demande.connect(func(categorie: String, choix: String):
		choix_renommee_demande.emit(categorie, choix))
	cartouche = CARTOUCHE.new()
	cartouche.name = "NomSurvol"
	cartouche.size = Vector2(300, 100)
	cartouche.z_index = 45
	add_child(cartouche)
	cartouche.hide()
	fiche_groupe = FICHE_GROUPE.new()
	add_child(fiche_groupe)


func creer_barre(personnage: Personnage) -> void:
	cadre = CadreHud.new()
	fioles = Hud.new()
	barre_sorts = BarreSorts.new()
	add_child(cadre)
	add_child(fioles)
	add_child(barre_sorts)
	var definition := ClassesJouables.charger(personnage.classe)
	barre_sorts.afficher_sorts(definition.sorts)
	for sort: Sort in barre_sorts.boutons:
		var bouton: Button = barre_sorts.boutons[sort]
		# La barre est consultable mais ne lance aucune action de combat.
		bouton.tooltip_text = "%s — utilisable en combat" % sort.nom
		bouton.mouse_default_cursor_shape = Control.CURSOR_ARROW
		bouton.disabled = true
	fioles.fiole_vie.afficher(personnage.pv, personnage.pv_max)
	fioles.fiole_pa.afficher(personnage.pa, personnage.pa_max)
	fioles.fiole_pm.afficher(personnage.pm, personnage.pm_max)
	cadre.ranger([fioles, barre_sorts])
	# Ne jamais transformer un clic dans le HUD en ordre de marche.
	cadre.mouse_filter = Control.MOUSE_FILTER_STOP


func creer_minicarte() -> void:
	mini_carte = MINI_CARTE.new()
	add_child(mini_carte)
	mini_carte.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mini_carte.offset_left = -256
	mini_carte.offset_right = -24
	mini_carte.offset_top = 18
	mini_carte.offset_bottom = 294
	mini_carte.initialiser(cartographie)
	mini_carte.carte_demandee.connect(basculer_carte)


func creer_menu() -> void:
	var colonne := VBoxContainer.new()
	colonne.name = "MenuDeroulant"
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.alignment = BoxContainer.ALIGNMENT_END
	colonne.add_theme_constant_override("separation", 6)
	add_child(colonne)
	colonne.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	colonne.grow_vertical = Control.GROW_DIRECTION_BEGIN
	colonne.offset_left = -254
	colonne.offset_right = -24
	colonne.offset_top = -76
	colonne.offset_bottom = -18
	menu_entrees = VBoxContainer.new()
	menu_entrees.add_theme_constant_override("separation", 4)
	menu_entrees.mouse_filter = Control.MOUSE_FILTER_IGNORE
	colonne.add_child(menu_entrees)
	bouton_carte = ajouter_entree_menu("Carte  ·  M", basculer_carte)
	bouton_carte.tooltip_text = "Carte du monde (M)"
	bouton_carte.icon = creer_icone(
		'<path d="M3 5l6-2 6 2 6-2v16l-6 2-6-2-6 2zM9 3v16m6-14v16"/>'
	)
	bouton_fiche = ajouter_entree_menu("Caractéristiques  ·  C", basculer_fiche)
	bouton_fiche.icon = creer_icone('<path d="M5 3h14v18H5zM8 8h8M8 12h8M8 16h5"/>')
	bouton_renommee = ajouter_entree_menu("Renommée  ·  R", basculer_renommee)
	bouton_renommee.icon = creer_icone('<path d="M12 2l3 5 6 1-4 5 1 6-6-3-6 3 1-6-4-5 6-1z"/>')
	bouton_menu = creer_bouton("Menu  ▴")
	bouton_menu.tooltip_text = "Afficher ou masquer les menus"
	bouton_menu.icon = creer_icone(
		'<path d="M4 6h16M4 12h16M4 18h16"/>'
	)
	colonne.add_child(bouton_menu)
	bouton_menu.pressed.connect(basculer_menu)
	menu_entrees.hide()


func ajouter_entree_menu(texte: String, action: Callable) -> Button:
	var bouton := creer_bouton(texte)
	menu_entrees.add_child(bouton)
	bouton.pressed.connect(action)
	return bouton


func basculer_menu() -> void:
	menu_entrees.visible = not menu_entrees.visible
	bouton_menu.text = "Menu  ▾" if menu_entrees.visible else "Menu  ▴"


func creer_icone(traits: String) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" ' \
		+ 'viewBox="0 0 24 24" fill="none" stroke="#d7bb91" ' \
		+ 'stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">' \
		+ traits + '</svg>'
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)


func creer_bouton(texte: String) -> Button:
	var bouton := Button.new()
	bouton.text = texte
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.custom_minimum_size.y = 42
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.add_theme_font_size_override("font_size", 18)
	bouton.add_theme_color_override("font_color", TEXTE)
	bouton.add_theme_color_override("font_hover_color", DORE)
	bouton.add_theme_stylebox_override("normal", style_panneau(FOND, CUIVRE, 1, 8))
	bouton.add_theme_stylebox_override("hover", style_panneau(Color("#3a2945"), DORE, 1, 8))
	bouton.add_theme_stylebox_override("pressed", style_panneau(Color("#49334d"), DORE, 2, 8))
	return bouton


func style_panneau(fond: Color, bord: Color, epaisseur: int, rayon: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.border_color = bord
	style.set_border_width_all(epaisseur)
	style.set_corner_radius_all(rayon)
	style.set_content_margin_all(12)
	return style


func creer_fenetre_carte() -> void:
	fenetre_carte = ColorRect.new()
	fenetre_carte.name = "CarteDuMonde"
	fenetre_carte.color = Color("#120f19b8")
	fenetre_carte.mouse_filter = Control.MOUSE_FILTER_STOP
	fenetre_carte.z_index = 80
	add_child(fenetre_carte)
	fenetre_carte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panneau := PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", style_panneau(FOND, CUIVRE, 2, 11))
	fenetre_carte.add_child(panneau)
	panneau.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panneau.offset_left = 100
	panneau.offset_right = -100
	panneau.offset_top = 72
	panneau.offset_bottom = -86
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 12)
	panneau.add_child(colonne)
	var entete := HBoxContainer.new()
	entete.add_theme_constant_override("separation", 8)
	colonne.add_child(entete)
	var gauche := VBoxContainer.new()
	gauche.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entete.add_child(gauche)
	var titre := Label.new()
	titre.text = "Carte du monde"
	titre.add_theme_font_size_override("font_size", 28)
	titre.add_theme_color_override("font_color", DORE)
	gauche.add_child(titre)
	titre_zone = Label.new()
	titre_zone.add_theme_color_override("font_color", Color("#b5a2c6"))
	titre_zone.add_theme_font_size_override("font_size", 17)
	gauche.add_child(titre_zone)
	var moins := creer_bouton("−")
	moins.tooltip_text = "Dézoomer"
	var plus := creer_bouton("+")
	plus.tooltip_text = "Zoomer"
	var ensemble := creer_bouton("Vue d’ensemble")
	var position := creer_bouton("Ma position")
	var fermer := creer_bouton("✕")
	fermer.tooltip_text = "Fermer (M / Échap)"
	for bouton: Button in [moins, plus, ensemble, position, fermer]:
		entete.add_child(bouton)

	carte_monde = VUE_CARTE.new()
	carte_monde.size_flags_vertical = Control.SIZE_EXPAND_FILL
	carte_monde.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	carte_monde.custom_minimum_size = Vector2(200, 150)
	colonne.add_child(carte_monde)
	carte_monde.initialiser(cartographie, false)
	moins.pressed.connect(func(): carte_monde.modifier_zoom(1.0 / 1.2))
	plus.pressed.connect(func(): carte_monde.modifier_zoom(1.2))
	ensemble.pressed.connect(func(): carte_monde.ajuster())
	position.pressed.connect(func(): carte_monde.recentrer())
	fermer.pressed.connect(basculer_carte)
	var aide := Label.new()
	aide.text = "Glisser pour déplacer  ·  Molette pour zoomer  ·  M ou Échap pour fermer"
	aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aide.add_theme_color_override("font_color", Color("#b5a2c6"))
	aide.add_theme_font_size_override("font_size", 15)
	colonne.add_child(aide)
	fenetre_carte.hide()


func fermer_fenetres() -> void:
	fenetre_carte.hide()
	carte_monde.glisse = false
	fenetre_fiche.hide()
	fenetre_renommee.hide()


func fenetre_ouverte() -> bool:
	return fenetre_carte.visible or fenetre_fiche.visible or fenetre_renommee.visible


func basculer_fenetre(fenetre: Control) -> void:
	var ouvrir := not fenetre.visible
	fermer_fenetres()
	if ouvrir:
		fenetre.show()
		menu_entrees.hide()
		bouton_menu.text = "Menu  ▴"
		masquer_survol()


func basculer_carte() -> void:
	basculer_fenetre(fenetre_carte)
	if fenetre_carte.visible:
		carte_monde.ajuster.call_deferred()


func basculer_fiche() -> void:
	fiche_personnage.actualiser()
	basculer_fenetre(fenetre_fiche)


func basculer_renommee() -> void:
	menu_renommee.actualiser()
	basculer_fenetre(fenetre_renommee)


func actualiser_renommee() -> void:
	menu_renommee.actualiser()


func masquer_survol() -> void:
	if cartouche != null:
		cartouche.hide()
	if fiche_groupe != null:
		fiche_groupe.hide()
	dernier_survol = -1


func afficher_survol_groupe(groupe: Dictionary, tete: Vector2) -> void:
	cartouche.hide()
	dernier_survol = -1
	fiche_groupe.afficher(groupe, tete)


func afficher_survol(personnage: Personnage, tete: Vector2) -> void:
	if fiche_groupe != null:
		fiche_groupe.hide()
	if personnage.id != dernier_survol or derniere_renommee != [personnage.ornement, personnage.titre, personnage.nom]:
		cartouche.afficher(personnage.nom, personnage.ornement, personnage.titre)
		dernier_survol = personnage.id
		derniere_renommee = [personnage.ornement, personnage.titre, personnage.nom]
	var ecran := get_viewport_rect().size
	cartouche.position = Vector2(
		clampf(tete.x - cartouche.size.x * 0.5, 0, maxf(0, ecran.x - cartouche.size.x)),
		clampf(tete.y - cartouche.size.y - 4, 0, maxf(0, ecran.y - cartouche.size.y)))
	cartouche.show()


func situer(carte: CarteMonde, position: Vector3) -> void:
	mini_carte.situer(carte, position)
	carte_monde.situer(carte.coordonnees, position)
	var zone := "%s (%d, %d)" % [
		carte.zone, carte.coordonnees.x, carte.coordonnees.y]
	if titre_zone.text != zone:
		titre_zone.text = zone


func _input(event: InputEvent) -> void:
	if fenetre_carte == null or fenetre_fiche == null or not event is InputEventKey \
			or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_M: basculer_carte()
		KEY_C: basculer_fiche()
		KEY_R: basculer_renommee()
		KEY_ESCAPE:
			if not fenetre_ouverte():
				return
			fermer_fenetres()
		_: return
	get_viewport().set_input_as_handled()
