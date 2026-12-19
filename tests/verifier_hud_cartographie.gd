extends SceneTree

const HUD_MMO := preload("res://ui/exploration/hud_exploration.gd")
var erreurs := 0


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func _initialize() -> void:
	executer.call_deferred()


func executer() -> void:
	var monde := ServeurMonde.new()
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return
	var joueur := monde.connecter("Alice", "flambeur")
	var fiche := Personnage.depuis_dictionnaire(joueur.vers_dictionnaire())
	var classe := ClassesJouables.charger(fiche.classe)
	verifier(fiche.pv == fiche.pv_max and fiche.pv_max == classe.pv + classe.caracteristiques.vitalite,
		"PV du personnage incorrects")
	verifier(fiche.pa == fiche.pa_max and fiche.pa_max == classe.pa + classe.caracteristiques.bonus_pa,
		"PA du personnage incorrects")
	verifier(fiche.pm == fiche.pm_max and fiche.pm_max == classe.pm + classe.caracteristiques.bonus_pm,
		"PM du personnage incorrects")

	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var hud := HUD_MMO.new()
	canvas.add_child(hud)
	hud.initialiser(fiche, monde.cartes)
	await process_frame
	await process_frame

	verifier(hud.fioles.fiole_vie.label_valeur.text == str(fiche.pv), "Fiole PV incorrecte")
	verifier(hud.fioles.fiole_pa.label_valeur.text == str(fiche.pa), "Fiole PA incorrecte")
	verifier(hud.fioles.fiole_pm.label_valeur.text == str(fiche.pm), "Fiole PM incorrecte")
	verifier(hud.barre_sorts.boutons.size() == classe.sorts.size(), "Barre de sorts incomplète")
	verifier(hud.cadre.elements.size() == 2, "Un contrôle de combat apparaît dans le HUD")
	verifier(hud.cadre.size.x > 800, "Cadre HUD trop petit")
	verifier(hud.cadre.mouse_filter == Control.MOUSE_FILTER_STOP, "Le HUD ne bloque pas la souris")
	verifier(hud.cartographie.images.size() == monde.cartes.size(), "Images cartographiques manquantes")
	verifier(hud.cartographie.limites == Rect2i(2, 0, 3, 1), "Cartes non assemblées dans l'ordre")
	verifier(hud.mini_carte.vue.cartographie == hud.carte_monde.cartographie,
		"Les deux vues n'utilisent pas la même cartographie")
	var carte: CarteMonde = monde.cartes[Vector2i(2, 0)]
	var grille := Grille.new(carte)
	hud.situer(carte, grille.cellule_vers_position(Vector2i(9, 9)))
	var centre := Vector2(2.5, 0.5)
	verifier(hud.mini_carte.vue.centre.is_equal_approx(centre), "Minicarte non centrée")
	verifier(hud.carte_monde.position_joueur.is_equal_approx(centre), "Position monde incorrecte")
	verifier(not hud.menu_entrees.visible, "Menu ouvert par défaut")
	hud.bouton_menu.pressed.emit()
	verifier(hud.menu_entrees.visible, "Menu non déployé")
	hud.bouton_carte.pressed.emit()
	verifier(hud.fenetre_carte.visible and not hud.menu_entrees.visible, "Carte non ouverte depuis le menu")
	await process_frame
	await process_frame
	verifier(hud.carte_monde.size.x > 200.0 and hud.carte_monde.size.y > 150.0,
		"Surface de carte mal dimensionnée")
	var ancien_zoom: float = hud.carte_monde.zoom
	hud.carte_monde.modifier_zoom(1.2)
	verifier(hud.carte_monde.zoom > ancien_zoom, "Zoom non fonctionnel")
	hud.carte_monde.recentrer()
	verifier(hud.carte_monde.centre.is_equal_approx(centre), "Recentrage non fonctionnel")
	var touche := InputEventKey.new()
	touche.keycode = KEY_M
	touche.pressed = true
	hud._input(touche)
	verifier(not hud.fenetre_carte.visible, "M ne ferme pas la carte")
	hud._input(touche)
	verifier(hud.fenetre_carte.visible, "M n'ouvre pas la carte")
	touche.keycode = KEY_ESCAPE
	hud._input(touche)
	verifier(not hud.fenetre_carte.visible, "Échap ne ferme pas la carte")
	hud.mini_carte.carte_demandee.emit()
	verifier(hud.fenetre_carte.visible, "Minicarte non cliquable")
	hud.basculer_carte()

	# Deux photos de couleurs différentes doivent partager exactement le
	# même pixel au raccord, sans modifier la zone centrale.
	var rouge := Image.create_empty(480, 480, false, Image.FORMAT_RGBA8)
	rouge.fill(Color.RED)
	var bleu := Image.create_empty(480, 480, false, Image.FORMAT_RGBA8)
	bleu.fill(Color.BLUE)
	hud.cartographie.enregistrer_capture(Vector2i(2, 0), rouge)
	hud.cartographie.enregistrer_capture(Vector2i(3, 0), bleu)
	var gauche: Image = hud.cartographie.images[Vector2i(2, 0)].get_image()
	var droite: Image = hud.cartographie.images[Vector2i(3, 0)].get_image()
	verifier(gauche.get_pixel(479, 240).is_equal_approx(droite.get_pixel(0, 240)),
		"Raccord non continu au bord de deux cartes")
	verifier(gauche.get_pixel(240, 240).is_equal_approx(Color.RED)
		and droite.get_pixel(240, 240).is_equal_approx(Color.BLUE),
		"Le fondu modifie l'intérieur des cartes")
	
	# Valide la scène de capture et la projection exacte, même quand
	# l'environnement headless ne peut pas produire de pixels 3D.
	var capture: SubViewport = hud.cartographie.creer_capture(carte)
	verifier(capture != null and capture.own_world_3d, "Capture sans monde isolé")
	if capture != null:
		var camera := capture.get_camera_3d()
		verifier(camera != null and camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
			"Caméra non orthographique")
		verifier(is_equal_approx(camera.size, float(carte.hauteur())),
			"Le cadrage englobe trop ou trop peu de décor")
		var origine := camera.unproject_position(Vector3.ZERO)
		var est := camera.unproject_position(Vector3.RIGHT)
		var sud := camera.unproject_position(Vector3.BACK)
		verifier(est.x > origine.x and sud.y > origine.y,
			"Orientation est/sud incorrecte")
		capture.queue_free()
	await process_frame
	canvas.queue_free()
	await process_frame
	if erreurs == 0:
		print("HUD MMO : points, sorts, menu, M, Échap, minimap, zoom et caméra OK.")
	quit(1 if erreurs > 0 else 0)
