extends RefCounted

const STYLE := preload("res://ui/exploration/style_fiche.gd")
const CATALOGUE := preload("res://monde/catalogue_renommee.gd")
const CARTOUCHE := preload("res://ui/exploration/cartouche_renommee.gd")

signal choix_demande(categorie: String, choix: String)

var personnage: Personnage
var fenetre: Control
var onglets: Array[Button]
var pages: Array[Control] = []
var tuiles: Dictionary = {}
var apercu: Control
var nom_choix: Label
var etat_choix: Label
var equiper: Button
var categorie := "ornement"
var ornement_selectionne := CATALOGUE.ORNEMENT_INITIAL
var titre_selectionne := CATALOGUE.TITRE_INITIAL
var compte: Label


func initialiser(parent: Control, p: Personnage, fermer: Callable) -> Control:
	personnage = p
	ornement_selectionne = personnage.ornement
	titre_selectionne = personnage.titre
	fenetre = STYLE.fenetre(parent, 1000, 900)
	fenetre.name = "Renommee"
	var colonne := STYLE.contenu_fenetre(fenetre)
	STYLE.entete(colonne, "Renommée", fermer, "R")
	var haut := STYLE.panneau(colonne, Color("#261c32c9"))
	var h := STYLE.ligne(haut, 15)
	var zone := STYLE.emplacement(h, 2)
	zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	STYLE.texte(zone, "Aperçu au survol", 17, STYLE.SECONDAIRE).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	apercu = CARTOUCHE.new()
	apercu.custom_minimum_size = Vector2(445, 142)
	zone.add_child(apercu)
	var details := STYLE.emplacement(h, 8)
	details.custom_minimum_size.x = 280
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom_choix = STYLE.texte(details, "", 24, STYLE.DORE)
	nom_choix.clip_text = true
	nom_choix.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	etat_choix = STYLE.texte(details, "", 17, STYLE.SECONDAIRE)
	equiper = STYLE.bouton("Équiper")
	equiper.pressed.connect(demander_equipement)
	details.add_child(equiper)
	onglets = STYLE.onglets(colonne, ["Ornements", "Titres"], afficher_onglet)
	compte = STYLE.texte(colonne, "", 18, STYLE.SECONDAIRE)
	var scroll := STYLE.zone_defilante(colonne)
	var contenu := STYLE.emplacement(scroll, 10)
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in range(2):
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 10)
		contenu.add_child(g)
		pages.append(g)
	for id in CATALOGUE.ORNEMENTS:
		creer_tuile(pages[0], "ornement", id)
	for id in CATALOGUE.TITRES:
		creer_tuile(pages[1], "titre", id)
	afficher_onglet(0)
	fenetre.hide()
	return fenetre


func creer_tuile(parent: Node, type: String, id: String) -> void:
	var b := STYLE.bouton("")
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 146 if type == "ornement" else 86
	parent.add_child(b)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 9)
	b.add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var c := STYLE.emplacement(marge, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carte: Control
	if type == "ornement":
		carte = CARTOUCHE.new()
		carte.custom_minimum_size.y = 85
		carte.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.add_child(carte)
	var titre := STYLE.texte(c, CATALOGUE.ORNEMENTS[id] if type == "ornement" else CATALOGUE.TITRES[id], 19)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var etat := STYLE.texte(c, "", 15, STYLE.SECONDAIRE)
	etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cadenas := Control.new()
	cadenas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cadenas)
	cadenas.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cadenas.position = Vector2(b.size.x - 39, 8)
	b.resized.connect(func(): cadenas.position = Vector2(b.size.x - 39, 8))
	cadenas.draw.connect(func():
		var centre := Vector2(15, 15)
		cadenas.draw_circle(centre, 14, Color("#1a1722e8"), true, -1, true)
		cadenas.draw_arc(Vector2(15, 12), 5, PI, TAU, 20, Color("#aaa0b2"), 2, true)
		cadenas.draw_rect(Rect2(8, 12, 14, 11), Color("#aaa0b2"))
		cadenas.draw_circle(Vector2(15, 17), 2, Color("#28202e")))
	b.pressed.connect(selectionner.bind(type, id))
	tuiles[[type, id]] = {"bouton": b, "carte": carte, "titre": titre, "etat": etat, "cadenas": cadenas}


