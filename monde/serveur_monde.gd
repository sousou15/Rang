class_name ServeurMonde
extends RefCounted
# Le serveur du monde : il connaît toutes les cartes et tous les
# personnages connectés, et c'est lui qui décide.
# Ses décisions sont relayées par Reseau via ENet.

# Un déplacement a été accepté : tous les clients de cette carte l'animent.
signal deplacement_valide(carte: Vector2i, id: int, chemin: Array[Vector2i])
# Un personnage passe d'une carte à une autre.
signal changement_carte(
	id: int, ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i
)
# La fiche cosmétique reste une décision du serveur.
signal renommee_modifiee(carte: Vector2i, id: int, donnees: Dictionary)
const GENERATEUR_GROUPES := preload("res://monde/generateur_groupes.gd")
const RENOMMEE := preload("res://monde/catalogue_renommee.gd")

# Durée d'une unité de marche (distance réelle), commune aux clients.
const DUREE_PAR_CASE := 0.2
# Petite marge pour les écarts de minuterie entre machines.
const TOLERANCE_MARCHE_MS := 100
# coordonnées [x, y] -> CarteMonde
var cartes := {}
# coordonnées [x, y] -> InstanceCarte (créée quand quelqu'un y entre)
var instances := {}
# id -> Personnage
var personnages := {}
var prochain_id := 1
var carte_depart := Vector2i.ZERO
# id -> moment (en ms) où sa marche en cours se termine
var fin_marche := {}
var prochain_id_groupe := 1
var hasard_groupes := RandomNumberGenerator.new()
# Zone -> définitions valides, chargé seulement si une carte est visitée.
var bestiaires := {}


func _init() -> void:
	hasard_groupes.randomize()


func initialiser_groupes(instance_carte: InstanceCarte) -> void:
	if instance_carte.groupes_initialises or instance_carte.personnages.is_empty():
		return
	instance_carte.groupes_initialises = true
	if not instance_carte.carte.groupes_monstres_actifs:
		return
	var zone := instance_carte.carte.zone
	if not bestiaires.has(zone):
		var bestiaire := BestiaireZone.charger(zone)
		var definitions: Array[DefinitionMonstre] = []
		if bestiaire != null:
			definitions = bestiaire.definitions_valides()
		bestiaires[zone] = definitions
	var groupes := GENERATEUR_GROUPES.generer(instance_carte.carte,
		instance_carte.grille, instance_carte.personnages, bestiaires[zone], hasard_groupes)
	for groupe in groupes:
		groupe.id = prochain_id_groupe
		prochain_id_groupe += 1
		instance_carte.groupes[groupe.id] = groupe

# Charge le registre de cartes et vérifie le point de départ.
func charger_cartes(dossier: String, depart := Vector2i.ZERO) -> bool:
	cartes = CarteMonde.charger_dossier(dossier)
	carte_depart = depart
	var depart_monde := cartes.get(carte_depart) as CarteMonde
	if depart_monde == null:
		push_error("Carte de départ absente : %s (%s)." % [carte_depart, dossier])
		return false
	if not depart_monde.est_case_libre(depart_monde.case_arrivee) \
			or depart_monde.direction_sortie(depart_monde.case_arrivee) != Vector2i.ZERO:
		push_error("Case d'arrivée invalide sur la carte de départ : %s." % carte_depart)
		return false
	return true


# Évite que deux nouveaux joueurs apparaissent exactement au même endroit.
# Les déplacements restent libres : on ne crée pas de collision entre joueurs.
func case_apparition(instance_depart: InstanceCarte) -> Vector2i:
	var depart := instance_depart.carte.case_arrivee
	var occupees := instance_depart.cellules_monstres()
	for autre: Personnage in instance_depart.personnages.values():
		occupees[autre.cellule] = true
	if not occupees.has(depart):
		return depart

	var meilleure := depart
	var distance := 2147483647
	for cellule in instance_depart.grille.toutes_les_cellules():
		if occupees.has(cellule) or instance_depart.grille.est_infranchissable(cellule):
			continue
		if instance_depart.carte.direction_sortie(cellule) != Vector2i.ZERO:
			continue
		var ecart := instance_depart.grille.distance(depart, cellule)
		if ecart >= distance or instance_depart.grille.chemin(depart, cellule).is_empty():
			continue
		distance = ecart
		meilleure = cellule
	return meilleure


