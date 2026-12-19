extends SceneTree

var erreurs := 0


func verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1


func creer_instance(plan: String) -> InstanceCarte:
	var carte := CarteMonde.new()
	carte.plan = plan
	return InstanceCarte.new(carte)


func tester_detour(symbole: String) -> void:
	var instance := creer_instance(".....\n.." + symbole + "..\n.....")
	var depart := Vector2i(0, 1)
	var arrivee := Vector2i(4, 1)
	var chemin := instance.grille.chemin(depart, arrivee)
	var lisse := instance.lisser_chemin(chemin)
	verifier(not instance.segment_praticable(depart, arrivee),
		"Le segment traverse " + symbole)
	verifier(lisse.size() > 2 and lisse.size() <= chemin.size(),
		"Le détour est perdu : " + symbole)
	verifier(lisse[0] == depart and lisse[-1] == arrivee,
		"Extrémités du détour incorrectes")
	for i in range(1, lisse.size()):
		verifier(instance.segment_praticable(lisse[i - 1], lisse[i]),
			"Segment de détour dangereux")


func _initialize() -> void:
	var instance := creer_instance(".....\n.....\n.....\n.....\n.....")
	var depart := Vector2i(0, 0)
	var arrivee := Vector2i(4, 3)
	var grille := instance.grille
	var chemin := grille.chemin(depart, arrivee)
	verifier(chemin.size() == 8 and grille.distance(depart, arrivee) == 7,
		"Le chemin et la distance du combat doivent rester orthogonaux")
	var lisse := instance.lisser_chemin(chemin)
	verifier(lisse == [depart, arrivee], "Trajet oblique non lissé")
	verifier(is_equal_approx(ServeurMonde.duree_chemin(lisse), 1.0),
		"Vitesse incorrecte sur une distance de cinq unités")
	verifier(is_equal_approx(ServeurMonde.duree_segment(
		depart, Vector2i(1, 1)), sqrt(2.0) * ServeurMonde.DUREE_PAR_CASE),
		"Vitesse diagonale incorrecte")

	# Aucun obstacle, eau, vide ou coin bloqué ne peut être traversé.
	for symbole: String in ["#", "o", "x"]:
		tester_detour(symbole)
		var coin := creer_instance("." + symbole + "\n..")
		verifier(not coin.segment_praticable(depart, Vector2i(1, 1)),
			"Coin bloqué traversé")
		verifier(not coin.segment_praticable(Vector2i(1, 1), depart),
			"Coin bloqué traversé en sens inverse")
		var contour := coin.lisser_chemin(
			coin.grille.chemin(depart, Vector2i(1, 1)))
		verifier(contour.size() == 3, "Le détour du coin doit être conservé")
	var ferme := creer_instance(".#\n#.")
	var personnage := Personnage.new()
	personnage.id = 1
	personnage.cellule = depart
	ferme.ajouter(personnage)
	verifier(ferme.deplacer(1, Vector2i(1, 1)).is_empty(),
		"Le joueur passe entre deux obstacles")

	# Le serveur diffuse le chemin simplifié et fixe sa durée réelle.
	var monde := ServeurMonde.new()
	instance.carte.case_arrivee = depart
	monde.cartes[Vector2i.ZERO] = instance.carte
	var alice := monde.connecter("Alice", "flambeur")
	var chemins: Array = []
	monde.deplacement_valide.connect(
		func(_carte, _id, points): chemins.append(points))
	var debut := Time.get_ticks_msec()
	monde.demander_deplacement(alice.id, arrivee)
	var fin := Time.get_ticks_msec()
	verifier(chemins.size() == 1 and chemins[0] == lisse,
		"Le serveur ne diffuse pas les points lissés")
	verifier(monde.fin_marche[alice.id] >= debut + 1000
		and monde.fin_marche[alice.id] <= fin + 1000,
		"Le serveur n'utilise pas la durée réelle du chemin")
	verifier(alice.cellule == arrivee, "Destination serveur incorrecte")
	monde.demander_deplacement(alice.id, depart)
	verifier(alice.cellule == arrivee, "Déplacement accepté pendant la marche")

	if erreurs == 0:
		print("Marche MMO : lissage, coins, obstacles, eau, vide, vitesse et combat OK.")
	quit(1 if erreurs > 0 else 0)
