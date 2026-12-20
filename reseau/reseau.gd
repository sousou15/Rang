extends Node
# Le facteur entre le serveur et les clients (ENet + @rpc).
# Chargé automatiquement (Autoload) sous le nom « Reseau » : il existe
# au même endroit (/root/Reseau) sur toutes les machines, ce qu'exigent
# les @rpc de Godot.
#
# Côté serveur, il transmet les demandes à ServeurMonde et diffuse
# ses décisions aux seuls joueurs de la carte concernée.
# Côté client, il envoie les demandes et relaie les réponses en signaux.

signal bienvenue_recue(fiche: Dictionary, presents: Array)
signal deplacement_recu(carte: Vector2i, id: int, chemin: Array[Vector2i])
signal changement_carte_recu(
	ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i, presents: Array
)
signal joueur_arrive_recu(fiche: Dictionary)
signal joueur_parti_recu(id: int)
signal renommee_recue(carte: Vector2i, id: int, donnees: Dictionary)
signal groupes_recus(carte: Vector2i, groupes: Array)

const PORT := 7777
const MAX_JOUEURS := 32

# --- Côté serveur ---
var serveur_monde: ServeurMonde
# id réseau du joueur -> id de son personnage
var joueurs := {}


func lancer_serveur(dossier_cartes: String, depart := Vector2i.ZERO) -> void:
	serveur_monde = ServeurMonde.new()
	if not serveur_monde.charger_cartes(dossier_cartes, depart):
		serveur_monde = null
		return

	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_server(PORT, MAX_JOUEURS)

	if erreur != OK:
		push_error("Impossible de lancer le serveur (port %d)." % PORT)
		return

	multiplayer.multiplayer_peer = pair
	multiplayer.peer_disconnected.connect(_on_deconnexion)

	serveur_monde.deplacement_valide.connect(_diffuser_deplacement)
	serveur_monde.changement_carte.connect(_diffuser_changement_carte)
	serveur_monde.renommee_modifiee.connect(_diffuser_renommee)

	print("Serveur lancé sur le port %d — %d cartes, départ %s" % [
		PORT, serveur_monde.cartes.size(), depart])


# --- Côté client ---
func rejoindre(adresse: String, nom: String, classe: String) -> void:
	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_client(adresse, PORT)

	if erreur != OK:
		push_error("Impossible de créer la connexion vers %s." % adresse)
		return

	multiplayer.multiplayer_peer = pair
	multiplayer.connection_failed.connect(
		func(): push_error("Serveur introuvable sur %s:%d." % [adresse, PORT])
	)

	await multiplayer.connected_to_server
	connexion.rpc_id(1, nom, classe)


func envoyer_deplacement(destination: Vector2i) -> void:
	demander_deplacement.rpc_id(1, destination)


func envoyer_renommee(categorie: String, choix: String) -> void:
	demander_renommee.rpc_id(1, categorie, choix)


@rpc("any_peer", "reliable")
func demander_renommee(categorie: String, choix: String) -> void:
	if not multiplayer.is_server() or serveur_monde == null:
		return
	var pair := multiplayer.get_remote_sender_id()
	if not joueurs.has(pair):
		return
	serveur_monde.choisir_renommee(joueurs[pair], categorie, choix)


@rpc("authority", "reliable")
func renommee(carte: Vector2i, id: int, donnees: Dictionary) -> void:
	renommee_recue.emit(carte, id, donnees)


func _diffuser_renommee(carte: Vector2i, id: int, donnees: Dictionary) -> void:
	for pair in joueurs_sur_carte(carte):
		renommee.rpc_id(pair, carte, id, donnees)


# =====================================================================
# Messages client -> serveur ("any_peer" : n'importe quel client)
# =====================================================================

@rpc("any_peer", "reliable")
func connexion(nom: String, classe: String) -> void:
	if not multiplayer.is_server():
		return

	var pair := multiplayer.get_remote_sender_id()

	if joueurs.has(pair):
		return

	# Classe inconnue : on refuse et on coupe la connexion.
	if not ClassesJouables.existe(classe):
		print("Connexion refusée : classe inconnue « %s »" % classe)
		multiplayer.multiplayer_peer.disconnect_peer(pair)
		return
	var personnage := serveur_monde.connecter(nom, classe)
	if personnage == null:
		multiplayer.multiplayer_peer.disconnect_peer(pair)
		return
	joueurs[pair] = personnage.id
	print("%s connecté (personnage %d)" % [nom, personnage.id])

	# Au nouveau venu : sa fiche et ceux qui sont déjà là.
	var presents := fiches_sur_carte(personnage.carte, personnage.id)
	bienvenue.rpc_id(pair, personnage.vers_dictionnaire(), presents)
	# Même canal fiable : le client reçoit d'abord sa carte, puis son instantané.
	groupes_carte.rpc_id(pair, personnage.carte,
		serveur_monde.instance(personnage.carte).instantane_groupes())

	# Aux autres joueurs de la carte : quelqu'un arrive.
	for autre in joueurs_sur_carte(personnage.carte):
		if autre != pair:
			joueur_arrive.rpc_id(autre, personnage.vers_dictionnaire())


