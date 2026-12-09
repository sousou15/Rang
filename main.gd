extends Node3D

const DUREE_PAR_CASE := 0.25
const DUREE_TOUR := 100.0
const DUREE_MIN_TOUR_IA := 1.0
const PAUSE_ACTION_IA := 0.4
const NIVEAU_EAU := -0.12
const HAUTEUR_SOCLE := 0.02
const TAILLE_CAMERA := 13.56
const DECALAGE_CAMERA := -0.15
# Cadrage du plateau : réduit et remonté pour laisser une bande au HUD
const ZOOM_GRILLE := 0.88
const REMONTEE_GRILLE := 1.1
const RATIO_FOND := 16.0 / 9.0
const COULEUR_DALLE_CLAIRE := Color8(162, 182, 92)
const COULEUR_DALLE_FONCEE := Color8(150, 170, 82)
const COULEUR_JOINT := Color8(92, 104, 52)
const FOND := preload("res://decor/fond_clairiere.png")
const COULEUR_ALLIE := Color(0.3, 0.55, 0.9)
const COULEUR_ENNEMI := Color(0.85, 0.3, 0.3)
const COULEUR_ACTIF := Color(1.0, 0.85, 0.3)
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]
const SHADER_EAU := preload("res://vue/eau.gdshader")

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
var socles := {}
var portraits := {}
var definitions_participants: Dictionary = {}
var resultats_combat: ResultatsCombat
var infos_survol := {}
var fiche_tactique: FicheTactique
var dernier_alt_survol := false
var fond_3d := MeshInstance3D.new()
var en_mouvement := false
var deplacements_forces := {}
var temps_restant := DUREE_TOUR
var sort_selectionne: Sort = null
var dalles := {}
var materiaux_base := {}
var mat_emprise := StandardMaterial3D.new()
var mat_emprise_bloquee := StandardMaterial3D.new()

