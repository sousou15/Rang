extends SceneTree

var erreurs := 0

func _initialize() -> void:
	executer.call_deferred()

func verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)

func executer() -> void:
	var monde := ServeurMonde.new()
	monde.hasard_groupes.seed = 123456
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return
	var a := monde.connecter("Alice", "flambeur")
	var b := monde.connecter("Bob", "flambeur")
	var c := monde.connecter("Charlie", "flambeur")
	var d := monde.connecter("Diane", "flambeur")
	var carte := monde.instance(a.carte)
	var groupes := {}
	for g: GroupeMonstres in carte.groupes.values():
		groupes[g.taille] = g.id
	verifier(monde.engager(a.id, groupes[2]) == "", "Engagement refusé")
	if monde.combats.is_empty():
		quit(1)
		return
	var combat: InstanceCombatMMO = monde.combats.values()[0]
	verifier(not carte.groupes.has(groupes[2]) and not carte.personnages.has(a.id), "Réservation non atomique")
	verifier(not monde.engager(b.id, groupes[2]).is_empty(), "Double réservation acceptée")
	verifier(monde.engager(c.id, groupes[4]) == "", "Deuxième combat simultané refusé")
	var autre: InstanceCombatMMO = monde.combats[monde.combat_par_joueur[c.id]]
	verifier(autre.id != combat.id and autre.etat.grille != combat.etat.grille, "Grilles non isolées")
	verifier(monde.marqueurs_carte(a.carte).size() == 2, "Marqueurs simultanés absents")
	verifier(monde.rejoindre_combat(b.id, combat.id) == "", "Rejoindre préparation impossible")
	verifier(combat.joueurs.size() == 2 and combat.etat.entites.size() == 4, "Participants non synchronisés")
	verifier(not monde.action_combat(b.id, autre.id, "pret", Vector2i.ZERO, -1), "Action dans le mauvais combat")
	verifier(not monde.action_combat(b.id, combat.id, "placement", combat.entites[a.id].cellule, -1), "Placement occupé accepté")
	var libre := Vector2i(-1, -1)
	for cellule in carte.carte.cases_de("A"):
		if combat.etat.cellule_libre(cellule):
			libre = cellule
			break
	verifier(monde.action_combat(b.id, combat.id, "placement", libre, -1), "Placement valide refusé")
	verifier(combat.entites[b.id].cellule == libre, "Placement non appliqué")
	verifier(monde.action_combat(a.id, combat.id, "pret", Vector2i.ZERO, -1), "Prêt refusé")
	verifier(combat.etat.phase == EtatCombat.Phase.PLACEMENT and combat.ouvert(Time.get_ticks_msec()), "Démarrage prématuré")
	verifier(monde.action_combat(b.id, combat.id, "pret", Vector2i.ZERO, -1), "Dernier prêt refusé")
	verifier(combat.etat.phase == EtatCombat.Phase.COMBAT and not combat.ouvert(Time.get_ticks_msec()), "Combat non démarré")
	verifier(not monde.rejoindre_combat(d.id, combat.id).is_empty(), "Arrivée après départ acceptée")
	verifier(autre.etat.phase == EtatCombat.Phase.PLACEMENT, "Démarrage affecte autre combat")
	verifier(carte.reapparitions.has(2) and not carte.reapparitions.has(4), "Réapparition planifiée au mauvais moment")
	verifier(carte.reapparitions[2] >= combat.debut + 30000 and carte.reapparitions[2] <= combat.debut + 60000, "Délai de respawn invalide")
	var ancien := combat.etat.entite_active()
	for i in range(50):
		if combat.etat.phase != EtatCombat.Phase.COMBAT or combat.etat.entite_active().equipe == 0:
			break
		combat.actualiser(combat.prochaine_action + 1)
	verifier(combat.etat.entite_active() != ancien and combat.etat.entite_active().equipe == 0, "IA serveur ne passe pas son tour")
	var actif := combat.etat.entite_active()
	var id_actif: int = combat.ids[actif]
	var id_inactif := b.id if id_actif == a.id else a.id
	var temps := maxi(Time.get_ticks_msec(), combat.prochaine_action + 1)
	verifier(not combat.action(id_inactif, "tour", Vector2i.ZERO, -1, temps), "Action hors tour autorisée")
	var cases := combat.etat.accessibles()
	if not cases.is_empty():
		var pm := actif.pm
		verifier(combat.action(id_actif, "deplacer", cases[0], -1, temps), "Déplacement serveur refusé")
		verifier(actif.cellule == cases[0] and actif.pm < pm, "PM non consommés")
	else:
		verifier(false, "Aucun déplacement disponible")
	verifier(not combat.action(id_actif, "sort", Vector2i.ZERO, 99999, combat.prochaine_action + 1), "Sort inconnu accepté")
	var lance := false
	for i in range(actif.sorts.size()):
		var sort := actif.sorts[i]
		var cible := combat.etat.cellules_ciblables(sort)
		if combat.etat.peut_lancer(actif, sort) and not cible.is_empty():
			var pa := actif.pa
			lance = combat.action(id_actif, "sort", cible[0], i, combat.prochaine_action + 1)
			verifier(lance and actif.pa <= pa, "Sort non exécuté")
			break
	verifier(lance, "Aucun sort testé")
	verifier(monde.quitter_combat(c.id, autre.id), "Annulation impossible")
	verifier(carte.groupes.has(groupes[4]) and not carte.reapparitions.has(4), "Annulation ne restaure pas le groupe")
	verifier(monde.engager(c.id, groupes[4]).is_empty(), "Réengagement impossible")
	autre = monde.combats[monde.combat_par_joueur[c.id]]
	monde.deconnecter(c.id)
	verifier(not monde.combats.has(autre.id) and carte.groupes.has(groupes[4]), "Déconnexion préparation laisse un fantôme")
	# Respawn pendant le combat avec un observateur, sans remplacer la rencontre en cours.
	carte.reapparitions[2] = 0
	monde.actualiser_reapparitions(carte, Time.get_ticks_msec())
	verifier(carte.groupes.size() == 3 and not carte.groupes.has(groupes[2]), "Réapparition absente ou identifiant recyclé")
	verifier(not carte.reapparitions.has(2) and monde.combats.has(combat.id), "Respawn détruit le combat")
	# Forcer l'issue pour vérifier le nettoyage indépendant de la durée du combat.
	for e: Entite in combat.etat.entites:
		if e.equipe == 1:
			e.pv = 0
	combat.etat.retirer_entites_mortes()
	verifier(combat.etat.phase == EtatCombat.Phase.TERMINE and monde.marqueurs_carte(a.carte).is_empty(), "Marqueurs restent après victoire")
	verifier(monde.quitter_combat(a.id, combat.id) and monde.quitter_combat(b.id, combat.id), "Retour combat terminé impossible")
	verifier(monde.combats.is_empty() and carte.personnages.has(a.id) and carte.personnages.has(b.id), "Nettoyage incorrect")
	# La préparation expire même en l'absence de clic prêt.
	verifier(monde.engager(a.id, groupes[6]).is_empty(), "Groupe de six non engageable")
	var six: InstanceCombatMMO = monde.combats[monde.combat_par_joueur[a.id]]
	verifier(six.etat.entites.size() == 7, "Six monstres non instanciés")
	six.echeance = 0
	monde.actualiser_combats()
	verifier(six.etat.phase == EtatCombat.Phase.COMBAT, "Expiration de préparation non gérée")
	monde.deconnecter(a.id)
	verifier(monde.combats.is_empty() and not monde.combat_par_joueur.has(a.id), "Déconnexion combat non nettoyée")
	# Respecter la capacité d'une équipe même si la carte offre davantage de cases.
	var chef := monde.connecter("Chef", "flambeur")
	verifier(monde.engager(chef.id, groupes[4]).is_empty(), "Engagement du groupe de quatre")
	var plein: InstanceCombatMMO = monde.combats[monde.combat_par_joueur[chef.id]]
	var allies: Array[Personnage] = [chef]
	for indice in range(1, plein.capacite()):
		var p := monde.connecter("Allié %d" % indice, "flambeur")
		allies.append(p)
		verifier(monde.rejoindre_combat(p.id, plein.id).is_empty(), "Place disponible refusée")
	var excedent := monde.connecter("Septième", "flambeur")
	verifier(plein.capacite() <= 6 and not monde.rejoindre_combat(excedent.id, plein.id).is_empty(), "Limite 6 joueurs dépassée")
	# En quittant une préparation, le statut prêt des autres est conservé.
	verifier(monde.action_combat(chef.id, plein.id, "pret", Vector2i.ZERO, -1), "Chef ne peut pas se préparer")
	monde.quitter_combat(allies[-1].id, plein.id)
	verifier(plein.etat.est_pret(plein.entites[chef.id]), "Statut prêt perdu au départ d'un allié")
	for p in allies:
		monde.deconnecter(p.id)
	verifier(monde.combats.is_empty(), "Combat orphelin après départs multiples")
	print("TEST COMBAT MMO : ", "SUCCÈS" if erreurs == 0 else "%d échecs" % erreurs)
	quit(1 if erreurs else 0)
