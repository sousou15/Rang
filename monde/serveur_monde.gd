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
signal combat_modifie(id: int)
signal mouvements_groupes(carte: Vector2i, changements: Array)
signal rencontres_modifiees(carte: Vector2i)
signal personnage_engage(carte: Vector2i, id: int)
signal personnage_revenu(carte: Vector2i, id: int)
signal renommee_modifiee(carte: Vector2i, id: int, donnees: Dictionary)
const ERRANCE := preload("res://monde/errance.gd")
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
var hasard_errance := RandomNumberGenerator.new()
var hasard_groupes := RandomNumberGenerator.new()
# Zone -> définitions valides, chargé seulement si une carte est visitée.
var bestiaires := {}
var combats: Dictionary = {}
var combat_par_joueur: Dictionary = {}
var prochain_id_combat := 1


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
func case_apparition(instance_depart: InstanceCarte, origine := Vector2i(-1, -1)) -> Vector2i:
	var depart := instance_depart.carte.case_arrivee if origine.x < 0 else origine
	var occupees := {}
	for cellule in cellules_reservees(instance_depart):
		occupees[cellule] = true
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
	actualiser_reapparitions(arrivee, Time.get_ticks_msec())
	return personnage


# Un joueur se déconnecte : son personnage quitte sa carte.
# Plus tard, on sauvegardera sa fiche ici avant de l'oublier.
func deconnecter(id: int) -> void:
	if not personnages.has(id):
		return
	var personnage: Personnage = personnages[id]
	if combat_par_joueur.has(id):
		quitter_combat(id, combat_par_joueur[id], false)
	instance(personnage.carte).retirer(id)
	personnages.erase(id)
	fin_marche.erase(id)
	
# Le client demande à aller sur une case ; le serveur vérifie.
func demander_deplacement(id: int, destination: Vector2i) -> void:
	if not personnages.has(id) or combat_par_joueur.has(id):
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
	actualiser_reapparitions(destination, Time.get_ticks_msec())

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


# Les engagements sont traités sans await sur le fil serveur : un seul
# joueur peut réserver un groupe, même si deux RPC arrivent au même tick.
func disponible(id: int, maintenant: int) -> bool:
	return personnages.has(id) and not combat_par_joueur.has(id) \
		and maintenant >= int(fin_marche.get(id, 0))


func cellules_reservees(i: InstanceCarte) -> Array[Vector2i]:
	var resultat: Array[Vector2i] = []
	resultat.assign(i.cellules_monstres().keys())
	for c: InstanceCombatMMO in combats.values():
		if c.carte == i.carte and c.etat.phase != EtatCombat.Phase.TERMINE:
			resultat.append(c.fanal)
			resultat.append(c.griffe)
			# Tant que la préparation peut être annulée, réserver aussi
			# les positions du groupe qui pourrait revenir.
			if c.etat.phase == EtatCombat.Phase.PLACEMENT:
				for membre in c.groupe.membres:
					resultat.append(membre["cellule"])
	return resultat


func choisir_fanal(i: InstanceCarte, groupe: GroupeMonstres) -> Vector2i:
	var reserves := cellules_reservees(i)
	for p: Personnage in i.personnages.values():
		reserves.append(p.cellule)
	var accessibles := GENERATEUR_GROUPES.composante_accessible(i.carte, i.grille)
	for rayon in [3, 2, 4, 5, 1]:
		for cellule: Vector2i in accessibles:
			if i.grille.distance(cellule, groupe.ancre) != rayon:
				continue
			if cellule in reserves or i.carte.direction_sortie(cellule) != Vector2i.ZERO \
					or i.grille.distance(cellule, i.carte.case_arrivee) < 2:
				continue
			return cellule
	return Vector2i(-1, -1)


func engager(id: int, id_groupe: int) -> String:
	var maintenant := Time.get_ticks_msec()
	if not disponible(id, maintenant):
		return "Personnage indisponible."
	var p: Personnage = personnages[id]
	var i := instance(p.carte)
	var groupe := i.groupes.get(id_groupe) as GroupeMonstres
	if groupe == null:
		return "Ce groupe n'est plus disponible."
	var fanal := choisir_fanal(i, groupe)
	if fanal.x < 0:
		return "Pas de place pour les marqueurs du combat."
	var combat := InstanceCombatMMO.new()
	combat.id = prochain_id_combat
	combat.carte = i.carte
	combat.groupe = groupe
	combat.fanal = fanal
	combat.griffe = groupe.ancre
	if not combat.initialiser(p, maintenant):
		return "Cette carte ne possède pas assez de cases de placement."
	prochain_id_combat += 1
	combats[combat.id] = combat
	groupe.en_pause()
	i.groupes.erase(id_groupe)
	entrer_combat(p, combat)
	return ""