var cache_previsualisations := {}
var derniere_case_survolee := Vector2i(-1, -1)
var accessibles: Array[Vector2i] = []
var portee: Array[Vector2i] = []
var portee_sans_vue: Array[Vector2i] = []
var mat_accessible := StandardMaterial3D.new()
var mat_chemin := StandardMaterial3D.new()
var mat_portee := StandardMaterial3D.new()
var mat_sans_vue := StandardMaterial3D.new()
var mat_zone := StandardMaterial3D.new()
var mat_obstacle := StandardMaterial3D.new()
var mat_invisible := StandardMaterial3D.new()
var mat_bord := StandardMaterial3D.new()
var mat_dalle_claire := StandardMaterial3D.new()
var mat_dalle_foncee := StandardMaterial3D.new()
var mat_joint := StandardMaterial3D.new()
var mat_eau := ShaderMaterial.new()
var processus_miasme := ParticleProcessMaterial.new()
var forme_miasme := QuadMesh.new()
var forme_octogone: ArrayMesh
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
	mat_accessible.albedo_color = Color(0.4, 0.75, 0.4)
	mat_chemin.albedo_color = Color(0.95, 0.65, 0.25)
	mat_emprise.albedo_color = Color(0.85, 0.82, 0.35)
	mat_emprise_bloquee.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_emprise_bloquee.albedo_color = Color(0.85, 0.2, 0.2, 0.55)
	mat_portee.albedo_color = Color(0.35, 0.55, 0.9)
	mat_sans_vue.albedo_color = Color(0.35, 0.42, 0.55)
	mat_zone.albedo_color = Color(0.9, 0.3, 0.3)
	mat_obstacle.albedo_color = Color(0.45, 0.55, 0.4)
	mat_invisible.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_invisible.albedo_color = Color(1, 1, 1, 0)
	mat_bord.albedo_color = Color(0.45, 0.33, 0.22)
	preparer_couleur_unie(mat_dalle_claire, COULEUR_DALLE_CLAIRE)
	preparer_couleur_unie(mat_dalle_foncee, COULEUR_DALLE_FONCEE)
	preparer_couleur_unie(mat_joint, COULEUR_JOINT)
	preparer_decor()
	preparer_eau()
	preparer_miasme()
	forme_octogone = creer_forme_octogone()

	for cellule in grille.toutes_les_cellules():
		var dalle := MeshInstance3D.new()
		var plan := PlaneMesh.new()
		plan.size = Vector2(0.95, 0.95)
		dalle.mesh = plan
		dalle.position = grille.cellule_vers_position(cellule)
		add_child(dalle)
		dalles[cellule] = dalle
		if cellule in grille.trous:
			materiaux_base[cellule] = mat_invisible
			creer_eau(cellule)
		else:
			var paire := (cellule.x + cellule.y) % 2 == 0
			materiaux_base[cellule] = (
				mat_dalle_claire if paire else mat_dalle_foncee
			)
			creer_joint(cellule)
		if cellule in grille.obstacles:
			creer_obstacle(cellule)

	for entite in noeuds:
		var vue: EntiteVue = noeuds[entite]
		vue.position = position_entite(entite.cellule)
		add_child(vue, true)
		creer_socle(entite)

	affichage_coups = AffichageCoups.new(camera, noeuds)
	$CanvasLayer.add_child(affichage_coups)
	etat.coups_infliges.connect(affichage_coups.afficher)
	etat.deplacement_force.connect(memoriser_deplacement_force)
	bouton_fin_tour.fin_demandee.connect(_on_fin_de_tour)
	compteur_tours.add_theme_font_size_override("font_size", 20)
	compteur_tours.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16
	)
	compteur_tours.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	barre_sorts.afficher_sorts(sorts_joueur)
	barre_sorts.sort_clique.connect(_on_sort_clique)
	cadre_hud.ranger([bouton_fin_tour, hud, barre_sorts])
	barre_sorts.initialiser_infobulle($CanvasLayer)
	timeline.initialiser_infobulle($CanvasLayer)
	add_child(vue_zones)
	$CanvasLayer.add_child(marqueurs_prets)
	fiche_tactique = FicheTactique.new()
	$CanvasLayer.add_child(fiche_tactique)
	# Tous les combattants contrôlés par une IA sont prêts.
	for entite in etat.entites:
		if entite.ia != null:
			etat.definir_pret(entite, true)

	rafraichir()

# Couleur affichée telle quelle, sans effet de la lumière


func preparer_couleur_unie(materiau: StandardMaterial3D, couleur: Color):
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.albedo_color = couleur


# Image peinte dessinée derrière la 3D (quad collé à la caméra)


func preparer_decor():
	var plan := QuadMesh.new()
	plan.size = Vector2(TAILLE_CAMERA * RATIO_FOND, TAILLE_CAMERA)
	var materiau := StandardMaterial3D.new()
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.albedo_texture = FOND
	fond_3d.mesh = plan
	fond_3d.material_override = materiau
	camera.add_child(fond_3d)
	# La vue descend (le plateau monte) ; le fond reste centré sur la vue
	camera.v_offset = DECALAGE_CAMERA - REMONTEE_GRILLE
	fond_3d.position = Vector3(0, camera.v_offset, -200)

	var environnement := Environment.new()
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environnement.ambient_light_color = Color(0.3, 0.3, 0.3)
	camera.environment = environnement

	get_viewport().size_changed.connect(ajuster_camera)
	ajuster_camera()


# Le plateau garde la même part de la hauteur de l'écran ; le fond est agrandi
# si la fenêtre est plus large que 16:9


func ajuster_camera():
	var taille := get_viewport().get_visible_rect().size
	var agrandissement := maxf(1.0, taille.x / taille.y / RATIO_FOND)
	camera.size = TAILLE_CAMERA / ZOOM_GRILLE
	fond_3d.scale = Vector3.ONE * agrandissement / ZOOM_GRILLE


# Plan sombre sous la dalle : visible dans l'espace entre les dalles


