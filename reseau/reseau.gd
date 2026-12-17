extends Node
# Le facteur entre le serveur et les clients (ENet + @rpc).
# Chargé automatiquement (Autoload) sous le nom « Reseau » : il existe
# au même endroit (/root/Reseau) sur toutes les machines, ce qu'exigent
# les @rpc de Godot.
#
# Côté serveur, il transmet les demandes à ServeurMonde et diffuse
# ses décisions aux seuls joueurs de la carte concernée.
# Côté client, il envoie les demandes et relaie les réponses en signaux.

signal bienvenue_recue(fiche: Dictionary)
signal deplacement_recu(carte: Vector2i, id: int, chemin: Array[Vector2i])
signal changement_carte_recu(
	id: int, ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i
)

const PORT := 7777
const MAX_JOUEURS := 32

# --- Côté serveur ---
var serveur_monde: ServeurMonde
# id réseau du joueur -> id de son personnage
var joueurs := {}


func lancer_serveur(dossier_cartes: String) -> void:
	var pair := ENetMultiplayerPeer.new()
	var erreur := pair.create_server(PORT, MAX_JOUEURS)

	if erreur != OK:
		push_error("Impossible de lancer le serveur (port %d)." % PORT)
		return

	multiplayer.multiplayer_peer = pair
	multiplayer.peer_disconnected.connect(_on_deconnexion)

	serveur_monde = ServeurMonde.new()
	serveur_monde.charger_cartes(dossier_cartes)
	serveur_monde.deplacement_valide.connect(_diffuser_deplacement)
	serveur_monde.changement_carte.connect(_diffuser_changement_carte)

	print("Serveur lancé sur le port %d" % PORT)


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

	var personnage := serveur_monde.connecter(nom, classe)
	joueurs[pair] = personnage.id
	print("%s connecté (personnage %d)" % [nom, personnage.id])

	bienvenue.rpc_id(pair, personnage.vers_dictionnaire())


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
func bienvenue(fiche: Dictionary) -> void:
	bienvenue_recue.emit(fiche)


@rpc("authority", "reliable")
func deplacement(carte: Vector2i, id: int, chemin: Array) -> void:
	var cases: Array[Vector2i] = []
	cases.assign(chemin)
	deplacement_recu.emit(carte, id, cases)


@rpc("authority", "reliable")
func changement_carte(
	id: int, ancienne: Vector2i, nouvelle: Vector2i, cellule: Vector2i
) -> void:
	changement_carte_recu.emit(id, ancienne, nouvelle, cellule)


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
	# Ceux qui le voient partir et ceux qui le voient arriver.
	var destinataires := joueurs_sur_carte(ancienne)
	for pair in joueurs_sur_carte(nouvelle):
		if pair not in destinataires:
			destinataires.append(pair)

	for pair in destinataires:
		changement_carte.rpc_id(pair, id, ancienne, nouvelle, cellule)


# Les id réseau des joueurs dont le personnage est sur cette carte.
func joueurs_sur_carte(carte: Vector2i) -> Array[int]:
	var resultat: Array[int] = []
	for pair in joueurs:
		var personnage: Personnage = serveur_monde.personnages[joueurs[pair]]
		if personnage.carte == carte:
			resultat.append(pair)
	return resultat


func _on_deconnexion(pair: int) -> void:
	if not joueurs.has(pair):
		return
	print("Personnage %d déconnecté" % joueurs[pair])
	serveur_monde.deconnecter(joueurs[pair])
	joueurs.erase(pair)
