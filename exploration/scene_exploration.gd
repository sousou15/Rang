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
const VUES_COMBATS := preload("res://exploration/vues_combats.gd")
const CHEMIN_COMBAT := "res://combat_mmo/combat_mmo.tscn"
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
var vues_combats: Node3D
var combat_actuel: SceneCombatMMO
var panneau_fanal: PanelContainer
var texte_fanal: Label
var message_combat: Label
var fin_message := 0
var curseur_combat: ImageTexture
var curseur_actif := false
var connexion_perdue := false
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
	Reseau.mouvements_recus.connect(_on_mouvements)
	Reseau.groupes_recus.connect(_on_groupes_carte)
	Reseau.combats_recus.connect(_on_combats_carte)
	Reseau.combat_recu.connect(_on_combat)
	Reseau.retour_combat_recu.connect(_on_retour_combat)
	Reseau.combat_refuse.connect(_on_combat_refuse)
	multiplayer.server_disconnected.connect(_on_serveur_perdu)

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
	preparer_interface_combat(canvas)


func _process(_delta: float) -> void:
	if hud_exploration == null or personnage == null or carte == null:
		return
	var vue := vues.get(personnage.id) as EntiteVue
	if vue != null:
		# Position interpolée réelle, pas la case d'arrivée déjà validée.
		hud_exploration.situer(carte, vue.position)
	actualiser_survol()
	if message_combat != null and not connexion_perdue and Time.get_ticks_msec() >= fin_message:
		message_combat.hide()


# Construit le décor et le plateau d'une carte, en retirant l'ancienne.
func afficher_carte(p_carte: CarteMonde) -> void:
	if vues_combats == null:
		vues_combats = VUES_COMBATS.new()
		vues_combats.name = "MarqueursCombats"
		add_child(vues_combats)
	else:
		vues_combats.vider()
	if vues_groupes == null:
		vues_groupes = VUES_GROUPES.new()
		vues_groupes.name = "GroupesMonstres"
		add_child(vues_groupes)
	else:
		vues_groupes.vider()
	if hud_exploration != null:
		hud_exploration.masquer_survol()
	retirer_decor()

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


func retirer_decor() -> void:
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
	if personnage == null or connexion_perdue or is_instance_valid(combat_actuel) \
			or en_transition or en_marche.get(personnage.id, false):
		return
	if hud_exploration != null and hud_exploration.fenetre_ouverte():
		return

	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		var marqueur: Dictionary = vues_combats.survoler(event.position, camera)
		if not marqueur.is_empty():
			if marqueur["allie"]:
				Reseau.envoyer_rejoindre_combat(marqueur["id"])
			get_viewport().set_input_as_handled()
			return
		var monstre := groupe_survole(event.position)
		if not monstre.is_empty():
			Reseau.envoyer_engager(monstre["id"])
			get_viewport().set_input_as_handled()
			return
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
func _on_mouvements(coordonnees: Vector2i, changements: Array, recu := -1) -> void:
	if en_transition:
		if coordonnees == carte_suivante:
			en_attente.append(_on_mouvements.bind(coordonnees, changements, Time.get_ticks_msec()))
		return
	if carte != null and coordonnees == carte.coordonnees and vues_groupes != null:
		vues_groupes.appliquer(grille, changements, recu)


func _on_groupes_carte(coordonnees: Vector2i, groupes: Array, recu := -1) -> void:
	if en_transition:
		if coordonnees == carte_suivante:
			en_attente.append(_on_groupes_carte.bind(coordonnees, groupes, Time.get_ticks_msec()))
		return
	if carte == null or coordonnees != carte.coordonnees or vues_groupes == null:
		return
	vues_groupes.afficher(carte, grille, groupes, recu)



func groupe_survole(souris: Vector2) -> Dictionary:
	if vues_groupes == null:
		return {}
	var monstre: Dictionary = vues_groupes.monstre_survole(souris, camera)
	if monstre.is_empty():
		return {}
	var id := joueur_survole(souris)
	if vues.has(id) and camera.global_position.distance_squared_to(vues[id].global_position) < monstre["distance"]:
		return {}
	return monstre