func creer_joint(cellule: Vector2i):
	var joint := MeshInstance3D.new()
	var plan := PlaneMesh.new()
	plan.size = Vector2(1.0, 1.0)
	joint.mesh = plan
	joint.material_override = mat_joint
	joint.position = grille.cellule_vers_position(cellule) + Vector3(0, -0.01, 0)
	add_child(joint)


func creer_forme_octogone() -> ArrayMesh:
	var outil := SurfaceTool.new()
	outil.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rayon_ext := 0.44
	var rayon_int := 0.36
	var remplissage := Color(1, 1, 1, 0.25)
	var contour := Color(1, 1, 1, 0.95)
	for i in 8:
		var angle_1 := deg_to_rad(22.5 + 45.0 * i)
		var angle_2 := deg_to_rad(22.5 + 45.0 * (i + 1))
		var dir_1 := Vector3(cos(angle_1), 0, sin(angle_1))
		var dir_2 := Vector3(cos(angle_2), 0, sin(angle_2))

		outil.set_color(remplissage)
		outil.add_vertex(Vector3.ZERO)
		outil.add_vertex(dir_1 * rayon_int)
		outil.add_vertex(dir_2 * rayon_int)

		outil.set_color(contour)
		outil.add_vertex(dir_1 * rayon_int)
		outil.add_vertex(dir_1 * rayon_ext)
		outil.add_vertex(dir_2 * rayon_ext)
		outil.add_vertex(dir_1 * rayon_int)
		outil.add_vertex(dir_2 * rayon_ext)
		outil.add_vertex(dir_2 * rayon_int)
	return outil.commit()


func creer_socle(entite: Entite):
	var socle := MeshInstance3D.new()
	socle.mesh = forme_octogone
	var materiau := StandardMaterial3D.new()
	materiau.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	materiau.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materiau.vertex_color_use_as_albedo = true
	materiau.cull_mode = BaseMaterial3D.CULL_DISABLED
	socle.material_override = materiau
	add_child(socle)
	socles[entite] = socle


func mettre_a_jour_socles():
	for entite in socles:
		var couleur := (
			COULEUR_ALLIE
			if entite.equipe == 0
			else COULEUR_ENNEMI
		)

		if (
			etat.phase == EtatCombat.Phase.COMBAT
			and entite == etat.entite_active()
		):
			couleur = COULEUR_ACTIF

		socles[entite].material_override.albedo_color = (
			couleur
		)


func preparer_eau():
	var bruit := FastNoiseLite.new()
	bruit.frequency = 0.02
	var texture_bruit := NoiseTexture2D.new()
	texture_bruit.noise = bruit
	texture_bruit.seamless = true
	texture_bruit.width = 256
	texture_bruit.height = 256
	mat_eau.shader = SHADER_EAU
	mat_eau.set_shader_parameter("bruit", texture_bruit)


func preparer_miasme():
	processus_miasme.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	processus_miasme.emission_box_extents = Vector3(0.4, 0.0, 0.4)
	processus_miasme.direction = Vector3.UP
	processus_miasme.spread = 15.0
	processus_miasme.initial_velocity_min = 0.08
	processus_miasme.initial_velocity_max = 0.18
	processus_miasme.gravity = Vector3.ZERO
	processus_miasme.scale_min = 0.15
	processus_miasme.scale_max = 0.3

	var fondu := Gradient.new()
	fondu.set_color(0, Color(0.8, 0.55, 1.0, 0.0))
	fondu.set_color(1, Color(0.8, 0.55, 1.0, 0.0))
	fondu.add_point(0.4, Color(0.8, 0.55, 1.0, 0.45))
	var rampe := GradientTexture1D.new()
	rampe.gradient = fondu
	processus_miasme.color_ramp = rampe

	var degrade_rond := Gradient.new()
	degrade_rond.set_color(0, Color(1, 1, 1, 1))
	degrade_rond.set_color(1, Color(1, 1, 1, 0))
	var rond := GradientTexture2D.new()
	rond.gradient = degrade_rond
	rond.fill = GradientTexture2D.FILL_RADIAL
	rond.fill_from = Vector2(0.5, 0.5)
	rond.fill_to = Vector2(0.5, 0.0)

	var mat_particule := StandardMaterial3D.new()
	mat_particule.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_particule.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_particule.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat_particule.vertex_color_use_as_albedo = true
	mat_particule.albedo_texture = rond
	forme_miasme.material = mat_particule