func selectionner(type: String, id: String) -> void:
	if type == "ornement" and CATALOGUE.ORNEMENTS.has(id):
		ornement_selectionne = id
	elif type == "titre" and CATALOGUE.TITRES.has(id):
		titre_selectionne = id
	else:
		return
	actualiser()


func afficher_onglet(index: int) -> void:
	categorie = "ornement" if index == 0 else "titre"
	for i in range(pages.size()):
		pages[i].visible = i == index
	onglets[index].set_pressed_no_signal(true)
	actualiser()


func est_debloque(type: String, id: String) -> bool:
	return id in (personnage.ornements_debloques if type == "ornement" else personnage.titres_debloques)


func demander_equipement() -> void:
	var id := ornement_selectionne if categorie == "ornement" else titre_selectionne
	if est_debloque(categorie, id) and not equiper.disabled:
		choix_demande.emit(categorie, id)


func actualiser() -> void:
	for cle in tuiles:
		var type: String = cle[0]
		var id: String = cle[1]
		var t: Dictionary = tuiles[cle]
		var libre := est_debloque(type, id)
		var equipe := id == (personnage.ornement if type == "ornement" else personnage.titre)
		var choisi := id == (ornement_selectionne if type == "ornement" else titre_selectionne)
		t["bouton"].add_theme_stylebox_override("normal", STYLE.style(
			Color("#423044") if choisi else Color("#211d29"),
			STYLE.DORE if choisi else (STYLE.CUIVRE if libre else Color("#514954")),
			2 if choisi else 1))
		t["titre"].add_theme_color_override("font_color",
			(STYLE.VERT if type == "titre" and id != "" else STYLE.TEXTE) if libre else Color("#8f8798"))
		t["etat"].text = "Équipé" if equipe else ("Disponible" if libre else "Verrouillé")
		t["etat"].add_theme_color_override("font_color", STYLE.VERT if equipe else STYLE.SECONDAIRE)
		t["cadenas"].visible = not libre
		t["bouton"].tooltip_text = "À débloquer par un futur succès" if not libre else ("Actuellement équipé" if equipe else "Cliquer pour prévisualiser")
		if t["carte"] != null:
			t["carte"].afficher(personnage.nom, id, personnage.titre, not libre)

	var selection := ornement_selectionne if categorie == "ornement" else titre_selectionne
	var libre := est_debloque(categorie, selection)
	var equipe := selection == (personnage.ornement if categorie == "ornement" else personnage.titre)
	# Aperçu indépendant : changer un ornement ne prévisualise que l'ornement,
	# changer un titre ne prévisualise que le titre. L'autre reste équipé.
	apercu.afficher(personnage.nom,
		ornement_selectionne if categorie == "ornement" else personnage.ornement,
		titre_selectionne if categorie == "titre" else personnage.titre, not libre)
	nom_choix.text = CATALOGUE.ORNEMENTS[selection] if categorie == "ornement" else CATALOGUE.TITRES[selection]
	etat_choix.text = "Actuellement équipé" if equipe else ("Disponible" if libre else "À débloquer par un futur succès")
	equiper.disabled = not libre or equipe
	equiper.text = "Équipé" if equipe else ("Équiper" if libre else "Verrouillé")
	var n := personnage.ornements_debloques.size() if categorie == "ornement" else personnage.titres_debloques.size()
	var total := CATALOGUE.ORNEMENTS.size() if categorie == "ornement" else CATALOGUE.TITRES.size()
	compte.text = "%d / %d débloqués" % [n, total]
