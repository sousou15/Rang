extends RefCounted

const STYLE := preload("res://ui/exploration/style_fiche.gd")
const CERCLE := preload("res://ui/exploration/cercle_minicarte.gdshader")
const COULEURS := InfobulleSort.COULEURS
const NOMS_COULEURS := ["rouge", "bleue", "jaune", "verte", "mauve"]

var personnage: Personnage
var fenetre: Control
var onglets: Array[Button]
var pages: Array[Control] = []
var valeurs: Dictionary = {}
var lignes: Dictionary = {}


func initialiser(parent: Control, p: Personnage, fermer: Callable) -> Control:
	personnage = p
	fenetre = STYLE.fenetre(parent, 1050, 750)
	fenetre.name = "Caracteristiques"
	var theme_fiche := Theme.new()
	theme_fiche.set_stylebox("panel", "TooltipPanel", STYLE.style(Color("#241a2d"), STYLE.CUIVRE, 1, 5, 12))
	theme_fiche.set_color("font_color", "TooltipLabel", STYLE.TEXTE)
	theme_fiche.set_font_size("font_size", "TooltipLabel", 18)
	fenetre.theme = theme_fiche
	var colonne := STYLE.contenu_fenetre(fenetre)
	STYLE.entete(colonne, "Caractéristiques", fermer, "C")
	creer_entete(colonne)
	onglets = STYLE.onglets(colonne, ["Général", "Chromatique", "Tactique"], afficher_onglet)

	var scroll := STYLE.zone_defilante(colonne)
	var contenu := STYLE.emplacement(scroll, 12)
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(3):
		pages.append(STYLE.emplacement(contenu, 12))
	creer_general(pages[0])
	creer_chromatique(pages[1])
	creer_tactique(pages[2])
	afficher_onglet(0)
	actualiser()
	fenetre.hide()
	return fenetre


func creer_entete(parent: Node) -> void:
	var h := STYLE.ligne(parent, 18)
	var portrait := Control.new()
	portrait.custom_minimum_size = Vector2(118, 118)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(portrait)
	portrait.draw.connect(func():
		var c := Vector2(59, 59)
		portrait.draw_circle(c, 56, Color("#241825"), true, -1, true)
		portrait.draw_circle(c, 51, Color("#673e4c"), true, -1, true)
		portrait.draw_arc(c, 54, 0, TAU, 80, Color("#c38b65"), 4, true)
		portrait.draw_arc(c, 47, PI, TAU, 40, Color("#efae6b"), 3, true)
		for a in [0.0, PI / 2, PI, PI * 1.5]:
			var point := c + Vector2.from_angle(a) * 54
			portrait.draw_circle(point, 4, Color("#ffd5a1"), true, -1, true))
	var img := TextureRect.new()
	img.position = Vector2(10, 10)
	img.size = Vector2(98, 98)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var classe := ClassesJouables.charger(personnage.classe)
	img.texture = classe.portrait
	var mat := ShaderMaterial.new()
	mat.shader = CERCLE
	img.material = mat
	portrait.add_child(img)
	var gemme := Control.new()
	gemme.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_child(gemme)
	gemme.draw.connect(func():
		var p := PackedVector2Array([Vector2(59, 103), Vector2(68, 112), Vector2(59, 121), Vector2(50, 112)])
		gemme.draw_colored_polygon(p, Color("#d86c69"))
		gemme.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), STYLE.DORE, 2, true))
	var identite := STYLE.emplacement(h, 4)
	identite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identite.alignment = BoxContainer.ALIGNMENT_CENTER
	var nom := STYLE.texte(identite, personnage.nom, 31, STYLE.DORE)
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.clip_text = true
	STYLE.texte(identite, "%s  ·  Niveau %d" % [classe.nom, personnage.niveau], 20, STYLE.SECONDAIRE)
	creer_indicateur(h, "pv_max", "PV max", Embleme.Forme.COEUR, COULEURS[0],
		"Points de vie maximaux. À zéro PV, le personnage est vaincu.")
	creer_indicateur(h, "pa_max", "PA max", Embleme.Forme.ETOILE, COULEURS[1],
		"Points d’action disponibles pour lancer des sorts pendant un tour de combat.")
	creer_indicateur(h, "pm_max", "PM max", Embleme.Forme.BOTTE, COULEURS[3],
		"Points de mouvement disponibles pour se déplacer pendant un tour de combat.")


func creer_indicateur(parent: Node, cle: String, titre: String, forme: Embleme.Forme,
		couleur: Color, info: String) -> void:
	var p := STYLE.panneau(parent, Color("#33253ce8"))
	p.custom_minimum_size = Vector2(115, 108)
	p.tooltip_text = titre + "\n" + info
	var c := STYLE.emplacement(p, 3)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := STYLE.ligne(c)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	STYLE.embleme(h, forme, couleur, 32)
	var valeur := STYLE.texte(c, "—", 30, couleur)
	valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	STYLE.texte(c, titre, 15, STYLE.SECONDAIRE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valeurs[cle] = valeur
	lignes[cle] = p


func grille(parent: Node, titre: String) -> GridContainer:
	STYLE.texte(parent, titre, 20, STYLE.DORE)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 13)
	g.add_theme_constant_override("v_separation", 7)
	parent.add_child(g)
	return g