func actualiser_survol() -> void:
	panneau_fanal.hide()
	if connexion_perdue or en_transition or hud_exploration.fenetre_ouverte() \
			or get_viewport().gui_get_hovered_control() != null:
		hud_exploration.masquer_survol()
		changer_curseur(false)
		return
	var souris := get_viewport().get_mouse_position()
	var marqueur: Dictionary = vues_combats.survoler(souris, camera)
	if not marqueur.is_empty():
		var d: Dictionary = vues_combats.combats[marqueur["id"]]
		if marqueur["allie"]:
			hud_exploration.masquer_survol()
			afficher_fanal(d, marqueur["tete"])
			changer_curseur(d["ouvert"])
		else:
			hud_exploration.afficher_survol_groupe(d["groupe"], marqueur["tete"])
			changer_curseur(false)
		return
	var monstre := groupe_survole(souris)
	changer_curseur(not monstre.is_empty())
	if not monstre.is_empty():
		hud_exploration.afficher_survol_groupe(vues_groupes.groupes[monstre["id"]], monstre["tete"])
		return
	var id := joueur_survole(souris)
	if id < 0 or not fiches_presentes.has(id):
		hud_exploration.masquer_survol()
		return
	var vue: EntiteVue = vues[id]
	var tete := camera.unproject_position(vue.global_position + Vector3.UP * float(dimensions_survol[id]))
	hud_exploration.afficher_survol(fiches_presentes[id], tete)


func preparer_interface_combat(canvas: CanvasLayer) -> void:
	panneau_fanal = PanelContainer.new()
	panneau_fanal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#251d2eea")
	style.border_color = Color("#b68c55")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	panneau_fanal.add_theme_stylebox_override("panel", style)
	texte_fanal = Label.new()
	texte_fanal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texte_fanal.add_theme_color_override("font_color", Color("#d5f9e8"))
	panneau_fanal.add_child(texte_fanal)
	canvas.add_child(panneau_fanal)
	panneau_fanal.hide()
	message_combat = Label.new()
	message_combat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_combat.add_theme_color_override("font_color", Color("#ffe4bb"))
	message_combat.add_theme_color_override("font_shadow_color", Color.BLACK)
	message_combat.add_theme_constant_override("shadow_offset_x", 2)
	message_combat.add_theme_constant_override("shadow_offset_y", 2)
	message_combat.position = Vector2(18, 30)
	canvas.add_child(message_combat)
	message_combat.hide()
	# Épées croisées en cuivre, dessin original pour le curseur seulement.
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='40' height='40' viewBox='0 0 40 40'><g stroke='#291c28' stroke-width='2' stroke-linejoin='round'><path fill='#e8ca85' d='M4 3l8 3 19 22-4 4L5 12z'/><path fill='#e8ca85' d='M36 3l-8 3L9 28l4 4 22-20z'/><path fill='#a36b36' d='M23 27l4-4 10 10-4 4zM17 27l-4-4L3 33l4 4z'/><path fill='#efb85b' d='M19 30l11-11 3 3-11 11zM21 30L10 19l-3 3 11 11z'/></g></svg>"
	var image := Image.new()
	if image.load_svg_from_string(svg) == OK:
		curseur_combat = ImageTexture.create_from_image(image)


func changer_curseur(combat: bool) -> void:
	if curseur_actif == combat:
		return
	curseur_actif = combat
	if DisplayServer.get_name() != "headless":
		Input.set_custom_mouse_cursor(curseur_combat if combat else null,
			Input.CURSOR_ARROW, Vector2(20, 20) if combat else Vector2.ZERO)


func afficher_fanal(d: Dictionary, tete: Vector2) -> void:
	var lignes := PackedStringArray()
	lignes.append("Fanal • %d/%d joueurs" % [d["joueurs"].size(), d["capacite"]])
	for p in d["joueurs"]:
		lignes.append("%s — Niv. %d%s" % [p["nom"], p["niveau"],
			" ✓" if p["pret"] and d["phase"] == EtatCombat.Phase.PLACEMENT else ""])
	lignes.append("Cliquer pour rejoindre" if d["ouvert"] else (
		"Préparation complète" if d["phase"] == EtatCombat.Phase.PLACEMENT else "Combat en cours"))
	texte_fanal.text = "\n".join(lignes)
	panneau_fanal.reset_size()
	panneau_fanal.size = panneau_fanal.get_combined_minimum_size()
	var taille := panneau_fanal.size
	var limites := get_viewport().get_visible_rect().size
	panneau_fanal.position = Vector2(clampf(tete.x - taille.x / 2.0, 4, maxf(4, limites.x - taille.x - 4)),
		maxf(4, tete.y - taille.y - 8))
	panneau_fanal.show()