@rpc("any_peer", "reliable")
func demander_deplacement(destination: Vector2i) -> void:
	if not multiplayer.is_server():
		return

	# On déplace le personnage DE CE JOUEUR, jamais un autre.
	var pair := multiplayer.get_remote_sender_id()

	if not joueurs.has(pair):
		return

	serveur_monde.demander_deplacement(joueurs[pair], destination)


# =====================================================================
# Messages serveur -> client ("authority" : seul le serveur peut envoyer)
# =====================================================================

@rpc("authority", "reliable")
func bienvenue(fiche: Dictionary, presents: Array) -> void:
	bienvenue_recue.emit(fiche, presents)


@rpc("authority", "reliable")
func deplacement(carte: Vector2i, id: int, chemin: Array) -> void:
	var cases: Array[Vector2i] = []
	cases.assign(chemin)
	deplacement_recu.emit(carte, id, cases)


# Envoyé seulement à celui qui change de carte.
@rpc("authority", "reliable")
func changement_carte(
	ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i, presents: Array
) -> void:
	changement_carte_recu.emit(ancienne, nouvelle, cellule, presents)


# Un instantané est nécessaire uniquement à l'entrée sur la carte.
# En phase 2, ce message pourra aussi resynchroniser la carte après un combat.
@rpc("authority", "reliable")
func groupes_carte(carte: Vector2i, groupes: Array) -> void:
	groupes_recus.emit(carte, groupes)


@rpc("authority", "reliable")
func joueur_arrive(fiche: Dictionary) -> void:
	joueur_arrive_recu.emit(fiche)


@rpc("authority", "reliable")
func joueur_parti(id: int) -> void:
	joueur_parti_recu.emit(id)


# =====================================================================
# Diffusion (serveur) : seulement aux joueurs concernés
# =====================================================================

func _diffuser_deplacement(
	carte: Vector2i, id: int, chemin: Array[Vector2i]
) -> void:
	print("Personnage %d va en %s" % [id, chemin[-1]])
	for pair in joueurs_sur_carte(carte):
		deplacement.rpc_id(pair, carte, id, chemin)


func _diffuser_changement_carte(
	id: int, ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i
) -> void:
	print("Personnage %d passe de %s à %s" % [id, ancienne, nouvelle])
	var pair_voyageur := pair_de(id)
	var fiche: Dictionary = serveur_monde.personnages[id].vers_dictionnaire()

	# Ceux de l'ancienne carte le voient partir.
	for pair in joueurs_sur_carte(ancienne):
		joueur_parti.rpc_id(pair, id)

	# Ceux de la nouvelle carte le voient arriver.
	for pair in joueurs_sur_carte(nouvelle):
		if pair != pair_voyageur:
			joueur_arrive.rpc_id(pair, fiche)

	# Le voyageur reçoit sa nouvelle carte et ceux qui y sont déjà.
	changement_carte.rpc_id(
		pair_voyageur, ancienne, nouvelle, cellule,
		fiches_sur_carte(nouvelle, id)
	)
	groupes_carte.rpc_id(pair_voyageur, nouvelle,
		serveur_monde.instance(nouvelle).instantane_groupes())


# Les id réseau des joueurs dont le personnage est sur cette carte.
func joueurs_sur_carte(carte: Vector2i) -> Array[int]:
	var resultat: Array[int] = []
	for pair in joueurs:
		var personnage: Personnage = serveur_monde.personnages[joueurs[pair]]
		if personnage.carte == carte:
			resultat.append(pair)
	return resultat


# Les fiches des personnages d'une carte, sauf celui qu'on exclut.
func fiches_sur_carte(carte: Vector2i, sauf_id: int) -> Array:
	var fiches := []
	for personnage in serveur_monde.instance(carte).personnages.values():
		if personnage.id != sauf_id:
			fiches.append(personnage.vers_dictionnaire())
	return fiches


# L'id réseau du joueur qui contrôle ce personnage.
func pair_de(id: int) -> int:
	for pair in joueurs:
		if joueurs[pair] == id:
			return pair
	return 0


func _on_deconnexion(pair: int) -> void:
	if not joueurs.has(pair):
		return

	var id: int = joueurs[pair]
	var carte: Vector2i = serveur_monde.personnages[id].carte
	print("Personnage %d déconnecté" % id)

	serveur_monde.deconnecter(id)
	joueurs.erase(pair)

	for autre in joueurs_sur_carte(carte):
		joueur_parti.rpc_id(autre, id)
