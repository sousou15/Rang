class_name SceneCombat
extends Node3D

const DUREE_TOUR := 100.0

@export var composition: CompositionCombat
@export_range(1.0, 120.0, 1.0) var duree_placement := 30.0

@onready var camera: Camera3D = $Camera3D
@onready var bouton_fin_tour: BoutonFinTour = $CanvasLayer/BoutonFinTour
@onready var hud: Hud = $CanvasLayer/Hud
@onready var barre_sorts: BarreSorts = $CanvasLayer/BarreSorts
@onready var timeline: Timeline = $CanvasLayer/Timeline
@onready var compteur_tours: Label = $CanvasLayer/CompteurTours
@onready var cadre_hud: CadreHud = $CanvasLayer/CadreHud

var carte: Carte
var grille: Grille
var joueur_local: Entite
var etat: EtatCombat

var sorts_joueur: Array[Sort] = []
var noeuds := {}
var socles := Socles.new()
var portraits := {}
var definitions_participants: Dictionary = {}
var resultats_combat: ResultatsCombat
var infos_survol: InfosSurvol
var decor := Decor.new()
var decor_naturel: DecorCarteRang
var pilote_ia := PiloteIa.new()
var animations := AnimationsCombat.new()
var controleur := ControleurJoueur.new()
var temps_restant := DUREE_TOUR
var plateau := Plateau.new()

var affichage_coups: AffichageCoups
var vue_zones := ZonesPersistantesVue.new()
var temps_placement := 30.0
var debut_combat_ms := -1
var fin_combat_ms := -1
var marqueurs_prets := MarqueursPrets.new()


func _ready():
	if not initialiser_combat():
		set_process(false)
		set_process_unhandled_input(false)
		return
	var carte_monde := carte as CarteMonde
	if carte_monde != null and not carte_monde.scene_decor.is_empty():
		if ResourceLoader.exists(carte_monde.scene_decor, "PackedScene"):
			var scene := load(carte_monde.scene_decor) as PackedScene
			if scene != null:
				var instance := scene.instantiate()
				if instance is DecorCarteRang:
					decor_naturel = instance as DecorCarteRang
					add_child(decor_naturel)
					decor_naturel.cadrer_camera(camera, true)
					decor_naturel.regler_lumiere($DirectionalLight3D)
					decor_naturel.changer_mode(true)
				else:
					instance.free()
	if decor_naturel == null:
		add_child(decor)
		decor.preparer(camera)
	else:
		decor.free()
	plateau.construire(grille, decor_naturel != null)
	add_child(plateau)
	add_child(socles)
	add_child(pilote_ia)
	pilote_ia.preparer(etat, deplacer_entite_active, actualiser_apres_action)
	add_child(animations)
	animations.preparer(grille, noeuds, socles, plateau)
	for entite in noeuds:
		var vue: EntiteVue = noeuds[entite]
		animations.placer(entite)
		add_child(vue, true)
		socles.ajouter(entite)
	affichage_coups = AffichageCoups.new(camera, noeuds)
	$CanvasLayer.add_child(affichage_coups)
	etat.coups_infliges.connect(affichage_coups.afficher)
	etat.deplacement_force.connect(animations.memoriser_deplacement_force)
	bouton_fin_tour.fin_demandee.connect(_on_fin_de_tour)
	compteur_tours.add_theme_font_size_override("font_size", 20)
	compteur_tours.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16
	)
	compteur_tours.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	barre_sorts.afficher_sorts(sorts_joueur)
	barre_sorts.sort_clique.connect(controleur.sort_clique)
	cadre_hud.ranger([bouton_fin_tour, hud, barre_sorts])
	barre_sorts.initialiser_infobulle($CanvasLayer)
	timeline.initialiser_infobulle($CanvasLayer)
	add_child(vue_zones)
	$CanvasLayer.add_child(marqueurs_prets)
	infos_survol = InfosSurvol.new($CanvasLayer, camera, noeuds, cadre_hud)
	add_child(controleur)
	controleur.preparer(self)
	# Tous les combattants contrôlés par une IA sont prêts.
	for entite in etat.entites:
		if entite.ia != null:
			etat.definir_pret(entite, true)

	rafraichir()