func creer_obstacle(cellule: Vector2i):
	var cube := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(0.9, 0.6, 0.9)
	cube.mesh = boite
	cube.material_override = mat_obstacle
	cube.position = grille.cellule_vers_position(cellule) + Vector3(0, 0.3, 0)
	add_child(cube)


func creer_eau(cellule: Vector2i):
	var centre := grille.cellule_vers_position(cellule)

	var surface := MeshInstance3D.new()
	var plan := PlaneMesh.new()
	plan.size = Vector2(1.0, 1.0)
	surface.mesh = plan
	surface.material_override = mat_eau
	surface.position = centre + Vector3(0, NIVEAU_EAU, 0)
	add_child(surface)

	for direction in DIRECTIONS:
		if cellule + direction in grille.trous:
			continue
		var bord := MeshInstance3D.new()
		var boite := BoxMesh.new()
		if direction.x != 0:
			boite.size = Vector3(0.08, 0.2, 1.0)
		else:
			boite.size = Vector3(1.0, 0.2, 0.08)
		bord.mesh = boite
		bord.material_override = mat_bord
		bord.position = centre + Vector3(
			direction.x * 0.46, -0.08, direction.y * 0.46
		)
		add_child(bord)

	var miasme := GPUParticles3D.new()
	miasme.amount = 3
	miasme.lifetime = 4.0
	miasme.preprocess = 4.0
	miasme.process_material = processus_miasme
	miasme.draw_pass_1 = forme_miasme
	miasme.position = centre + Vector3(0, NIVEAU_EAU, 0)
	add_child(miasme)


func _process(delta):
	for entite in socles:
		socles[entite].position = (
			noeuds[entite].position
			+ Vector3(0, HAUTEUR_SOCLE, 0)
		)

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

		actualiser_survol()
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

		actualiser_survol()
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

	actualiser_survol()


func _unhandled_input(event):
	if en_mouvement or etat == null:
		return

	# PHASE DE PLACEMENT
	if etat.phase == EtatCombat.Phase.PLACEMENT:
		if (
			event is InputEventKey
			and event.pressed
			and not event.echo
		):
			if event.keycode == KEY_F1:
				_on_fin_de_tour()

		elif (
			event is InputEventMouseButton
			and event.pressed
		):
			if event.button_index == MOUSE_BUTTON_LEFT:
				placer_joueur(
					clic_vers_cellule(event.position)
				)

		return

	# PHASE DE COMBAT
	if not tour_du_joueur():
		return

	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):
		if event.keycode == KEY_F1:
			_on_fin_de_tour()

		elif (
			event.keycode >= KEY_0
			and event.keycode <= KEY_9
		):
			var index: int = posmod(
				event.keycode - KEY_1,
				10
			)

			if index < sorts_joueur.size():
				selectionner_sort(
					sorts_joueur[index]
				)

		elif event.keycode == KEY_ESCAPE:
			annuler_sort()

	elif (
		event is InputEventMouseButton
		and event.pressed
	):
		if event.button_index == MOUSE_BUTTON_RIGHT:
			annuler_sort()

		elif event.button_index == MOUSE_BUTTON_LEFT:
			clic_gauche(
				clic_vers_cellule(event.position)
			)


func _on_sort_clique(sort: Sort):
	if en_mouvement or not tour_du_joueur():
		return
	selectionner_sort(sort)


func clic_gauche(cellule: Vector2i):
	if sort_selectionne != null:
		if cellule in portee:
			if etat.ciblage_valide(
				sort_selectionne,
				etat.entite_active(),
				cellule
			):
				lancer_sort(cellule)

		elif cellule not in portee_sans_vue:
			annuler_sort()

	elif cellule in accessibles:
		deplacer_entite_active(cellule)


