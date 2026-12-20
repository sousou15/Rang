extends SceneTree

const GEN := preload("res://monde/generateur_groupes.gd")
const VUES := preload("res://exploration/vues_groupes.gd")
const HUD := preload("res://ui/exploration/hud_exploration.gd")
var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func verifier_groupes(inst: InstanceCarte) -> void:
	var tailles := []
	var cellules := {}
	for groupe: GroupeMonstres in inst.groupes.values():
		verifier(groupe.id > 0, "Identifiant de groupe absent")
		tailles.append(groupe.taille)
		verifier(groupe.membres.size() == groupe.taille, "Groupe incomplet")
		var niveau := 0
		for membre in groupe.membres:
			var c: Vector2i = membre["cellule"]
			verifier(inst.carte.est_case_libre(c), "Monstre sur une case bloquée")
			verifier(inst.carte.direction_sortie(c) == Vector2i.ZERO, "Monstre sur une sortie")
			verifier(not cellules.has(c), "Monstres superposés")
			verifier(not inst.grille.chemin(inst.carte.case_arrivee, c).is_empty(), "Monstre inaccessible")
			verifier(inst.grille.distance(c, groupe.ancre) <= GEN.RAYON, "Groupe dispersé")
			verifier(inst.grille.distance(c, inst.carte.case_arrivee) > 2, "Arrivée encombrée")
			var definition: DefinitionMonstre = membre["definition"]
			verifier(definition.nom == "Picolor", "Mauvais monstre pour la zone")
			niveau += definition.niveau
			for autre: Vector2i in cellules:
				if cellules[autre] != groupe.id:
					verifier(inst.grille.distance(c, autre) >= 2, "Groupes mélangés")
			cellules[c] = groupe.id
		verifier(groupe.niveau_total() == niveau, "Niveau total incorrect")
	tailles.sort()
	verifier(tailles == [2, 4, 6], "Tailles attendues : 2, 4, 6")
	verifier(cellules.size() == 12, "Douze monstres attendus")
	for p: Personnage in inst.personnages.values():
		verifier(not cellules.has(p.cellule), "Apparition de monstre sur un joueur")


