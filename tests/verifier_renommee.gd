extends SceneTree

const HUD := preload("res://ui/exploration/hud_exploration.gd")
const CATALOGUE := preload("res://monde/catalogue_renommee.gd")
var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func touche(hud: Control, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	hud._input(event)


func executer() -> void:
	var monde := ServeurMonde.new()
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return
	var alice := monde.connecter("Alice", "flambeur")
	var bob := monde.connecter("Bob", "flambeur")
	var fiche := Personnage.depuis_dictionnaire(alice.vers_dictionnaire())
	var definition := ClassesJouables.charger(fiche.classe)
	verifier(fiche.caracteristiques.size() == Caracteristiques.PROPRIETES.size(),
		"Caractéristiques manquantes")
	for propriete in Caracteristiques.PROPRIETES:
		verifier(fiche.caracteristiques[String(propriete)] == definition.caracteristiques.get(propriete),
			"Stat incorrecte : " + String(propriete))
	verifier(fiche.ornement == CATALOGUE.ORNEMENT_INITIAL and fiche.titre.is_empty(),
		"Renommée initiale incorrecte")
	verifier(fiche.ornements_debloques.size() == 1 and fiche.titres_debloques.size() == 1,
		"Déblocages initiaux incorrects")
	verifier(not monde.choisir_renommee(alice.id, "ornement", "maitre_spectre"),
		"Ornement verrouillé accepté")
	verifier(not monde.choisir_renommee(alice.id, "titre", "gardien_fanaux"),
		"Titre verrouillé accepté")
	verifier(not monde.choisir_renommee(alice.id, "inconnu", "terne"), "Catégorie invalide acceptée")
	verifier(not monde.debloquer_renommee(alice.id, "ornement", "inconnu"), "Identifiant inconnu accepté")
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var hud := HUD.new()
	canvas.add_child(hud)
	hud.initialiser(fiche, monde.cartes)
	monde.renommee_modifiee.connect(func(_carte, id, donnees):
		if id == fiche.id:
			fiche.actualiser_renommee(donnees)
			hud.actualiser_renommee())
	hud.choix_renommee_demande.connect(func(categorie, choix):
		monde.choisir_renommee(alice.id, categorie, choix))
	await process_frame
	var carac: RefCounted = hud.fiche_personnage
	verifier(carac.valeurs.size() == 25, "Statistiques affichées incomplètes")
	for propriete in Caracteristiques.PROPRIETES:
		var cle := String(propriete)
		verifier(carac.lignes.has(cle) and not carac.lignes[cle].tooltip_text.is_empty(),
			"Infobulle manquante : " + cle)
		verifier(carac.valeurs[cle].text.begins_with(str(fiche.caracteristiques[cle])),
			"Valeur d'interface incorrecte : " + cle)
	touche(hud, KEY_C)
	verifier(hud.fenetre_fiche.visible and not hud.fenetre_renommee.visible and not hud.fenetre_carte.visible,
		"C : fenêtre incorrecte")
	carac.onglets[1].pressed.emit()
	verifier(carac.pages[1].visible and not carac.pages[0].visible, "Onglet Chromatique")
	carac.onglets[2].pressed.emit()
	verifier(carac.pages[2].visible and not carac.pages[1].visible, "Onglet Tactique")
	touche(hud, KEY_R)
	verifier(hud.fenetre_renommee.visible and not hud.fenetre_fiche.visible, "R : superposition")
	var menu: RefCounted = hud.menu_renommee
	verifier(menu.tuiles.size() == 12, "Catalogue incomplet")
	verifier(menu.equiper.disabled, "Déjà équipé")
	menu.selectionner("ornement", "maitre_spectre")
	verifier(menu.equiper.disabled and menu.apercu.verrouille,
		"Aperçu non verrouillé")
	verifier(menu.tuiles[["ornement", "maitre_spectre"]]["cadenas"].visible,
		"Cadenas absent")
	menu.demander_equipement()
	verifier(alice.ornement == "terne", "Équipement verrouillé depuis l'interface")
	verifier(monde.debloquer_renommee(alice.id, "ornement", "maitre_spectre"),
		"Déblocage futur refusé")
	verifier(not menu.equiper.disabled and not menu.apercu.verrouille, "Déblocage non répercuté")
	menu.demander_equipement()
	verifier(alice.ornement == "maitre_spectre" and fiche.ornement == alice.ornement,
		"Ornement non synchronisé")
	verifier(bob.ornement == "terne", "Équipement d'un autre joueur modifié")
	monde.debloquer_renommee(alice.id, "titre", "gardien_fanaux")
	menu.afficher_onglet(1)
	menu.selectionner("titre", "gardien_fanaux")
	menu.demander_equipement()
	verifier(fiche.titre == "gardien_fanaux" and fiche.ornement == "maitre_spectre",
		"Titre et ornement non indépendants")
	menu.selectionner("titre", "")
	menu.demander_equipement()
	verifier(fiche.titre.is_empty(), "Retrait du titre impossible")
	touche(hud, KEY_M)
	verifier(hud.fenetre_carte.visible and not hud.fenetre_renommee.visible, "M : superposition")
	touche(hud, KEY_ESCAPE)
	verifier(not hud.fenetre_ouverte(), "Échap : fenêtre toujours ouverte")
	verifier(not hud.cartouche.visible, "Nom visible en permanence")
	monde.choisir_renommee(alice.id, "titre", "gardien_fanaux")
	hud.afficher_survol(fiche, Vector2(700, 500))
	verifier(hud.cartouche.visible and hud.cartouche.nom_label.text == "Alice"
		and hud.cartouche.titre_label.text == "Gardien des Fanaux", "Cartouche incorrect")
	verifier(hud.cartouche.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Cartouche intercepte les clics")
	hud.masquer_survol()
	verifier(not hud.cartouche.visible, "Cartouche encore visible")
	if erreurs == 0:
		print("Renommée : 25 valeurs, 3 onglets, refus des choix verrouillés, déblocages internes, titres indépendants et survol OK.")
	canvas.queue_free()
	await process_frame
	quit(1 if erreurs else 0)