func tour_du_joueur() -> bool:
	if etat == null:
		return false

	if etat.phase != EtatCombat.Phase.COMBAT:
		return false

	if etat.combat_termine():
		return false

	return etat.entite_active() == joueur_local


func selectionner_sort(sort: Sort):
	if not etat.peut_lancer(etat.entite_active(), sort):
		return
	sort_selectionne = sort
	rafraichir()


func annuler_sort():
	sort_selectionne = null
	rafraichir()


func lancer_sort(cellule: Vector2i):
	if not etat.lancer_sort(
		sort_selectionne,
		cellule
	):
		return

	sort_selectionne = null

	await animer_deplacements_forces()

	nettoyer_morts()

	rafraichir()

	if (
		not etat.combat_termine()
		and not tour_du_joueur()
	):
		await jouer_tours_ia()


func nettoyer_morts():
	for entite in noeuds.keys():
		if entite not in etat.entites:
			noeuds[entite].queue_free()
			noeuds.erase(entite)
			socles[entite].queue_free()
			socles.erase(entite)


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

	en_mouvement = true

	effacer_dalles()
	masquer_infos_survol()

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

		var vue: EntiteVue = noeuds[entite]

		vue.jouer_marche()
		vue.regarder(arrivee - depart)

		var tween := create_tween()

		tween.tween_property(
			vue,
			"position",
			position_entite(arrivee),
			DUREE_PAR_CASE
		)

		await tween.finished

		# Résoudre le déplacement et ses effets.
		if not etat.deplacer_un_pas(entite, arrivee):
			vue.position = position_entite(
				entite.cellule
			)
			break

		await animer_deplacements_forces()

		en_mouvement = true

		nettoyer_morts()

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

	en_mouvement = false

	rafraichir()

	if (
		joueur
		and not etat.combat_termine()
		and not tour_du_joueur()
	):
		await jouer_tours_ia()


func fin_deplacement():
	en_mouvement = false
	rafraichir()


func _on_fin_de_tour():
	if en_mouvement or etat == null:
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

	sort_selectionne = null

	etat.fin_de_tour()

	await animer_deplacements_forces()

	nettoyer_morts()

	temps_restant = DUREE_TOUR

	rafraichir()

	await jouer_tours_ia()


func jouer_tours_ia() -> void:
	while (
		etat.phase == EtatCombat.Phase.COMBAT
		and not etat.combat_termine()
		and not tour_du_joueur()
	):
		var entite := etat.entite_active()

		await jouer_tour_ia()

		if etat.combat_termine():
			return

		if etat.entite_active() == entite:
			etat.fin_de_tour()

		await animer_deplacements_forces()

		nettoyer_morts()
		rafraichir()

	temps_restant = DUREE_TOUR


func jouer_tour_ia():
	await get_tree().create_timer(
		DUREE_MIN_TOUR_IA
	).timeout

	if etat.combat_termine():
		return

	var acteur := etat.entite_active()
	var ia := acteur.ia

	if ia == null:
		return

	for i in 20:
		if etat.combat_termine():
			return

		if etat.entite_active() != acteur:
			return

		var action := ia.prochaine_action(etat)

		match action["type"]:
			"deplacer":
				await deplacer_entite_active(
					action["cellule"]
				)

			"sort":
				if not etat.lancer_sort(
					action["sort"],
					action["cellule"]
				):
					return

				await animer_deplacements_forces()

				nettoyer_morts()
				rafraichir()

				await get_tree().create_timer(
					PAUSE_ACTION_IA
				).timeout

			_:
				return


