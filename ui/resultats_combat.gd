class_name ResultatsCombat
extends CanvasLayer

signal terminer_demande

const CUIVRE := Color("#a77b4f")
const OR := Color("#edd29b")
const TEXTE := Color("#e8e0ee")
const TEXTE_DOUX := Color("#b9a7c7")
const ALLIE := Color("#91b9e8")
const ENNEMI := Color("#e1a0a7")
const VIVANT := Color("#a9d399")

var panneau: PanelContainer
var ferme := false


func _ready() -> void:
	layer = 50


func afficher(
	etat: EtatCombat,
	joueur: Entite,
	definitions: Dictionary,
	portraits: Dictionary,
	nom_carte: String,
	duree: float,
	recompenses: RecompensesCombat
) -> void:
	if is_instance_valid(panneau):
		return

	# Voile modal : les clics ne traversent pas vers la carte.
	var voile := ColorRect.new()
	voile.color = Color(0.05, 0.035, 0.075, 0.78)
	add_child(voile)
	voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	voile.mouse_filter = Control.MOUSE_FILTER_STOP

	var centre := CenterContainer.new()
	voile.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE

	panneau = PanelContainer.new()
	panneau.add_theme_stylebox_override("panel", style_panneau(Color("#211b29"), CUIVRE, 3, 10, 18))
	centre.add_child(panneau)
	ajuster_taille()
	get_viewport().size_changed.connect(ajuster_taille)

	var contenu := VBoxContainer.new()
	contenu.add_theme_constant_override("separation", 12)
	panneau.add_child(contenu)

	var victoire := recompenses.equipe_gagnante == joueur.equipe
	var nul := recompenses.equipe_gagnante < 0
	var titre := "MATCH NUL" if nul else ("VICTOIRE" if victoire else "DÉFAITE")
	var entete := libelle(titre, 32, OR if victoire else (TEXTE if nul else ENNEMI))
	entete.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	contenu.add_child(entete)

	var resume := libelle(
		"%s  •  %s  •  %d tour(s)" % [nom_carte, formater_duree(duree), etat.numero_tour],
		16, TEXTE_DOUX
	)
	resume.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contenu.add_child(resume)
	contenu.add_child(HSeparator.new())

	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 16)
	colonnes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contenu.add_child(colonnes)

	var bilan := creer_colonne(colonnes, "Bilan du combat", 1.25)
	var recolte := creer_colonne(colonnes, "Ta récolte", 1.0)

	if nul:
		ajouter_equipe(bilan, "ÉQUIPE A", 0, ALLIE, etat, joueur, definitions, portraits)
		ajouter_equipe(bilan, "ÉQUIPE B", 1, ENNEMI, etat, joueur, definitions, portraits)
	else:
		var gagnante := recompenses.equipe_gagnante
		ajouter_equipe(bilan, "VAINQUEURS", gagnante, ALLIE if gagnante == joueur.equipe else ENNEMI, etat, joueur, definitions, portraits)
		var perdante := 1 - gagnante
		ajouter_equipe(bilan, "VAINCUS", perdante, ALLIE if perdante == joueur.equipe else ENNEMI, etat, joueur, definitions, portraits)

	ajouter_recompenses(recolte, recompenses, victoire)

	contenu.add_child(HSeparator.new())
	var bouton := Button.new()
	bouton.text = "Terminer"
	bouton.custom_minimum_size = Vector2(180, 44)
	bouton.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bouton.add_theme_font_size_override("font_size", 18)
	bouton.add_theme_color_override("font_color", OR)
	bouton.add_theme_color_override("font_hover_color", Color.WHITE)
	bouton.add_theme_stylebox_override("normal", style_panneau(Color("#654832"), CUIVRE, 2, 6, 8))
	bouton.add_theme_stylebox_override("hover", style_panneau(Color("#815c3d"), OR, 2, 6, 8))
	bouton.add_theme_stylebox_override("pressed", style_panneau(Color("#473224"), CUIVRE, 2, 6, 8))
	contenu.add_child(bouton)
	bouton.pressed.connect(func():
		if ferme:
			return
		ferme = true
		bouton.disabled = true
		terminer_demande.emit()
	)


func ajuster_taille() -> void:
	if not is_instance_valid(panneau):
		return
	var ecran := get_viewport().get_visible_rect().size
	panneau.custom_minimum_size = Vector2(
		minf(940.0, maxf(0.0, ecran.x - 48.0)),
		minf(620.0, maxf(0.0, ecran.y - 48.0))
	)


func creer_colonne(parent: HBoxContainer, titre: String, poids: float) -> VBoxContainer:
	var colonne := VBoxContainer.new()
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colonne.size_flags_stretch_ratio = poids
	colonne.add_theme_constant_override("separation", 8)
	parent.add_child(colonne)
	colonne.add_child(libelle(titre, 20, OR))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	colonne.add_child(scroll)

	var liste := VBoxContainer.new()
	liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	liste.add_theme_constant_override("separation", 7)
	scroll.add_child(liste)
	return liste


func ajouter_equipe(
	parent: VBoxContainer,
	titre: String,
	equipe: int,
	couleur: Color,
	etat: EtatCombat,
	joueur: Entite,
	definitions: Dictionary,
	portraits: Dictionary
) -> void:
	var bandeau := PanelContainer.new()
	bandeau.add_theme_stylebox_override("panel", style_panneau(couleur.darkened(0.77), couleur.darkened(0.45), 1, 4, 8))
	parent.add_child(bandeau)
	bandeau.add_child(libelle(titre, 15, couleur))

	for entite in etat.participants:
		if entite.equipe != equipe:
			continue
		var definition := definitions.get(entite) as DefinitionCombattant
		var niveau := "—"
		if definition is DefinitionMonstre:
			niveau = str((definition as DefinitionMonstre).niveau)
		var image := portraits.get(entite) as Texture2D
		ajouter_combattant(parent, entite, niveau, image, entite == joueur)


