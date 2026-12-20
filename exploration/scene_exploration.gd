class_name SceneExploration
extends Node3D
# Le client d'exploration : il affiche la carte où se trouve le joueur
# et les autres joueurs présents, envoie ses demandes au serveur par le
# réseau, et anime ce que le serveur valide. Lancée avec l'argument
# --serveur, la même scène démarre le serveur à la place.

# Même registre généré que l'Atlas. Pas de doublon avec les anciens plans.
const DOSSIER_CARTES := "res://donnees/cartes_generees"
# Provisoire ; remplacé plus tard par la position sauvegardée du personnage.
const CARTE_DEPART := Vector2i(2, 0)
const VUES_GROUPES := preload("res://exploration/vues_groupes.gd")
const HUD_EXPLORATION := preload("res://ui/exploration/hud_exploration.gd")

@export var nom_joueur := "Youssef"
# Identifiant de la classe (voir ClassesJouables)
@export var classe_joueur := "flambeur"
@export var adresse_serveur := "127.0.0.1"

@onready var camera: Camera3D = $Camera3D

# Le client a ses propres fichiers de cartes : coordonnées -> CarteMonde
var cartes := {}
# Notre fiche, reçue du serveur (vide tant qu'on n'est pas connecté)
var personnage: Personnage
var carte: CarteMonde
var grille: Grille
var decor: Decor
var plateau: Plateau
var decor_naturel: DecorCarteRang
var hud_exploration: Control
var vues_groupes: Node3D
# id du personnage -> son modèle 3D (nous ET les autres joueurs)
var vues := {}
# Données et dimensions de survol des personnages présents.
var fiches_presentes := {}
var dimensions_survol := {}
# id des personnages en train de marcher
var en_marche := {}
# Pendant un changement de carte : la carte où l'on va, et les messages
# qui la concernent, mis de côté pour être rejoués à l'arrivée.
var en_transition := false
var carte_suivante := Vector2i.ZERO
var en_attente: Array[Callable] = []

func _ready():
	if est_serveur():
		get_window().title = "Rang - serveur"
		Reseau.lancer_serveur(DOSSIER_CARTES, CARTE_DEPART)
		return

	var nom := argument("--nom=")
	if not nom.is_empty():
		nom_joueur = nom
	var adresse := argument("--adresse=")
	if not adresse.is_empty():
		adresse_serveur = adresse

	get_window().title = "Rang - %s" % nom_joueur
	cartes = CarteMonde.charger_dossier(DOSSIER_CARTES)
	if not cartes.has(CARTE_DEPART):
		push_error("Carte Picolor 01 manquante : générer les ressources du monde.")
		return

	Reseau.bienvenue_recue.connect(_on_bienvenue)
	Reseau.deplacement_recu.connect(_on_deplacement_valide)
	Reseau.changement_carte_recu.connect(_on_changement_carte)
	Reseau.joueur_arrive_recu.connect(_on_joueur_arrive)
	Reseau.joueur_parti_recu.connect(_on_joueur_parti)
	Reseau.renommee_recue.connect(_on_renommee)
	Reseau.groupes_recus.connect(_on_groupes_carte)

	Reseau.rejoindre(adresse_serveur, nom_joueur, classe_joueur)


func est_serveur() -> bool:
	return (
		"--serveur" in OS.get_cmdline_args()
		or "--serveur" in OS.get_cmdline_user_args()
	)


# Valeur d'un argument de lancement, ex. argument("--nom=") -> "Sarah"
# pour --nom=Sarah. Vide s'il n'y est pas.
func argument(prefixe: String) -> String:
	for arg in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if arg.begins_with(prefixe):
			return arg.trim_prefix(prefixe)
	return ""