func _on_combats_carte(coordonnees: Vector2i, donnees: Array) -> void:
	if en_transition:
		if coordonnees == carte_suivante:
			en_attente.append(_on_combats_carte.bind(coordonnees, donnees))
		return
	if carte != null and coordonnees == carte.coordonnees and vues_combats != null:
		vues_combats.afficher(grille, donnees)


func _on_combat(d: Dictionary) -> void:
	if personnage == null or d["carte"] != personnage.carte:
		return
	if is_instance_valid(combat_actuel):
		combat_actuel.appliquer_instantane(d)
		return
	var contient := false
	for fiche in d["participants"]:
		if fiche["id"] == personnage.id:
			contient = true
			break
	if not contient:
		return
	changer_curseur(false)
	hud_exploration.masquer_survol()
	panneau_fanal.hide()
	var canvas: CanvasLayer = hud_exploration.get_parent()
	canvas.hide()
	canvas.process_mode = Node.PROCESS_MODE_DISABLED
	hide()
	set_process(false)
	set_process_unhandled_input(false)
	process_mode = Node.PROCESS_MODE_DISABLED
	# Le client n'a pas besoin de conserver une deuxième carte 3D cachée.
	vues_groupes.vider()
	vues_combats.vider()
	for id in vues.keys():
		retirer_vue(id)
	retirer_decor()
	var scene := load(CHEMIN_COMBAT) as PackedScene
	combat_actuel = scene.instantiate()
	combat_actuel.configurer(carte, d, personnage.id)
	get_parent().add_child(combat_actuel)
	get_window().title = "Rang - %s | Combat %d" % [nom_joueur, d["id"]]


func _on_retour_combat(fiche: Dictionary, presents: Array) -> void:
	if is_instance_valid(combat_actuel):
		combat_actuel.hide()
		combat_actuel.get_node("CanvasLayer").hide()
		if is_instance_valid(combat_actuel.resultats_combat):
			combat_actuel.resultats_combat.hide()
		combat_actuel.process_mode = Node.PROCESS_MODE_DISABLED
		combat_actuel.queue_free()
		combat_actuel = null
	# Conserver l'objet Personnage utilisé par le HUD et ses menus.
	var retour := Personnage.depuis_dictionnaire(fiche)
	for cle in ["carte", "cellule", "pv", "pv_max", "pa", "pa_max", "pm", "pm_max", "caracteristiques"]:
		personnage.set(cle, retour.get(cle))
	personnage.actualiser_renommee(fiche.get("renommee", {}))
	for id in vues.keys():
		retirer_vue(id)
	en_marche.clear()
	en_transition = false
	en_attente.clear()
	afficher_carte(cartes[personnage.carte])
	ajouter_vue(personnage)
	ajouter_presents(presents)
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	camera.make_current()
	var canvas: CanvasLayer = hud_exploration.get_parent()
	canvas.process_mode = Node.PROCESS_MODE_INHERIT
	canvas.show()
	hud_exploration.actualiser_renommee()
	set_process(true)
	set_process_unhandled_input(true)


func _on_combat_refuse(message: String) -> void:
	if is_instance_valid(combat_actuel):
		combat_actuel.afficher_refus(message)
	elif message_combat != null:
		message_combat.text = message
		message_combat.show()
		fin_message = Time.get_ticks_msec() + 2500


func _on_serveur_perdu() -> void:
	connexion_perdue = true
	changer_curseur(false)
	if is_instance_valid(combat_actuel):
		combat_actuel.signaler_deconnexion()
	else:
		_on_combat_refuse("Serveur déconnecté. Relance le client.")


func _exit_tree() -> void:
	changer_curseur(false)
