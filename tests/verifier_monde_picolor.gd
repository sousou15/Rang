extends SceneTree

var erreurs: int = 0


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func _initialize() -> void:
	var monde := ServeurMonde.new()
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return

	var premieres := [Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	for coordonnees: Vector2i in premieres:
		var carte := monde.cartes.get(coordonnees) as CarteMonde
		verifier(carte != null, "Carte Picolor absente : %s" % coordonnees)
		if carte == null:
			quit(1)
			return
		verifier(carte.largeur() == 19 and carte.hauteur() == 19, "Dimensions inattendues")
		verifier(carte.est_case_libre(carte.case_arrivee), "Arrivée occupée")
		verifier(carte.direction_sortie(carte.case_arrivee) == Vector2i.ZERO, "Arrivée sur une sortie")

	var alice := monde.connecter("Alice", "flambeur")
	var bob := monde.connecter("Bob", "flambeur")
	verifier(alice != null and bob != null, "Connexion impossible")
	if alice == null or bob == null:
		quit(1)
		return
	verifier(alice.carte == premieres[0] and bob.carte == premieres[0], "Carte de départ")
	verifier(alice.cellule != bob.cellule, "Apparitions superposées")

	var instance_depart := monde.instance(premieres[0])
	var depart := alice.cellule
	for cellule in instance_depart.grille.obstacles + instance_depart.grille.trous + [Vector2i(-1, -1)]:
		monde.demander_deplacement(alice.id, cellule)
		verifier(alice.cellule == depart, "Déplacement interdit accepté : %s" % cellule)

	# Une sortie sans carte voisine ne doit pas faire disparaître le joueur.
	monde.demander_deplacement(alice.id, Vector2i(9, 0))
	verifier(alice.carte == premieres[0], "Transition vers une carte absente")
	monde.fin_marche.erase(alice.id)

	var etapes := [
		[Vector2i(18, 9), premieres[1]],
		[Vector2i(18, 9), premieres[2]],
		[Vector2i(0, 7), premieres[1]],
		[Vector2i(0, 9), premieres[0]],
	]
	for etape in etapes:
		var ancienne := alice.carte
		monde.demander_deplacement(alice.id, etape[0])
		verifier(alice.carte == etape[1], "Transition invalide vers %s" % etape[1])
		verifier(not monde.instance(ancienne).personnages.has(alice.id), "Ancienne instance non vidée")
		verifier(monde.instance(alice.carte).personnages.has(alice.id), "Nouvelle instance incomplète")
		verifier(monde.cartes[alice.carte].est_case_libre(alice.cellule), "Arrivée bloquée")
		verifier(bob.carte == premieres[0], "Déplacement d'un autre joueur")
		monde.fin_marche.erase(alice.id)

	monde.deconnecter(alice.id)
	verifier(not monde.personnages.has(alice.id), "Personnage déconnecté toujours présent")
	verifier(monde.instance(premieres[0]).personnages.has(bob.id), "Autre joueur perdu")
	if erreurs == 0:
		print("Picolor : validation monde OK (apparitions, obstacles, 4 transitions, déconnexion).")
	quit(1 if erreurs > 0 else 0)
