extends Node
# Vérifie le miroir de combat et la fenêtre de résultat sans modifier
# une partie réseau réelle : le serveur fictif produit les instantanés.
var erreurs := 0

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)

func _ready() -> void:
	executer.call_deferred()

func executer() -> void:
	var monde := ServeurMonde.new()
	monde.hasard_groupes.seed = 123456
	monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0))
	var joueur := monde.connecter("Alice", "flambeur")
	var inst := monde.instance(joueur.carte)
	var id_groupe := 0
	for g: GroupeMonstres in inst.groupes.values():
		if g.taille == 2:
			id_groupe = g.id
	monde.engager(joueur.id, id_groupe)
	var c: InstanceCombatMMO = monde.combats[monde.combat_par_joueur[joueur.id]]
	var scene: SceneCombatMMO = load("res://combat_mmo/combat_mmo.tscn").instantiate()
	scene.configurer(inst.carte, c.instantane(Time.get_ticks_msec()), joueur.id)
	add_child(scene)
	verifier(scene.etat.phase == EtatCombat.Phase.PLACEMENT and scene.noeuds.size() == 3, "Miroir de préparation invalide")
	var ennemi: Entite = c.entites[-1]
	var e: Entite = c.entites[joueur.id]
	var maintenant := Time.get_ticks_msec()
	c.action(joueur.id, "pret", Vector2i.ZERO, -1, maintenant)
	# États persistants et points reçus exclusivement du serveur.
	e.ajouter_bouclier(23, 3)
	e.etats.append(Etat.new("Test", 2, 1, 12))
	e.ajouter_modificateur(Caracteristiques.Type.INTENSITE, 7, 2)
	e.poisons.append(Poison.new())
	var zone := ZonePersistante.new()
	zone.nom = "Test zone"
	zone.lanceur = e
	zone.cellules.append(e.cellule)
	zone.round_expiration = 4
	c.etat.zones_persistantes.append(zone)
	var invisible := ZonePersistante.new()
	invisible.nom = "Piège adverse"
	invisible.lanceur = ennemi
	invisible.cellules.append(ennemi.cellule)
	invisible.round_expiration = 4
	c.etat.zones_persistantes.append(invisible)
	scene.appliquer_instantane(c.instantane(maintenant))
	verifier(scene.joueur_local.total_bouclier() == 23 and scene.joueur_local.etats.size() == 1 \
		and scene.joueur_local.poisons.size() == 1 and scene.joueur_local.modificateurs_caracteristiques.size() == 1, "Effets non synchronisés")
	verifier(scene.etat.zones_persistantes.size() == 1 and scene.etat.zones_persistantes[0].nom == "Test zone", "Piège invisible transmis")
	# Fin du combat et panneau existant réutilisé.
	for participant: Entite in c.etat.entites:
		if participant.equipe == 1:
			participant.pv = 0
	c.etat.retirer_entites_mortes()
	c._apres_action(ennemi, maintenant)
	scene.appliquer_instantane(c.instantane(maintenant))
	verifier(scene.etat.phase == EtatCombat.Phase.TERMINE and scene.noeuds.size() == 1, "Morts non retirés")
	verifier(is_instance_valid(scene.resultats_combat) and scene.resultats_combat.visible, "Résultats absents")
	scene.queue_free()
	await get_tree().process_frame
	print("TEST MIROIR ET RÉSULTATS : ", "SUCCÈS" if erreurs == 0 else "%d échecs" % erreurs)
	get_tree().quit(1 if erreurs else 0)