func rejoindre_combat(id: int, id_combat: int) -> String:
	var maintenant := Time.get_ticks_msec()
	if not disponible(id, maintenant):
		return "Personnage indisponible."
	var p: Personnage = personnages[id]
	var c := combats.get(id_combat) as InstanceCombatMMO
	if c == null or c.carte.coordonnees != p.carte or not c.ouvert(maintenant):
		return "Ce combat est déjà lancé, complet ou indisponible."
	if not c.ajouter(p):
		return "Impossible de rejoindre ce combat."
	entrer_combat(p, c)
	return ""


func entrer_combat(p: Personnage, c: InstanceCombatMMO) -> void:
	combat_par_joueur[p.id] = c.id
	instance(p.carte).retirer(p.id)
	fin_marche.erase(p.id)
	personnage_engage.emit(p.carte, p.id)
	rencontres_modifiees.emit(p.carte)
	combat_modifie.emit(c.id)


func action_combat(id: int, id_combat: int, type: String,
		cellule: Vector2i, index_sort: int) -> bool:
	if combat_par_joueur.get(id, 0) != id_combat or not combats.has(id_combat):
		return false
	var c: InstanceCombatMMO = combats[id_combat]
	var avant := c.etat.phase
	if not c.action(id, type, cellule, index_sort, Time.get_ticks_msec()):
		return false
	publier_combat(c, avant, type == "pret")
	return true


func publier_combat(c: InstanceCombatMMO, avant: int, marqueurs: bool = false) -> void:
	if avant == EtatCombat.Phase.PLACEMENT and c.debut >= 0:
		var min_s := 15 * c.groupe.taille
		instance(c.carte.coordonnees).reapparitions[c.groupe.taille] = \
			c.debut + hasard_groupes.randi_range(min_s, min_s + 30) * 1000
	if marqueurs or avant != c.etat.phase:
		rencontres_modifiees.emit(c.carte.coordonnees)
	combat_modifie.emit(c.id)


func quitter_combat(id: int, id_combat: int, revenir: bool = true) -> bool:
	if combat_par_joueur.get(id, 0) != id_combat or not combats.has(id_combat):
		return false
	var c: InstanceCombatMMO = combats[id_combat]
	var p: Personnage = personnages[id]
	var i := instance(p.carte)
	var avant := c.etat.phase
	c.retirer(id, Time.get_ticks_msec())
	combat_par_joueur.erase(id)
	# Prototype : retour avec la fiche de départ, pas encore de gestion
	# des blessures, de la régénération, de l'XP ni du butin persistant.
	if c.joueurs.is_empty():
		if avant == EtatCombat.Phase.PLACEMENT:
			i.groupes[c.groupe.id] = c.groupe
		combats.erase(c.id)
	else:
		if avant == EtatCombat.Phase.PLACEMENT:
			c.demarrer(Time.get_ticks_msec())
		publier_combat(c, avant, true)
	if revenir:
		p.cellule = case_apparition(i, p.cellule)
		i.ajouter(p)
		personnage_revenu.emit(p.carte, id)
		actualiser_reapparitions(i, Time.get_ticks_msec())
	rencontres_modifiees.emit(p.carte)
	return true


func marqueurs_carte(coordonnees: Vector2i) -> Array:
	var resultat := []
	for c: InstanceCombatMMO in combats.values():
		if c.carte.coordonnees == coordonnees and c.etat.phase != EtatCombat.Phase.TERMINE:
			resultat.append(c.marqueurs(Time.get_ticks_msec()))
	return resultat


func actualiser_reapparitions(i: InstanceCarte, maintenant: int) -> void:
	if i.personnages.is_empty() or i.reapparitions.is_empty():
		return
	var modifie := false
	for taille in i.reapparitions.keys():
		if maintenant < i.reapparitions[taille]:
			continue
		var nouveaux := GENERATEUR_GROUPES.generer(i.carte, i.grille, i.personnages,
			bestiaires.get(i.carte.zone, []), hasard_groupes, [taille], cellules_reservees(i))
		if nouveaux.is_empty():
			i.reapparitions[taille] = maintenant + 5000
			continue
		var groupe: GroupeMonstres = nouveaux[0]
		groupe.id = prochain_id_groupe
		prochain_id_groupe += 1
		i.groupes[groupe.id] = groupe
		i.reapparitions.erase(taille)
		modifie = true
	if modifie:
		rencontres_modifiees.emit(i.carte.coordonnees)


func actualiser_combats() -> void:
	var maintenant := Time.get_ticks_msec()
	for c: InstanceCombatMMO in combats.values():
		var avant := c.etat.phase
		if c.actualiser(maintenant):
			publier_combat(c, avant)
	for i: InstanceCarte in instances.values():
		actualiser_reapparitions(i, maintenant)
		if not i.personnages.is_empty() and not i.groupes.is_empty():
			var changements := ERRANCE.actualiser(self, i, maintenant)
			if not changements.is_empty():
				mouvements_groupes.emit(i.carte.coordonnees, changements)
