extends Node3D
## Lance cette scène une seule fois (F6) pour créer une carte éditable.
## Ne remplace jamais la scène d'origine ni une conversion existante.

const SOURCE := "res://cartes/bois_picolor/picolor_01.tscn"
const DESTINATION := "res://cartes/bois_picolor/picolor_01_editable.tscn"
const SCRIPT_EDITABLE := preload("res://vue/decor_carte_editable.gd")
const PROPRIETES: Array[String] = [
	"carte", "texture_sol", "dimensions_texture", "couleur_terre",
	"couleur_mousse", "couleur_lignes", "couleur_eau",
	"couleur_eau_claire", "couleur_lumiere", "couleur_ambiante",
	"couleur_rocher", "couleur_plante", "couleur_accent",
	"cases_pont", "axe_pont"
]


func _ready() -> void:
	# La sauvegarde attend que la scène de l'outil soit entrée dans l'arbre.
	convertir.call_deferred()


func convertir() -> void:
	if FileAccess.file_exists(DESTINATION):
		terminer("Conversion déjà présente : " + DESTINATION +
			". Elle n'a pas été écrasée.")
		return

	var scene := load(SOURCE) as PackedScene
	if scene == null:
		terminer("Scène source absente : " + SOURCE, true)
		return
	var origine := scene.instantiate() as DecorCarteRang
	if origine == null:
		terminer("La source n'est pas une DecorCarteRang.", true)
		return
	# L'ancien moteur normalise les vrais GLB installés chez le développeur.
	# Le placer sous cet outil évite d'activer son aperçu autonome.
	add_child(origine)
	if origine.grille == null or origine.materiau_sol == null:
		terminer("Impossible de préparer le décor source.", true)
		return
	var manquants: Array[String] = []
	for entree in origine.placements:
		var chemin := String(entree.get("modele", ""))
		if not chemin.is_empty() and not ResourceLoader.exists(
				chemin, "PackedScene") and chemin not in manquants:
			manquants.append(chemin)

	var destination := Node3D.new()
	destination.name = "Picolor01Editable"
	destination.set_script(SCRIPT_EDITABLE)
	for propriete in PROPRIETES:
		destination.set(propriete, origine.get(propriete))

	# Une liste vide : aucun placement procédural ne sera rejoué.
	destination.set("placements", [])

	# Donne des noms lisibles aux objets. Les supports conservent
	# leurs positions, rotations et échelles normalisées.
	var compteurs := {"obstacle": 0, "bordure": 0, "bas": 0}
	for entree in origine.placements:
		var role := String(entree.get("role", "bordure"))
		if not compteurs.has(role):
			role = "bordure"
		var groupe := origine.bordures
		if role == "obstacle":
			groupe = origine.obstacles_visuels
		elif role == "bas":
			groupe = origine.vegetation_basse
		var index: int = compteurs[role]
		compteurs[role] = index + 1
		var support := groupe.get_child(index) as Node3D
		var chemin := String(entree.get("modele", ""))
		var nom_objet := chemin.get_file().get_basename()
		if nom_objet.is_empty():
			nom_objet = String(entree.get("type", "decor"))
		support.name = "%s_%02d" % [nom_objet, index + 1]

	# Un vrai sol éditable, avec la grille visible dans l'éditeur.
	# Le script de la carte la désactive au démarrage en exploration.
	origine.materiau_sol.set_shader_parameter("mode_tactique", true)
	origine.materiau_sol.resource_local_to_scene = true

	var camera := Camera3D.new()
	camera.name = "Camera"
	origine.add_child(camera)
	origine.cadrer_camera(camera)
	camera.current = false
	var lumiere := DirectionalLight3D.new()
	lumiere.name = "Lumiere"
	origine.add_child(lumiere)
	origine.regler_lumiere(lumiere)

	# Les noeuds sont retirés de la scène procédurale puis intégrés
	# à une nouvelle scène indépendante, sans modifier la source.
	for enfant in origine.get_children():
		origine.remove_child(enfant)
		destination.add_child(enfant)
		posseder(enfant, destination)
	origine.queue_free()

	var resultat := PackedScene.new()
	var erreur := resultat.pack(destination)
	if erreur == OK:
		erreur = ResourceSaver.save(resultat, DESTINATION)
	destination.free()
	if erreur != OK:
		terminer("Échec sauvegarde : %s" % error_string(erreur), true)
		return

	var message := "Carte créée : " + DESTINATION
	if not manquants.is_empty():
		message += "\nGLB absents (remplacés par des formes provisoires) :"
		for chemin in manquants:
			message += "\n" + chemin
	terminer(message)


func posseder(noeud: Node, racine: Node) -> void:
	noeud.owner = racine
	# Une instance GLB doit rester une vraie instance de scène.
	# Ne pas recopier ses noeuds internes ni ses maillages.
	if not noeud.scene_file_path.is_empty():
		return
	for enfant in noeud.get_children():
		posseder(enfant, racine)


func terminer(message: String, erreur := false) -> void:
	if erreur:
		push_error(message)
	else:
		print(message)

	# Message lisible même si le jeu est lancé depuis l'éditeur.
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panneau := PanelContainer.new()
	panneau.position = Vector2(30, 30)
	canvas.add_child(panneau)
	var texte := Label.new()
	texte.text = message + "\n\nArrête F6 puis ouvre la scène créée."
	panneau.add_child(texte)