func executer() -> void:
	var monde := ServeurMonde.new()
	monde.hasard_groupes.seed = 123456
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return

	var bestiaire := BestiaireZone.charger("Bois de Picolor")
	verifier(bestiaire != null, "Bestiaire absent")
	if bestiaire == null:
		quit(1)
		return
	var definitions := bestiaire.definitions_valides()
	verifier(definitions.size() == 1, "Un Picolor attendu dans le bestiaire")
	if definitions.is_empty():
		quit(1)
		return
	var doublons := BestiaireZone.new()
	doublons.monstres.assign([definitions[0], definitions[0], null])
	verifier(doublons.definitions_valides().size() == 1,
		"Un doublon de ressource modifie la probabilité")
	verifier(monde.instances.is_empty() and monde.bestiaires.is_empty(),
		"Simulation ou bestiaire chargé avant la première visite")

	var depart := monde.instance(Vector2i(2, 0))
	verifier(depart.groupes.is_empty() and not depart.groupes_initialises,
		"Carte vide générée")
	monde.initialiser_groupes(depart)
	verifier(not depart.groupes_initialises, "Initialisation sans joueur")
	var alice := monde.connecter("Alice", "flambeur")
	verifier_groupes(depart)
	var instantane := depart.instantane_groupes()
	var bob := monde.connecter("Bob", "flambeur")
	verifier(instantane == depart.instantane_groupes(), "Un deuxième joueur régénère les groupes")
	verifier_groupes(depart)

	# Vérifier l'affichage physique, le niveau total et les six lignes.
	var espace := Node3D.new()
	root.add_child(espace)
	var affichage := VUES.new()
	espace.add_child(affichage)
	affichage.afficher(depart.carte, depart.grille, instantane)
	verifier(affichage.groupes.size() == 3 and affichage.volumes.size() == 12,
		"Les douze modèles ne sont pas instanciés")
	var camera := Camera3D.new()
	espace.add_child(camera)
	camera.position = Vector3(10, 10, 10)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.0
	camera.make_current()
	var volume: Dictionary = affichage.volumes[0]
	var point := camera.unproject_position(volume["boite"].get_center())
	var selection: Dictionary = affichage.monstre_survole(point, camera)
	verifier(not selection.is_empty(), "Survol projeté introuvable")
	verifier(affichage.monstre_survole(point, camera) == selection,
		"Projection statique incohérente")
	camera.position += Vector3(0, 0, 2)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	point = camera.unproject_position(volume["boite"].get_center())
	verifier(not affichage.monstre_survole(point, camera).is_empty(),
		"Projection non actualisée après changement caméra")
	var nombre := affichage.get_child_count()
	affichage.afficher(depart.carte, depart.grille, instantane)
	verifier(affichage.get_child_count() == nombre, "Instantané identique duplique les modèles")
	var canvas := CanvasLayer.new()
	root.add_child(canvas)
	var hud := HUD.new()
	canvas.add_child(hud)
	hud.initialiser(Personnage.depuis_dictionnaire(alice.vers_dictionnaire()), monde.cartes)
	verifier(not hud.fiche_groupe.visible, "Fiche visible en permanence")
	var grand: Dictionary = {}
	var petit: Dictionary = {}
	for groupe: Dictionary in instantane:
		if groupe["taille"] == 6:
			grand = groupe
		if groupe["taille"] == 2:
			petit = groupe
	hud.afficher_survol_groupe(grand, Vector2(700, 500))
	verifier(hud.fiche_groupe.visible and not hud.cartouche.visible, "Fiche groupe non exclusive")
	verifier(hud.fiche_groupe.resume.text.contains(str(grand["niveau_total"])), "Niveau total absent")
	for i in range(6):
		verifier(hud.fiche_groupe.lignes[i].visible, "Ligne manquante")
	hud.afficher_survol_groupe(petit, Vector2(700, 500))
	verifier(not hud.fiche_groupe.lignes[2].visible, "Anciennes lignes non masquées")
	verifier(hud.fiche_groupe.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Fiche intercepte les clics")
	hud.masquer_survol()
	verifier(not hud.fiche_groupe.visible, "Fiche reste à l'écran")
	affichage.vider()
	verifier(affichage.groupes.is_empty() and affichage.get_child_count() == 0,
		"Monstres de l'ancienne carte conservés")
	espace.queue_free()
	canvas.queue_free()

	# Deux nouvelles cartes, identifiants distincts, même bestiaire. Retour
	# et déconnexion : le même instantané subsiste, sans simulation active.
	monde.changer_carte(alice, Vector2i.RIGHT)
	var deux := monde.instance(Vector2i(3, 0))
	verifier_groupes(deux)
	monde.changer_carte(alice, Vector2i.RIGHT)
	var trois := monde.instance(Vector2i(4, 0))
	verifier_groupes(trois)
	var ids := {}
	for inst: InstanceCarte in [depart, deux, trois]:
		for id in inst.groupes:
			verifier(not ids.has(id), "Identifiant de groupe non unique")
			ids[id] = true
	monde.changer_carte(alice, Vector2i.LEFT)
	monde.changer_carte(alice, Vector2i.LEFT)
	verifier(instantane == depart.instantane_groupes(), "Retour sur la carte : groupe régénéré")
	monde.deconnecter(alice.id)
	monde.deconnecter(bob.id)
	verifier(depart.personnages.is_empty() and instantane == depart.instantane_groupes(),
		"Sortie du dernier joueur modifie les groupes")
	var autre := monde.connecter("Charlie", "flambeur")
	verifier(instantane == depart.instantane_groupes(), "Nouvelle visite : groupe régénéré")
	monde.deconnecter(autre.id)

	# Désactivation explicite et zone sans bestiaire.
	var calme := (depart.carte.duplicate() as CarteMonde)
	calme.groupes_monstres_actifs = false
	var instance_calme := InstanceCarte.new(calme)
	instance_calme.ajouter(alice)
	monde.initialiser_groupes(instance_calme)
	verifier(instance_calme.groupes.is_empty(), "Carte sûre avec des groupes")
	var sans_bestiaire := (depart.carte.duplicate() as CarteMonde)
	sans_bestiaire.zone = "Zone sans bestiaire test"
	var instance_vide := InstanceCarte.new(sans_bestiaire)
	instance_vide.ajouter(alice)
	monde.initialiser_groupes(instance_vide)
	verifier(instance_vide.groupes.is_empty(), "Zone sans bestiaire avec des groupes")

	# Une seconde espèce simulée : vérifier de nombreux tirages uniformes,
	# sans créer de nouvelle ressource de combat dans le projet.
	var autre_definition := definitions[0].duplicate() as DefinitionMonstre
	autre_definition.nom = "Monstre test"
	var choix: Array[DefinitionMonstre] = [definitions[0], autre_definition]
	var premier := 0
	var total := 0
	var hasard := RandomNumberGenerator.new()
	hasard.seed = 2026
	for i in range(120):
		var groupes := GEN.generer(depart.carte, depart.grille, {}, choix, hasard)
		verifier(groupes.size() == 3, "Génération incomplète à la graine " + str(i))
		for g in groupes:
			for m in g.membres:
				total += 1
				if m["definition"] == choix[0]:
					premier += 1
	verifier(total == 1440 and absf(float(premier) / total - 0.5) < 0.06,
		"Probabilités non uniformes : %d / %d" % [premier, total])
	print("Tirages : %d / %d pour l'espèce A, le reste pour B." % [premier, total])
	if erreurs == 0:
		print("Groupes : bestiaire, tirage uniforme, 2/4/6, cases libres, IDs, 12 vues, infobulles, sécurité et retour OK.")
	await process_frame
	quit(1 if erreurs else 0)
