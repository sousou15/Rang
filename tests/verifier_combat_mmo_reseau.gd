extends Node

const EXPLORATION := preload("res://exploration/exploration.tscn")
var exploration: SceneExploration
var role := ""
var refus := 0

func _ready() -> void:
	role = "Alice" if "--nom=Alice" in OS.get_cmdline_user_args() else "Bob"
	Reseau.combat_refuse.connect(func(_message): refus += 1)
	exploration = EXPLORATION.instantiate()
	add_child(exploration)
	await executer()

func verifier(condition: bool, message: String) -> bool:
	if not condition:
		push_error("%s : %s" % [role, message])
		get_tree().quit(1)
	return condition

func attendre(predicat: Callable, message: String, timeout := 12.0) -> bool:
	var fin := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < fin:
		if predicat.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return verifier(false, message)

func groupe_de(taille: int) -> int:
	for g: Dictionary in exploration.vues_groupes.groupes.values():
		if g["taille"] == taille:
			return g["id"]
	return 0

func cliquer(pos: Vector2) -> void:
	var clic := InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = pos
	exploration._unhandled_input(clic)

func clic_groupe(id: int) -> bool:
	for volume: Dictionary in exploration.vues_groupes.volumes:
		if volume["id"] == id:
			var pos := exploration.camera.unproject_position(volume["boite"].get_center())
			var selection := exploration.groupe_survole(pos)
			if not selection.is_empty() and selection["id"] == id:
				cliquer(pos)
				return true
	return verifier(false, "Clic sur groupe non détecté")

func combat_pret() -> bool:
	return is_instance_valid(exploration.combat_actuel) and exploration.combat_actuel.etat != null

func retour() -> bool:
	return not is_instance_valid(exploration.combat_actuel) and exploration.visible