# Le serveur a accepté notre connexion : notre fiche et les présents.
func _on_bienvenue(fiche: Dictionary, presents: Array) -> void:
	personnage = Personnage.depuis_dictionnaire(fiche)
	if not cartes.has(personnage.carte):
		push_error("Carte reçue du serveur inconnue : %s. Synchroniser les ressources." % personnage.carte)
		personnage = null
		return
	afficher_carte(cartes[personnage.carte])
	ajouter_vue(personnage)
	ajouter_presents(presents)
	var canvas := CanvasLayer.new()
	canvas.name = "InterfaceExploration"
	add_child(canvas)
	hud_exploration = HUD_EXPLORATION.new()
	canvas.add_child(hud_exploration)
	hud_exploration.initialiser(personnage, cartes)
	hud_exploration.choix_renommee_demande.connect(Reseau.envoyer_renommee)


func _process(_delta: float) -> void:
	if hud_exploration == null or personnage == null or carte == null:
		return
	var vue := vues.get(personnage.id) as EntiteVue
	if vue != null:
		# Position interpolée réelle, pas la case d'arrivée déjà validée.
		hud_exploration.situer(carte, vue.position)
	actualiser_survol()


# Construit le décor et le plateau d'une carte, en retirant l'ancienne.
func afficher_carte(p_carte: CarteMonde) -> void:
	if vues_groupes == null:
		vues_groupes = VUES_GROUPES.new()
		vues_groupes.name = "GroupesMonstres"
		add_child(vues_groupes)
	else:
		vues_groupes.vider()
	if hud_exploration != null:
		hud_exploration.masquer_survol()
	if is_instance_valid(plateau):
		plateau.hide()
		plateau.queue_free()
		plateau = null
	if is_instance_valid(decor):
		# L'ancien fond est attaché à la caméra.
		if is_instance_valid(decor.fond_3d):
			decor.fond_3d.hide()
		decor.queue_free()
		decor = null
	if is_instance_valid(decor_naturel):
		decor_naturel.hide()
		decor_naturel.queue_free()
		decor_naturel = null

	carte = p_carte
	get_window().title = "Rang - %s | %s %s" % [nom_joueur, carte.nom, carte.coordonnees]
	grille = Grille.new(carte)
	if not carte.scene_decor.is_empty() and ResourceLoader.exists(carte.scene_decor, "PackedScene"):
		var scene := load(carte.scene_decor) as PackedScene
		if scene != null:
			var instance := scene.instantiate()
			if instance is DecorCarteRang:
				decor_naturel = instance as DecorCarteRang
				# Le décor utilise le même plan que le serveur et le déplacement.
				decor_naturel.carte = carte
				if decor_naturel.has_method("configurer_sorties_monde"):
					decor_naturel.call("configurer_sorties_monde", carte.directions_accessibles(cartes))
				add_child(decor_naturel)
				decor_naturel.cadrer_camera(camera)
				decor_naturel.regler_lumiere($DirectionalLight3D)
				decor_naturel.changer_mode(false)
				return
			instance.free()
	# Les deux cartes historiques de Rangi gardent leur rendu original.
	camera.position = Vector3(8, 8, 8)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.h_offset = 0.0
	$DirectionalLight3D.rotation_degrees = Vector3(-45, 0, 0)
	$DirectionalLight3D.light_color = Color.WHITE
	$DirectionalLight3D.light_energy = 1.0
	$DirectionalLight3D.shadow_enabled = false
	decor = Decor.new()
	add_child(decor)
	decor.preparer(camera, carte.image)
	plateau = Plateau.new()
	plateau.construire(grille)
	add_child(plateau)


func ajouter_vue(p_personnage: Personnage) -> void:
	var classe := ClassesJouables.charger(p_personnage.classe)
	var vue := classe.creer_vue()
	vue.position = grille.cellule_vers_position(p_personnage.cellule)
	add_child(vue)
	vue.jouer_repos([])
	vues[p_personnage.id] = vue
	fiches_presentes[p_personnage.id] = p_personnage
	# Une fois par modèle, pas de parcours des maillages à chaque image.
	dimensions_survol[p_personnage.id] = maxf(0.5, vue.hauteur())