func rafraichir():
	vue_zones.actualiser(
		etat,
		joueur_local.equipe
	)

	cache_previsualisations.clear()

	hud.afficher(joueur_local)

	timeline.afficher(
		etat.ordre_de_jeu(),
		portraits
	)

	barre_sorts.mettre_a_jour(
		etat,
		joueur_local,
		sort_selectionne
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

	mettre_a_jour_socles()

	accessibles.clear()
	portee.clear()
	portee_sans_vue.clear()

	if tour_du_joueur():
		if sort_selectionne != null:
			for cellule in etat.cellules_a_portee(
				sort_selectionne
			):
				if etat.a_ligne_de_vue(
					sort_selectionne,
					cellule
				):
					portee.append(cellule)
				else:
					portee_sans_vue.append(cellule)

		else:
			accessibles = etat.accessibles()

	actualiser_animations()
	actualiser_survol(true)

	if etat.phase == EtatCombat.Phase.TERMINE:
		afficher_resultats_combat()


func actualiser_animations():
	if en_mouvement:
		return
	for entite in noeuds:
		noeuds[entite].jouer_repos(entite.etats)


func afficher_info_survol(cellule: Vector2i):
	masquer_infos_survol()

	# Nettoyer les cadres des entités disparues.
	for entite in infos_survol.keys():
		if not noeuds.has(entite):
			infos_survol[entite].queue_free()
			infos_survol.erase(entite)

	var apercus := {}

	if sort_selectionne != null and tour_du_joueur():
		apercus = etat.previsualiser_degats(
			sort_selectionne,
			cellule,
			Input.is_key_pressed(KEY_ALT)
		)

	# Conserver le survol habituel, même sans sort.
	var entite_survolee := etat.entite_sur(cellule)

	if entite_survolee != null:
		if not apercus.has(entite_survolee):
			apercus[entite_survolee] = {}

		# Afficher la fiche de caractéristiques.
		fiche_tactique.afficher(
			entite_survolee,
			definitions_participants.get(entite_survolee),
			cadre_hud
		)

	# Afficher toutes les entités concernées.
	for entite in apercus:
		if not noeuds.has(entite):
			continue

		if not infos_survol.has(entite):
			var nouveau := InfoSurvol.new()

			$CanvasLayer.add_child(nouveau)

			infos_survol[entite] = nouveau

		var info: InfoSurvol = infos_survol[entite]
		var vue: EntiteVue = noeuds[entite]

		var tete := (
			vue.global_position
			+ Vector3.UP * vue.hauteur()
		)

		info.afficher(
			entite,
			camera.unproject_position(tete),
			apercus[entite]
		)


func effacer_dalles():
	for cellule in dalles:
		dalles[cellule].material_override = materiaux_base.get(cellule)


func afficher_dalles(survol: Vector2i):
	effacer_dalles()

	if etat.phase == EtatCombat.Phase.TERMINE:
		return

	if en_mouvement:
		return
	# Cases de placement avant combat.
	if etat.phase == EtatCombat.Phase.PLACEMENT:
		for cellule in etat.cases_placement_equipe(0):
			dalles[cellule].material_override = mat_portee

		for cellule in etat.cases_placement_equipe(1):
			dalles[cellule].material_override = mat_zone

		return
	# Portée et zone du sort sélectionné.
	if sort_selectionne != null:
		for cellule in portee:
			dalles[cellule].material_override = mat_portee

		for cellule in portee_sans_vue:
			dalles[cellule].material_override = mat_sans_vue

		if survol in portee:
			if etat.ciblage_valide(
				sort_selectionne,
				etat.entite_active(),
				survol
			):
				var zone := etat.cellules_zone(
					sort_selectionne,
					etat.entite_active().cellule,
					survol
				)

				for cellule in zone:
					dalles[cellule].material_override = mat_zone

		return

	# Déplacements de l'entité survolée.
	var entite_survolee := etat.entite_sur(survol)

	if entite_survolee != null:
		afficher_previsualisation_deplacements(
			entite_survolee
		)
		return

	if not tour_du_joueur():
		return

	var entite := etat.entite_active()

	afficher_previsualisation_deplacements(entite)

	# Chemin vers la case libre survolée.
	if survol in accessibles:
		var chemin := etat.chemin_deplacement(
			entite,
			survol
		)

		for cellule in chemin.slice(1):
			dalles[cellule].material_override = mat_chemin


func position_entite(cellule: Vector2i) -> Vector3:
	return grille.cellule_vers_position(cellule)


func clic_vers_cellule(pos_ecran: Vector2) -> Vector2i:
	var origine := camera.project_ray_origin(pos_ecran)
	var direction := camera.project_ray_normal(pos_ecran)
	var sol := Plane(Vector3.UP, 0)
	var point = sol.intersects_ray(origine, direction)
	if point == null:
		return Vector2i(-1, -1)
	return grille.position_vers_cellule(point)


func memoriser_deplacement_force(
	entite: Entite,
	_depart: Vector2i,
	_destination: Vector2i,
	instantane: bool
) -> void:
	deplacements_forces[entite] = instantane


func animer_deplacements_forces() -> void:
	var tween: Tween = null

	for entite in deplacements_forces:
		if not noeuds.has(entite):
			continue

		var vue: EntiteVue = noeuds[entite]
		var destination := position_entite(entite.cellule)

		if deplacements_forces[entite]:
			vue.position = destination
			continue

		if vue.position.is_equal_approx(destination):
			continue

		if tween == null:
			tween = create_tween()
			tween.set_parallel(true)

		var distance := vue.position.distance_to(destination)
		var duree := clampf(distance * 0.12, 0.12, 0.5)

		tween.tween_property(
			vue, "position", destination, duree
		)

	deplacements_forces.clear()

	if tween != null:
		en_mouvement = true
		effacer_dalles()
		await tween.finished
		en_mouvement = false


func afficher_previsualisation_deplacements(entite: Entite) -> void:
	if not cache_previsualisations.has(entite):
		cache_previsualisations[entite] = (
			etat.previsualiser_deplacements(entite)
		)

	var previsualisation: Dictionary = cache_previsualisations[entite]

	for cellule in previsualisation:
		match previsualisation[cellule]:
			EtatCombat.TypeCaseDeplacement.NORMALE:
				dalles[cellule].material_override = mat_accessible

			EtatCombat.TypeCaseDeplacement.AVEC_EMPRISE:
				dalles[cellule].material_override = mat_emprise

			EtatCombat.TypeCaseDeplacement.BLOQUEE_EMPRISE:
				dalles[cellule].material_override = mat_emprise_bloquee


func actualiser_survol(force: bool = false) -> void:
	if etat.phase == EtatCombat.Phase.TERMINE:
		masquer_infos_survol()
		effacer_dalles()
		return

	if en_mouvement:
		masquer_infos_survol()
		return

	var cellule := Vector2i(-1, -1)

	var souris := get_viewport().get_mouse_position()

	if (
		get_viewport().gui_get_hovered_control() == null
		and get_viewport().get_visible_rect().has_point(souris)
	):
		cellule = clic_vers_cellule(souris)

	var alt := Input.is_key_pressed(KEY_ALT)

	if (
		not force
		and cellule == derniere_case_survolee
		and alt == dernier_alt_survol
	):
		return

	derniere_case_survolee = cellule
	dernier_alt_survol = alt

	afficher_info_survol(cellule)
	afficher_dalles(cellule)


func masquer_infos_survol() -> void:
	for info in infos_survol.values():
		info.masquer()

	if fiche_tactique != null:
		fiche_tactique.masquer()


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
		push_error("Placement initial inva lide.")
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


func placer_joueur(cellule: Vector2i) -> void:
	if not etat.placer_entite(joueur_local, cellule):
		return

	var vue: EntiteVue = noeuds[joueur_local]
	vue.position = position_entite(joueur_local.cellule)

	rafraichir()


func demarrer_combat(
	forcer: bool = false
) -> void:
	if not etat.demarrer_combat(forcer):
		return

	# Le chronomètre commence ICI.
	debut_combat_ms = Time.get_ticks_msec()
	fin_combat_ms = -1

	temps_restant = DUREE_TOUR

	sort_selectionne = null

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
