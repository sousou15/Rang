class_name ServeurMonde
extends RefCounted
# Le serveur du monde : il connaît toutes les cartes et tous les
# personnages connectés, et c'est lui qui décide.
# Pour l'instant il tourne dans le même programme que le client ;
# à l'étape réseau, ses signaux deviendront des messages réseau.

# Un déplacement a été accepté : tous les clients de cette carte l'animent.
signal deplacement_valide(carte: Vector2i, id: int, chemin: Array[Vector2i])

# coordonnées [x, y] -> CarteMonde
var cartes := {}
# coordonnées [x, y] -> InstanceCarte (créée quand quelqu'un y entre)
var instances := {}
# id -> Personnage
var personnages := {}
var prochain_id := 1


# Charge toutes les cartes d'un dossier, ex. "res://donnees/monde/rangi".
func charger_cartes(dossier: String) -> void:
	for fichier in ResourceLoader.list_directory(dossier):
		if not fichier.ends_with(".tres"):
			continue
		var carte := load(dossier.path_join(fichier)) as CarteMonde
		if carte != null:
			cartes[carte.coordonnees] = carte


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


# Le client demande à aller sur une case ; le serveur vérifie.
func demander_deplacement(id: int, destination: Vector2i) -> void:
	if not personnages.has(id):
		return

	var personnage: Personnage = personnages[id]
	var chemin := instance(personnage.carte).deplacer(id, destination)

	if chemin.is_empty():
		return

	deplacement_valide.emit(personnage.carte, id, chemin)


func instance(coordonnees: Vector2i) -> InstanceCarte:
	if not instances.has(coordonnees):
		instances[coordonnees] = InstanceCarte.new(cartes[coordonnees])
	return instances[coordonnees]