func ajouter_presents(fiches: Array) -> void:
	for fiche in fiches:
		if not vues.has(fiche["id"]):
			ajouter_vue(Personnage.depuis_dictionnaire(fiche))


func retirer_vue(id: int) -> void:
	if vues.has(id):
		vues[id].hide()
		vues[id].queue_free()
		vues.erase(id)
	en_marche.erase(id)
	fiches_presentes.erase(id)
	dimensions_survol.erase(id)
	if hud_exploration != null and hud_exploration.dernier_survol == id:
		hud_exploration.masquer_survol()


func _unhandled_input(event):
	if personnage == null or en_transition or en_marche.get(personnage.id, false):
		return
	if hud_exploration != null and hud_exploration.fenetre_ouverte():
		return

	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		Reseau.envoyer_deplacement(clic_vers_cellule(event.position))


# Le serveur a accepté un déplacement sur une carte (le nôtre ou un autre).
func _on_deplacement_valide(
	p_carte: Vector2i,
	id: int,
	chemin: Array[Vector2i]
) -> void:
	if en_transition and p_carte == carte_suivante:
		en_attente.append(_on_deplacement_valide.bind(p_carte, id, chemin))
		return
	if carte == null or p_carte != carte.coordonnees or not vues.has(id) or chemin.size() < 2:
		return

	var vue: EntiteVue = vues[id]

	if id == personnage.id:
		personnage.cellule = chemin[-1]

	en_marche[id] = true
	vue.jouer_marche()
	# Un seul tween linéaire : pas de pause entre les segments et pas
	# de changement de vitesse sur les diagonales. Le serveur a déjà
	# validé tous les raccourcis et calcule les mêmes durées.
	var tween := vue.create_tween().set_trans(Tween.TRANS_LINEAR)
	for i in range(1, chemin.size()):
		tween.tween_callback(vue.regarder.bind(chemin[i] - chemin[i - 1]))
		tween.tween_property(
			vue,
			"position",
			grille.cellule_vers_position(chemin[i]),
			ServeurMonde.duree_segment(chemin[i - 1], chemin[i])
		)
	await tween.finished

	if not is_instance_valid(vue):
		return
	vue.jouer_repos([])
	en_marche[id] = false


# Un autre joueur arrive sur notre carte.
func _on_joueur_arrive(fiche: Dictionary) -> void:
	if en_transition and fiche["carte"] == carte_suivante:
		en_attente.append(_on_joueur_arrive.bind(fiche))
		return
	if personnage == null or fiche["carte"] != carte.coordonnees:
		return
	ajouter_presents([fiche])


# Un autre joueur quitte notre carte (changement de carte ou déconnexion).
func _on_joueur_parti(id: int) -> void:
	if en_transition:
		en_attente.append(_on_joueur_parti.bind(id))
		return
	# On le laisse finir sa marche jusqu'au bord avant de le retirer.
	while en_marche.get(id, false):
		await get_tree().process_frame
	retirer_vue(id)


# Nous changeons de carte : le serveur envoie la nouvelle carte,
# notre case d'arrivée et les joueurs déjà présents.
func _on_changement_carte(
	_ancienne: Vector2i,
	nouvelle: Vector2i,
	cellule: Vector2i,
	presents: Array
) -> void:
	if personnage == null or not cartes.has(nouvelle):
		push_error("Transition impossible : carte inconnue %s." % nouvelle)
		return
	en_transition = true
	carte_suivante = nouvelle
	# On laisse d'abord finir notre marche jusqu'à la case de sortie.
	while en_marche.get(personnage.id, false):
		await get_tree().process_frame

	# On retire les joueurs de l'ancienne carte (tous sauf nous).
	for id in vues.keys():
		if id != personnage.id:
			retirer_vue(id)

	personnage.carte = nouvelle
	personnage.cellule = cellule
	afficher_carte(cartes[nouvelle])
	vues[personnage.id].position = grille.cellule_vers_position(cellule)
	ajouter_presents(presents)
	# Arrivés : on rejoue dans l'ordre ce qui s'est passé entre-temps.
	en_transition = false
	var messages := en_attente.duplicate()
	en_attente.clear()
	for message in messages:
		message.call()

