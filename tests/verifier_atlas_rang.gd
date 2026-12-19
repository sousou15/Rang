extends SceneTree
# godot --headless --path . --script res://tests/verifier_atlas_rang.gd
var erreurs: Array[String] = []
const D: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

func _initialize() -> void:
	executer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs.append(message)
		push_error(message)

func executer() -> void:
	var cartes := CarteMonde.charger_dossier("res://donnees/monde")
	verifier(cartes.size() == 31, "31 cartes attendues (29 nouvelles + 2 historiques), reçues : %d" % cartes.size())
	var support := Node3D.new()
	root.add_child(support)
	var zones := {}
	var nb_cartes := 0
	var nb_sorties := 0
	var nb_ponts := 0
	var serveur := ServeurMonde.new()
	serveur.charger_cartes("res://donnees/monde")
	for carte: CarteMonde in cartes.values():
		if carte.scene_decor.is_empty():
			continue
		nb_cartes += 1
		zones[carte.zone] = zones.get(carte.zone, 0) + 1
		var grille := Grille.new(carte)
		var nom := carte.nom
		verifier(not grille.est_infranchissable(carte.case_arrivee), nom + " : arrivée invalide")
		verifier(carte.erreur_placement(8, 8).is_empty(), nom + " : placement insuffisant")
		# Flood-fill : toutes les cases praticables sont reliées.
		var visites := {}
		var file: Array[Vector2i] = [carte.case_arrivee]
		visites[carte.case_arrivee] = true
		var index := 0
		while index < file.size():
			var c := file[index]
			index += 1
			for d in D:
				var p := c + d
				if not visites.has(p) and not grille.est_infranchissable(p):
					visites[p] = true
					file.append(p)
		var libres := 0
		for c in grille.toutes_les_cellules():
			if not grille.est_infranchissable(c):
				libres += 1
		verifier(visites.size() == libres, nom + " : cases libres isolées")
		for c in carte.sorties:
			nb_sorties += 1
			var d := carte.direction_sortie(c)
			verifier(d != Vector2i.ZERO, nom + " : sortie non valable")
			var cible: CarteMonde = cartes.get(carte.coordonnees + d)
			verifier(cible != null, nom + " : carte voisine absente")
			if cible != null:
				var arrivee := cible.case_en_face(c, d)
				verifier(cible.direction_sortie(arrivee) == -d, nom + " : sortie non réciproque")
				verifier(not Grille.new(cible).est_infranchissable(arrivee), nom + " : arrivée bloquée")
		# Vérification de la ressource et instanciation du décor.
		var scene := load(carte.scene_decor) as PackedScene
		verifier(scene != null, nom + " : scène absente")
		if scene == null:
			continue
		var decor := scene.instantiate() as DecorCarteRang
		verifier(decor != null, nom + " : mauvais type de scène")
		if decor == null:
			continue
		support.add_child(decor)
		verifier(decor.carte == carte, nom + " : plan différent entre scène et monde")
		verifier(decor.texture_sol != null, nom + " : sol manquant")
		verifier(decor.obstacles_visuels.get_child_count() == grille.obstacles.size(), nom + " : obstacle invisible")
		for c in decor.cases_pont:
			verifier(not grille.est_infranchissable(c), nom + " : pont inaccessible")
		if not decor.cases_pont.is_empty():
			nb_ponts += 1
		decor.changer_mode(true)
		verifier(decor.mode_tactique and not decor.vegetation_basse.visible, nom + " : mode tactique")
		decor.changer_mode(false)
		verifier(not decor.mode_tactique and decor.vegetation_basse.visible, nom + " : exploration")
		var plateau := Plateau.new()
		plateau.construire(grille, true)
		support.add_child(plateau)
		verifier(plateau.dalles.size() == grille.toutes_les_cellules().size(), nom + " : marques manquantes")
		plateau.marquer(carte.case_arrivee, Plateau.Marque.PORTEE)
		plateau.effacer()
		verifier(plateau.dalles[carte.case_arrivee].material_override == plateau.mat_invisible, nom + " : marque résiduelle")
		# Une case bloquée entre deux libres doit couper la vue.
		for obstacle in grille.obstacles:
			for d in [Vector2i.RIGHT, Vector2i.DOWN]:
				var a: Vector2i = obstacle - d
				var b: Vector2i = obstacle + d
				if not grille.est_infranchissable(a) and not grille.est_infranchissable(b):
					verifier(not grille.vue_degagee(a, b, grille.obstacles), nom + " : obstacle ne coupe pas la vue")
		plateau.free()
		decor.free()
		print("OK ", nom, " | ", libres, " cases libres | ", grille.obstacles.size(), " obstacles")
		await process_frame
	# Simule l'arrivée Rangi -> bois et une traversée réelle du serveur.
	if cartes.has(Vector2i(1, 0)) and cartes.has(Vector2i(2, 0)):
		var p := serveur.connecter("Test", "flambeur")
		serveur.instance(p.carte).retirer(p.id)
		p.carte = Vector2i(1, 0)
		p.cellule = Vector2i(12, 7)
		serveur.instance(p.carte).ajouter(p)
		serveur.demander_deplacement(p.id, Vector2i(14, 7))
		verifier(p.carte == Vector2i(2, 0), "Entrée depuis Rangi")
		verifier(cartes[p.carte].direction_sortie(p.cellule) == Vector2i.LEFT, "Arrivée en face depuis Rangi")
		serveur.deconnecter(p.id)
	verifier(zones.get("Bois de Picolor", 0) == 10, "Bois de Picolor")
	verifier(zones.get("Marais irisés", 0) == 5, "Marais irisés")
	verifier(zones.get("Plaines d'ambre", 0) == 6, "Plaines d'ambre")
	verifier(zones.get("Bois cristallins", 0) == 8, "Bois cristallins")
	print("BILAN : ", nb_cartes, " cartes, ", nb_sorties, " cases de sortie, ", nb_ponts, " ponts, ", erreurs.size(), " erreurs.")
	support.free()
	quit(0 if erreurs.is_empty() else 1)
