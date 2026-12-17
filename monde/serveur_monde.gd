class_name ServeurMonde
extends RefCounted
# Le serveur du monde : il connaît toutes les cartes et tous les
# personnages connectés, et c'est lui qui décide.
# Pour l'instant il tourne dans le même programme que le client ;
# à l'étape réseau, ses signaux deviendront des messages réseau.

# Un déplacement a été accepté : tous les clients de cette carte l'animent.
signal deplacement_valide(carte: Vector2i, id: int, chemin: Array[Vector2i])
# Un personnage passe d'une carte à une autre.
signal changement_carte(
	id: int, ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i
)

# coordonnées [x, y] -> CarteMonde
var cartes := {}
# coordonnées [x, y] -> InstanceCarte (créée quand quelqu'un y entre)
var instances := {}
# id -> Personnage
var personnages := {}
var prochain_id := 1


# Charge toutes les cartes d'un dossier, ex. "res://donnees/monde/rangi".
func charger_cartes(dossier: String) -> void:
	cartes = CarteMonde.charger_dossier(dossier)


# Un joueur se connecte : on lui crée un personnage sur la carte de départ.
# Plus tard, la fiche viendra de la base de données.
func connecter(nom: String, classe: String) -> Personnage:
	var personnage := Personnage.new()
	personnage.id = prochain_id
	prochain_id += 1
	personnage.nom = nom
	personnage.classe = classe
	personnage.carte = Vector2i.ZERO
	personnage.cellule = cartes[personnage.carte].case_arrivee

	personnages[personnage.id] = personnage
	instance(personnage.carte).ajouter(personnage)
	return personnage


# Un joueur se déconnecte : son personnage quitte sa carte.
# Plus tard, on sauvegardera sa fiche ici avant de l'oublier.
func deconnecter(id: int) -> void:
	if not personnages.has(id):
		return
	var personnage: Personnage = personnages[id]
	instance(personnage.carte).retirer(id)
	personnages.erase(id)

# Le client demande à aller sur une case ; le serveur vérifie.
func demander_deplacement(id: int, destination: Vector2i) -> void:
	if not personnages.has(id):
		return

	var personnage: Personnage = personnages[id]
	var chemin := instance(personnage.carte).deplacer(id, destination)

	if chemin.is_empty():
		return

	deplacement_valide.emit(personnage.carte, id, chemin)

	# Arrivé sur une case de sortie, avec une carte voisine de ce côté ?
	var carte: CarteMonde = cartes[personnage.carte]
	var direction := carte.direction_sortie(destination)

	if direction != Vector2i.ZERO and cartes.has(personnage.carte + direction):
		changer_carte(personnage, direction)


# Retire le personnage de sa carte et le place en face sur la voisine.
func changer_carte(personnage: Personnage, direction: Vector2i) -> void:
	var ancienne := personnage.carte
	var nouvelle := ancienne + direction
	var carte_nouvelle: CarteMonde = cartes[nouvelle]
	var arrivee := carte_nouvelle.case_en_face(personnage.cellule, direction)

	instance(ancienne).retirer(personnage.id)
	personnage.carte = nouvelle
	personnage.cellule = arrivee
	instance(nouvelle).ajouter(personnage)

	changement_carte.emit(personnage.id, ancienne, nouvelle, arrivee)
	

func instance(coordonnees: Vector2i) -> InstanceCarte:
	if not instances.has(coordonnees):
		instances[coordonnees] = InstanceCarte.new(cartes[coordonnees])
	return instances[coordonnees]