func _process(delta):
	socles.suivre(noeuds)

	marqueurs_prets.actualiser(
		etat,
		camera,
		noeuds,
		delta
	)

	# PHASE DE PLACEMENT
	if etat.phase == EtatCombat.Phase.PLACEMENT:
		temps_placement = maxf(
			0.0,
			temps_placement - delta
		)

		bouton_fin_tour.mettre_a_jour_placement(
			temps_placement,
			duree_placement,
			etat.est_pret(joueur_local)
		)

		if temps_placement <= 0.0:
			demarrer_combat(true)
			return

		controleur.actualiser_survol()
		return

	# COMBAT TERMINE
	if etat.combat_termine():
		bouton_fin_tour.mettre_a_jour(
			0.0,
			DUREE_TOUR,
			false,
			""
		)

		bouton_fin_tour.tooltip_text = (
			"Combat terminé"
		)

		controleur.actualiser_survol()
		return

	# COMBAT EN COURS
	if tour_du_joueur():
		temps_restant = maxf(
			0.0,
			temps_restant - delta
		)

		if temps_restant <= 0.0:
			_on_fin_de_tour()

			if etat.combat_termine():
				return

	bouton_fin_tour.mettre_a_jour(
		temps_restant,
		DUREE_TOUR,
		tour_du_joueur(),
		etat.entite_active().nom
	)

	controleur.actualiser_survol()


func tour_du_joueur() -> bool:
	if etat == null:
		return false

	if etat.phase != EtatCombat.Phase.COMBAT:
		return false

	if etat.combat_termine():
		return false

	return etat.entite_active() == joueur_local


func deplacer_entite_active(
	destination: Vector2i
) -> void:
	var entite := etat.entite_active()

	if entite == null or etat.combat_termine():
		return

	var chemin := etat.chemin_deplacement(
		entite,
		destination
	)

	if chemin.size() < 2:
		return

	var joueur := entite == joueur_local

	animations.en_mouvement = true

	plateau.effacer()
	infos_survol.masquer()

	for i in range(1, chemin.size()):
		if etat.combat_termine():
			break

		if etat.entite_active() != entite:
			break

		if entite.pv <= 0:
			break

		var depart := entite.cellule
		var arrivee := chemin[i]

		if grille.distance(depart, arrivee) != 1:
			break

		if not etat.cellule_libre(arrivee):
			break

		var cout := etat.cout_pas(
			entite,
			depart,
			arrivee
		)

		if entite.pm < cout:
			break

		await animations.animer_pas(entite, arrivee)

		# Résoudre le déplacement et ses effets.
		if not etat.deplacer_un_pas(entite, arrivee):
			animations.placer(entite)
			break

		await animations.animer_deplacements_forces()

		animations.en_mouvement = true

		animations.retirer_morts(etat.entites)

		vue_zones.actualiser(
			etat,
			joueur_local.equipe
		)

		hud.afficher(joueur_local)

		if entite.pv <= 0:
			break

		# Un piège a interrompu le trajet
		# avec un déplacement forcé.
		if entite.cellule != arrivee:
			break

	animations.en_mouvement = false

	rafraichir()

	if (
		joueur
		and not etat.combat_termine()
		and not tour_du_joueur()
	):
		await jouer_tours_ia()


func _on_fin_de_tour():
	if animations.en_mouvement or etat == null:
		return

	# Pendant le placement, le bouton et F1
	# modifient le statut prêt.
	if etat.phase == EtatCombat.Phase.PLACEMENT:
		etat.definir_pret(
			joueur_local,
			not etat.est_pret(joueur_local)
		)

		rafraichir()

		if etat.tous_prets():
			await demarrer_combat()

		return

	# Pendant le combat, comportement habituel.
	if not tour_du_joueur():
		return

	controleur.sort_selectionne = null

	etat.fin_de_tour()

	await animations.animer_deplacements_forces()

	animations.retirer_morts(etat.entites)

	temps_restant = DUREE_TOUR

	rafraichir()

	await jouer_tours_ia()


func jouer_tours_ia() -> void:
	await pilote_ia.jouer_tours()
	temps_restant = DUREE_TOUR


# Après une action de l'IA : animations, morts retirés, affichage à jour.
func actualiser_apres_action() -> void:
	await animations.animer_deplacements_forces()
	animations.retirer_morts(etat.entites)
	rafraichir()