func ajouter_combattant(parent: VBoxContainer, entite: Entite, niveau: String, image: Texture2D, local: bool) -> void:
	var ligne := PanelContainer.new()
	ligne.add_theme_stylebox_override("panel", style_panneau(Color("#302637"), Color("#524253"), 1, 4, 6))
	parent.add_child(ligne)

	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", 8)
	ligne.add_child(rangee)
	rangee.add_child(creer_icone(image, entite.nom.left(1), 44))

	var infos := VBoxContainer.new()
	infos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	infos.add_theme_constant_override("separation", 3)
	rangee.add_child(infos)
	var nom := entite.nom if not entite.nom.is_empty() else "Combattant"
	var nom_label := libelle(nom + (" (toi)" if local else ""), 15, TEXTE)
	nom_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	infos.add_child(nom_label)
	var barre := ProgressBar.new()
	barre.max_value = maxi(1, entite.pv_max)
	barre.value = maxi(0, entite.pv)
	barre.show_percentage = false
	barre.custom_minimum_size.y = 5
	barre.add_theme_stylebox_override("background", style_panneau(Color("#4a3b50"), Color.TRANSPARENT, 0, 3, 0))
	barre.add_theme_stylebox_override("fill", style_panneau(Color("#b480d4"), Color.TRANSPARENT, 0, 3, 0))
	infos.add_child(barre)
	infos.add_child(libelle("Niv. %s  •  %d/%d PV" % [niveau, maxi(0, entite.pv), entite.pv_max], 12, TEXTE_DOUX))

	var vivant := entite.pv > 0
	var statut := libelle("Vivant" if vivant else "Mort", 13, VIVANT if vivant else ENNEMI)
	statut.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rangee.add_child(statut)


func ajouter_recompenses(parent: VBoxContainer, recompenses: RecompensesCombat, victoire: bool) -> void:
	if not victoire:
		var aucun := libelle("Aucune récompense pour cette rencontre.", 15, TEXTE_DOUX)
		aucun.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(aucun)
		return

	var gains := PanelContainer.new()
	gains.add_theme_stylebox_override("panel", style_panneau(Color("#302637"), CUIVRE.darkened(0.35), 1, 6, 10))
	parent.add_child(gains)
	var texte_gains := VBoxContainer.new()
	gains.add_child(texte_gains)
	texte_gains.add_child(libelle("+ %d XP" % recompenses.experience, 24, VIVANT))
	texte_gains.add_child(libelle("+ %d monnaie" % recompenses.monnaie, 18, OR))

	parent.add_child(libelle("Butin personnel", 16, TEXTE_DOUX))
	if recompenses.objets.is_empty():
		parent.add_child(libelle("Aucun objet obtenu.", 15, TEXTE_DOUX))
		return

	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 8)
	grille.add_theme_constant_override("v_separation", 8)
	grille.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grille)

	for ligne in recompenses.objets.values():
		var objet: ObjetButin = ligne["objet"]
		var quantite: int = ligne["quantite"]
		var case_butin := PanelContainer.new()
		case_butin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		case_butin.add_theme_stylebox_override("panel", style_panneau(Color("#302637"), CUIVRE.darkened(0.35), 1, 6, 6))
		case_butin.tooltip_text = objet.nom + "\n" + objet.description
		grille.add_child(case_butin)
		var details := VBoxContainer.new()
		details.add_theme_constant_override("separation", 3)
		details.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case_butin.add_child(details)
		var icone := creer_icone(objet.icone, objet.nom.left(1), 52)
		icone.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		details.add_child(icone)
		var nom := libelle(objet.nom, 12, TEXTE)
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(nom)
		var nombre := libelle("× %d" % quantite, 15, OR)
		nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(nombre)


func creer_icone(image: Texture2D, initiale: String, taille: int) -> PanelContainer:
	var cadre := PanelContainer.new()
	cadre.custom_minimum_size = Vector2(taille, taille)
	cadre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_theme_stylebox_override("panel", style_panneau(Color("#403149"), CUIVRE.darkened(0.35), 1, 5, 2))
	if image != null:
		var texture := TextureRect.new()
		texture.texture = image
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_child(texture)
	else:
		var texte := libelle(initiale.to_upper() if not initiale.is_empty() else "?", 24, OR)
		texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texte.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cadre.add_child(texte)
	return cadre


func libelle(texte: String, taille: int, couleur: Color) -> Label:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func style_panneau(fond: Color, bord: Color, epaisseur: int, rayon: int, marge: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.border_color = bord
	style.set_border_width_all(epaisseur)
	style.set_corner_radius_all(rayon)
	style.set_content_margin_all(marge)
	return style


func formater_duree(secondes: float) -> String:
	var total := maxi(0, floori(secondes))
	var heures := floori(float(total) / 3600.0)
	var minutes := floori(float(total % 3600) / 60.0)
	var reste := total % 60
	if heures > 0:
		return "%02d h %02d min %02d s" % [heures, minutes, reste]
	return "%02d min %02d s" % [minutes, reste]