func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return grille.position_vers_cellule(point)


# Réponse autoritaire ; les messages de la nouvelle carte attendent la fin
# de l'animation de transition comme les déplacements et les arrivées.
func _on_renommee(coordonnees: Vector2i, id: int, donnees: Dictionary) -> void:
	if en_transition and coordonnees == carte_suivante:
		en_attente.append(_on_renommee.bind(coordonnees, id, donnees))
		return
	if carte == null or coordonnees != carte.coordonnees or not fiches_presentes.has(id):
		return
	var fiche: Personnage = fiches_presentes[id]
	fiche.actualiser_renommee(donnees)
	if personnage != null and id == personnage.id and hud_exploration != null:
		hud_exploration.actualiser_renommee()


# Rectangle de survol projeté depuis le volume du personnage. Le plus
# proche de la caméra l'emporte lorsque deux silhouettes se superposent.
func joueur_survole(souris: Vector2) -> int:
	var meilleur := -1
	var distance := INF
	for id in vues:
		var vue: EntiteVue = vues[id]
		if not vue.is_visible_in_tree() or camera.is_position_behind(vue.global_position):
			continue
		var hauteur: float = dimensions_survol[id]
		var pieds := camera.unproject_position(vue.global_position)
		var tete := camera.unproject_position(vue.global_position + Vector3.UP * hauteur)
		var centre := (pieds + tete) * 0.5
		var h := maxf(absf(pieds.y - tete.y), 16.0)
		var largeur := maxf(h * 0.68, 22.0)
		var rectangle := Rect2(centre - Vector2(largeur, h + 8.0) * 0.5, Vector2(largeur, h + 8.0))
		if rectangle.has_point(souris):
			var profondeur := camera.global_position.distance_squared_to(vue.global_position)
			if profondeur < distance:
				distance = profondeur
				meilleur = id
	return meilleur


# Autorité serveur. Le changement de carte peut être temporisé par la
# marche jusqu'au bord : mettre l'instantané en attente, comme les joueurs.
func _on_groupes_carte(coordonnees: Vector2i, groupes: Array) -> void:
	if en_transition:
		if coordonnees == carte_suivante:
			en_attente.append(_on_groupes_carte.bind(coordonnees, groupes))
		return
	if carte == null or coordonnees != carte.coordonnees or vues_groupes == null:
		return
	vues_groupes.afficher(carte, grille, groupes)


func actualiser_survol() -> void:
	if en_transition or hud_exploration.fenetre_ouverte() \
			or get_viewport().gui_get_hovered_control() != null:
		hud_exploration.masquer_survol()
		return
	var souris := get_viewport().get_mouse_position()
	var id := joueur_survole(souris)
	if vues_groupes != null:
		var monstre: Dictionary = vues_groupes.monstre_survole(souris, camera)
		if not monstre.is_empty():
			var distance_joueur := INF
			if vues.has(id):
				distance_joueur = camera.global_position.distance_squared_to(vues[id].global_position)
			if monstre["distance"] <= distance_joueur:
				hud_exploration.afficher_survol_groupe(
					vues_groupes.groupes[monstre["id"]], monstre["tete"])
				return
	if id < 0 or not fiches_presentes.has(id):
		hud_exploration.masquer_survol()
		return
	var vue: EntiteVue = vues[id]
	var tete := camera.unproject_position(vue.global_position + Vector3.UP * float(dimensions_survol[id]))
	hud_exploration.afficher_survol(fiches_presentes[id], tete)