func rafraichir():
	vue_zones.actualiser(
		etat,
		joueur_local.equipe
	)

	hud.afficher(joueur_local)

	timeline.afficher(
		etat.ordre_de_jeu(),
		portraits
	)

	barre_sorts.mettre_a_jour(
		etat,
		joueur_local,
		controleur.sort_selectionne
	)

	match etat.phase:
		EtatCombat.Phase.PLACEMENT:
			compteur_tours.text = (
				"Placement — %d/%d prêts" % [
					etat.nombre_prets(),
					etat.entites.size()
				]
			)

		EtatCombat.Phase.COMBAT:
			compteur_tours.text = (
				"Tour %d" % etat.numero_tour
			)

		EtatCombat.Phase.TERMINE:
			compteur_tours.text = "Combat terminé"

	socles.actualiser_couleurs(etat)

	controleur.calculer_cases()

	animations.actualiser_repos()
	controleur.actualiser_survol(true)

	if etat.phase == EtatCombat.Phase.TERMINE:
		afficher_resultats_combat()


func initialiser_combat() -> bool:
	if composition == null:
		push_error("Aucune composition de combat configurée.")
		return false

	var erreur := composition.erreur_configuration()
	if not erreur.is_empty():
		push_error(erreur)
		return false

	carte = composition.carte
	grille = Grille.new(carte)

	# La composition crée des instances indépendantes et conserve leurs définitions.
	var definitions := composition.creer_participants()
	definitions_participants = definitions
	var participants: Array[Entite] = []
	participants.assign(definitions.keys())

	if participants.is_empty():
		push_error("Impossible de créer les participants.")
		return false

	# Le premier participant est le joueur local, avant le tri d'initiative.
	joueur_local = participants[0]
	sorts_joueur = joueur_local.sorts

	etat = EtatCombat.new(grille, participants)

	if not etat.initialiser_placement(carte):
		push_error("Placement initial invalide.")
		return false

	# Préparer les vues sans les ajouter à l'arbre tant que toutes ne sont pas valides.
	for entite in participants:
		var definition: DefinitionCombattant = definitions[entite]
		var vue := definition.creer_vue()

		if vue == null:
			for ancienne_vue in noeuds.values():
				ancienne_vue.free()
			noeuds.clear()
			portraits.clear()
			push_error("Scène de combattant invalide : %s" % definition.nom)
			return false

		noeuds[entite] = vue
		portraits[entite] = definition.portrait

	temps_placement = duree_placement
	etat.combat_acheve.connect(memoriser_fin_combat)

	return true


func demarrer_combat(
	forcer: bool = false
) -> void:
	if not etat.demarrer_combat(forcer):
		return

	# Le chronomètre commence ICI.
	debut_combat_ms = Time.get_ticks_msec()
	fin_combat_ms = -1

	temps_restant = DUREE_TOUR

	controleur.sort_selectionne = null

	marqueurs_prets.actualiser(
		etat,
		camera,
		noeuds,
		0.0
	)

	rafraichir()

	if not tour_du_joueur():
		await jouer_tours_ia()


func memoriser_fin_combat() -> void:
	if fin_combat_ms < 0:
		fin_combat_ms = Time.get_ticks_msec()


func duree_combat_secondes() -> float:
	if debut_combat_ms < 0:
		return 0.0

	var fin := fin_combat_ms

	if fin < 0:
		fin = Time.get_ticks_msec()

	return float(
		fin - debut_combat_ms
	) / 1000.0


func afficher_resultats_combat() -> void:
	if is_instance_valid(resultats_combat):
		return

	# Une seule génération du butin par combat pour le joueur local.
	var recompenses := RecompensesCombat.calculer(
		etat, joueur_local, definitions_participants
	)

	resultats_combat = ResultatsCombat.new()
	add_child(resultats_combat)
	resultats_combat.terminer_demande.connect(terminer_combat)
	resultats_combat.afficher(
		etat, joueur_local, definitions_participants, portraits,
		carte.nom, duree_combat_secondes(), recompenses
	)


func terminer_combat() -> void:
	# Prototype : retour à la scène de test. L'exploration viendra ensuite.
	get_tree().call_deferred("reload_current_scene")