# Un joueur se connecte : on lui crée un personnage sur la carte de départ.
# Plus tard, la fiche viendra de la base de données.
func connecter(nom: String, classe: String) -> Personnage:
	if not cartes.has(carte_depart):
		push_error("Connexion impossible : carte de départ indisponible.")
		return null
	var personnage := Personnage.new()
	personnage.id = prochain_id
	prochain_id += 1
	personnage.nom = nom
	personnage.classe = classe
	personnage.carte = carte_depart
	personnage.cellule = case_apparition(instance(carte_depart))
	personnage.initialiser_points()

	personnages[personnage.id] = personnage
	var arrivee := instance(personnage.carte)
	arrivee.ajouter(personnage)
	initialiser_groupes(arrivee)
	return personnage


# Un joueur se déconnecte : son personnage quitte sa carte.
# Plus tard, on sauvegardera sa fiche ici avant de l'oublier.
func deconnecter(id: int) -> void:
	if not personnages.has(id):
		return
	var personnage: Personnage = personnages[id]
	instance(personnage.carte).retirer(id)
	personnages.erase(id)
	fin_marche.erase(id)
	
# Le client demande à aller sur une case ; le serveur vérifie.
func demander_deplacement(id: int, destination: Vector2i) -> void:
	if not personnages.has(id):
		return

	# Encore en train de marcher : on refuse (anti-téléportation).
	var maintenant := Time.get_ticks_msec()
	if maintenant < fin_marche.get(id, 0) - TOLERANCE_MARCHE_MS:
		return

	var personnage: Personnage = personnages[id]
	var chemin := instance(personnage.carte).deplacer(id, destination)

	if chemin.is_empty():
		return

	fin_marche[id] = maintenant + ceili(duree_chemin(chemin) * 1000.0)

	deplacement_valide.emit(personnage.carte, id, chemin)

	# Arrivé sur une case de sortie, avec une carte voisine de ce côté ?
	var carte: CarteMonde = cartes[personnage.carte]
	var direction := carte.direction_sortie(destination)

	if direction != Vector2i.ZERO and direction in carte.directions_accessibles(cartes):
		changer_carte(personnage, direction)


# Vitesse constante, y compris pour un segment diagonal ou très long.
static func duree_segment(depart: Vector2i, arrivee: Vector2i) -> float:
	return Vector2(depart).distance_to(Vector2(arrivee)) * DUREE_PAR_CASE


static func duree_chemin(chemin: Array[Vector2i]) -> float:
	var duree := 0.0
	for i in range(1, chemin.size()):
		duree += duree_segment(chemin[i - 1], chemin[i])
	return duree


# Retire le personnage de sa carte et le place en face sur la voisine.
func changer_carte(personnage: Personnage, direction: Vector2i) -> void:
	var ancienne := personnage.carte
	var nouvelle := ancienne + direction
	var carte_nouvelle := cartes.get(nouvelle) as CarteMonde
	if carte_nouvelle == null or not carte_nouvelle.a_sortie(-direction):
		return
	var arrivee := carte_nouvelle.case_en_face(personnage.cellule, direction)

	instance(ancienne).retirer(personnage.id)
	personnage.carte = nouvelle
	personnage.cellule = arrivee
	var destination := instance(nouvelle)
	destination.ajouter(personnage)
	initialiser_groupes(destination)

	changement_carte.emit(personnage.id, ancienne, nouvelle, arrivee)
	

func instance(coordonnees: Vector2i) -> InstanceCarte:
	if not instances.has(coordonnees):
		instances[coordonnees] = InstanceCarte.new(cartes[coordonnees])
	return instances[coordonnees]

# Aucun identifiant de personnage ni liste de déblocages ne vient du client.
func choisir_renommee(id: int, categorie: String, choix: String) -> bool:
	var p := personnages.get(id) as Personnage
	if p == null:
		return false
	match categorie:
		"ornement":
			if not RENOMMEE.ORNEMENTS.has(choix) or choix not in p.ornements_debloques:
				return false
			if p.ornement == choix:
				return true
			p.ornement = choix
		"titre":
			if not RENOMMEE.TITRES.has(choix) or choix not in p.titres_debloques:
				return false
			if p.titre == choix:
				return true
			p.titre = choix
		_:
			return false
	renommee_modifiee.emit(p.carte, id, p.renommee_vers_dictionnaire())
	return true


# Point d'entrée interne pour le futur système de succès. Pas de RPC.
func debloquer_renommee(id: int, categorie: String, choix: String) -> bool:
	var p := personnages.get(id) as Personnage
	if p == null:
		return false
	match categorie:
		"ornement":
			if not RENOMMEE.ORNEMENTS.has(choix):
				return false
			if choix in p.ornements_debloques:
				return true
			p.ornements_debloques.append(choix)
		"titre":
			if not RENOMMEE.TITRES.has(choix):
				return false
			if choix in p.titres_debloques:
				return true
			p.titres_debloques.append(choix)
		_:
			return false
	renommee_modifiee.emit(p.carte, id, p.renommee_vers_dictionnaire())
	return true