func stat(parent: Node, cle: String, titre: String, info: String,
		couleur := STYLE.DORE, forme := -1) -> void:
	var p := STYLE.panneau(parent, Color("#2c2236d9"))
	p.add_theme_stylebox_override("panel", STYLE.style(Color("#30263cd9"),
		couleur.darkened(0.65), 1, 6, 9))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size.y = 48
	p.tooltip_text = titre + "\n" + info
	var h := STYLE.ligne(p, 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if forme < 0:
		STYLE.cristal(h, couleur)
	else:
		STYLE.embleme(h, forme, couleur)
	var label := STYLE.texte(h, titre, 20, STYLE.TEXTE)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var valeur := STYLE.texte(h, "—", 22, couleur)
	valeurs[cle] = valeur
	lignes[cle] = p


func creer_general(parent: Node) -> void:
	var g := grille(parent, "Caractéristiques principales")
	stat(g, "vitalite", "Vitalité", "1 point de Vitalité ajoute 1 PV maximal.",
		COULEURS[0], Embleme.Forme.COEUR)
	stat(g, "concentration", "Concentration", "Détermine l’initiative : la Concentration la plus haute joue en premier.")
	stat(g, "portee", "Portée flexible", "Augmente la portée maximale des sorts à portée flexible, sans modifier les sorts à portée fixe.")
	stat(g, "intensite", "Intensité", "Augmente les dégâts de toutes les couleurs. S’ajoute à la puissance de la couleur du sort.", COULEURS[4])
	g = grille(parent, "Points supplémentaires")
	stat(g, "bonus_pa", "Bonus PA", "Points d’action supplémentaires ajoutés au maximum de base de la classe.",
		COULEURS[1], Embleme.Forme.ETOILE)
	stat(g, "bonus_pm", "Bonus PM", "Points de mouvement supplémentaires ajoutés au maximum de base de la classe.",
		COULEURS[3], Embleme.Forme.BOTTE)


func creer_chromatique(parent: Node) -> void:
	var g := grille(parent, "Puissances chromatiques")
	var cles := ["rouge", "bleu", "jaune", "vert", "mauve"]
	for i in range(5):
		stat(g, cles[i], "Puissance " + NOMS_COULEURS[i],
			"Augmente les dégâts de cette couleur, en complément de l’Intensité.", COULEURS[i])
	g = grille(parent, "Critiques")
	stat(g, "critique", "Critique", "Probabilité qu’une attaque inflige un coup critique.", COULEURS[2])
	stat(g, "amplification", "Amplification critique", "Pourcentage de dégâts supplémentaires lorsqu’une attaque devient critique.", COULEURS[4])


func creer_tactique(parent: Node) -> void:
	var g := grille(parent, "Contrôle du terrain")
	stat(g, "emprise", "Emprise", "Augmente le coût en PM d’un ennemi qui quitte une case au contact du personnage.",
		STYLE.DORE, Embleme.Forme.ANCRE)
	stat(g, "entrave", "Entrave", "Augmente les chances de réussir chaque retrait de PA ou de PM sur une cible.",
		FicheTactique.COULEUR_ENTRAVE, Embleme.Forme.ENTRAVE)
	stat(g, "tenacite", "Ténacité", "Diminue les chances qu’un ennemi réussisse à vous retirer des PA ou des PM.",
		STYLE.DORE, Embleme.Forme.TENACITE)
	g = grille(parent, "Densités")
	stat(g, "densite_generale", "Générale", "S’ajoute aux cinq densités chromatiques et réduit les dégâts reçus de toutes les couleurs.",
		COULEURS[4], Embleme.Forme.BOUCLIER)
	var cles := ["rouge", "bleu", "jaune", "vert", "mauve"]
	for i in range(5):
		stat(g, "densite_" + cles[i], NOMS_COULEURS[i].capitalize(),
			"Densité de couleur, hors densité générale. Réduit les dégâts de cette couleur reçus ; une densité négative les augmente.",
			COULEURS[i], Embleme.Forme.GOUTTE)


func afficher_onglet(index: int) -> void:
	for i in range(pages.size()):
		pages[i].visible = i == index
	onglets[index].set_pressed_no_signal(true)


func actualiser() -> void:
	for cle in valeurs:
		var valeur: Variant = personnage.caracteristiques.get(cle)
		match cle:
			"pv_max": valeur = personnage.pv_max
			"pa_max": valeur = personnage.pa_max
			"pm_max": valeur = personnage.pm_max
		if valeur == null:
			valeurs[cle].text = "—"
		else:
			valeurs[cle].text = str(valeur) + (" %" if cle in ["critique", "amplification"] else "")