func executer() -> void:
	if not await attendre(func(): return exploration.personnage != null and ( \
		(exploration.vues.size() == 2 and exploration.vues_groupes.groupes.size() == 3) or \
		(role == "Bob" and exploration.vues_combats.combats.size() == 1)), "Deux clients et trois groupes"): return
	var id_groupe := groupe_de(2)
	if role == "Alice":
		await get_tree().create_timer(0.8).timeout
		if not clic_groupe(id_groupe): return
		if not await attendre(combat_pret, "Alice ne rentre pas en combat"): return
	else:
		if not await attendre(func(): return exploration.vues_combats.combats.size() == 1, "Marqueurs non reçus"): return
		var id_combat: int = exploration.vues_combats.combats.keys()[0]
		id_groupe = exploration.vues_combats.combats[id_combat]["groupe"]["id"]
		if not verifier(exploration.vues_groupes.groupes.size() == 2 and not exploration.vues_groupes.groupes.has(id_groupe), "Groupe engagé encore affiché"): return
		var fanal: Node3D = exploration.vues_combats.vues[id_combat][0]
		var griffe: Node3D = exploration.vues_combats.vues[id_combat][1]
		if not verifier(fanal.visible and griffe.visible and fanal.position != griffe.position, "Fanal et griffe non affichés"): return
		var pos := exploration.camera.unproject_position(fanal.global_position + Vector3.UP)
		var selection: Dictionary = exploration.vues_combats.survoler(pos, exploration.camera)
		if not verifier(selection.get("id") == id_combat and selection.get("allie") == true, "Fanal non cliquable"): return
		# Tester le même ID groupe obsolète puis rejoindre le fanal.
		Reseau.envoyer_engager(id_groupe)
		if not await attendre(func(): return refus > 0, "Double engagement non refusé"): return
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/rang_combat_marqueurs.png")
		cliquer(pos)
		if not await attendre(combat_pret, "Bob ne rejoint pas"): return
	var combat := exploration.combat_actuel
	if not await attendre(func(): return combat.entites_reseau.size() == 4 and combat.noeuds.size() == 4, "Deux joueurs dans la même instance"): return
	var id_combat := combat.id_combat
	if not verifier(combat.etat.phase == EtatCombat.Phase.PLACEMENT and not exploration.visible and \
		not exploration.hud_exploration.get_parent().visible, "Exploration encore visible"): return
	if role == "Bob":
		var libre := Vector2i(-1, -1)
		for c in combat.etat.cases_placement_equipe(0):
			if combat.etat.cellule_libre(c):
				libre = c
				break
		combat.controleur.placer_joueur(libre)
		if not await attendre(func(): return combat.joueur_local.cellule == libre, "Placement Bob non synchronisé"): return
		print("POSITION BOB ", libre)
		combat._on_fin_de_tour()
		if not await attendre(func(): return combat.etat.est_pret(combat.joueur_local), "Prêt Bob non synchronisé"): return
		if not verifier(combat.etat.phase == EtatCombat.Phase.PLACEMENT, "Démarrage avant Alice"): return
	else:
		if not await attendre(func():
			for e: Entite in combat.etat.entites:
				if e.nom == "Bob":
					return combat.etat.est_pret(e)
			return false, "Prêt Bob pas visible chez Alice"): return
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/rang_combat_preparation.png")
		await get_tree().create_timer(0.7).timeout
		combat._on_fin_de_tour()
	if not await attendre(func(): return combat.etat.phase == EtatCombat.Phase.COMBAT, "Combat non démarré"): return
	print("TEST ", role, ": préparation partagée OK, id ", id_combat)
	# Jouer un tour chacun; une action de mouvement et un sort si possible.
	if not await attendre(func(): return combat.tour_du_joueur(), "IA ou tour du joueur bloqué", 35.0): return
	await get_tree().create_timer(0.8).timeout
	var cases := combat.etat.accessibles()
	if not cases.is_empty():
		var destination := cases[0]
		var pm := combat.joueur_local.pm
		combat.deplacer_entite_active(destination)
		if not await attendre(func(): return combat.joueur_local.cellule == destination and combat.joueur_local.pm < pm, "Déplacement non validé"): return
		if not await attendre(func(): return not combat.animations.en_mouvement, "Animation non terminée"): return
		await get_tree().create_timer(0.4).timeout
	var j := combat.joueur_local
	for sort in j.sorts:
		if combat.etat.peut_lancer(j, sort):
			var cibles := combat.etat.cellules_ciblables(sort)
			if not cibles.is_empty():
				combat.controleur.sort_selectionne = sort
				var rev := combat.revision
				combat.controleur.lancer_sort(cibles[0])
				if not await attendre(func(): return combat.revision > rev, "Lancer non synchronisé"): return
				await get_tree().create_timer(0.5).timeout
				break
	combat._on_fin_de_tour()
	if not await attendre(func(): return not combat.tour_du_joueur(), "Fin de tour non synchronisée"): return
	print("TEST ", role, ": tour, déplacement/sort OK")
	# Sortir. Alice attend la fin du tour Bob pour ne pas modifier la rotation avant ce test.
	if role == "Alice":
		if not await attendre(func(): return combat.etat.numero_tour >= 2 or combat.etat.phase == EtatCombat.Phase.TERMINE, "Deuxième joueur n’a pas fini son tour", 35.0): return
	combat.terminer_combat()
	if not await attendre(retour, "Retour exploration impossible"): return
	if not await attendre(func(): return exploration.vues.size() == 2, "Les deux joueurs ne reviennent pas"): return
	# Deux instances concurrentes. Alice engage 4, Bob 6 après observation.
	if role == "Alice":
		await get_tree().create_timer(0.75).timeout
		var groupe := groupe_de(4)
		Reseau.envoyer_engager(groupe)
		if not await attendre(combat_pret, "Deuxième engagement Alice"): return
	else:
		if not await attendre(func(): return exploration.vues_combats.combats.size() == 1, "Deuxième fanal absent"): return
		Reseau.envoyer_engager(groupe_de(6))
		if not await attendre(combat_pret, "Engagement indépendant Bob"): return
	combat = exploration.combat_actuel
	if not verifier(combat.id_combat != id_combat and combat.etat.entites.size() == (5 if role == "Alice" else 7), "Mauvaise instance simultanée"): return
	print("TEST ", role, ": combat indépendant ", combat.id_combat)
	await get_tree().create_timer(2.0).timeout
	combat.terminer_combat()
	if not await attendre(retour, "Annulation préparation impossible"): return
	if not await attendre(func(): return exploration.vues.size() == 2 and exploration.vues_combats.combats.is_empty(), "Fantômes après annulation"): return
	if not verifier(groupe_de(4) > 0 and groupe_de(6) > 0, "Groupes non restaurés"): return
	print("TEST ", role, " SUCCÈS")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()
