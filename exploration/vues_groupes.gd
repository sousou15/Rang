extends Node3D
## Les modèles de monstres de la carte courante, exclusivement côté client.
## Le serveur fournit les positions, identifiants et compositions. Aucune
## Entite de combat ni IA n'est instanciée pendant l'exploration.

var groupes: Dictionary = {}
# id du groupe -> Array[EntiteVue]
var vues: Dictionary = {}
# Une boîte englobante 3D par modèle, calculée une seule fois.
var volumes: Array[Dictionary] = []
var instantane: Array = []
var projection_precedente: Array = []


func vider() -> void:
	for enfant in get_children():
		enfant.hide()
		remove_child(enfant)
		enfant.queue_free()
	groupes.clear()
	vues.clear()
	volumes.clear()
	instantane.clear()
	projection_precedente.clear()


func afficher(carte: CarteMonde, grille: Grille, donnees: Array) -> void:
	if donnees == instantane:
		return
	# Un engagement ou une réapparition ne reconstruit pas les 10 autres
	# modèles. Les groupes inchangés conservent leurs vues et animations.
	var nouveaux := {}
	for fiche: Dictionary in donnees:
		nouveaux[fiche["id"]] = fiche
	for id in groupes.keys():
		if not nouveaux.has(id) or nouveaux[id] != groupes[id]:
			retirer_groupe(id)
	instantane = donnees.duplicate(true)
	projection_precedente.clear()
	if donnees.is_empty():
		return
	var bestiaire := BestiaireZone.charger(carte.zone)
	if bestiaire == null:
		push_warning("Bestiaire client manquant pour " + carte.zone)
		return
	var definitions := bestiaire.indexer()
	for fiche: Dictionary in donnees:
		var id: int = fiche["id"]
		if groupes.has(id):
			continue
		groupes[id] = fiche
		var membres: Array[EntiteVue] = []
		for membre: Dictionary in fiche["membres"]:
			# Le chemin reçu n'est utilisé que comme clé de la liste locale.
			var definition := definitions.get(membre["monstre"]) as DefinitionMonstre
			if definition == null:
				push_warning("Monstre absent du bestiaire local : " + str(membre["monstre"]))
				continue
			var cellule: Vector2i = membre["cellule"]
			if not carte.est_case_libre(cellule):
				push_warning("Position de monstre incompatible avec la carte locale : " + str(cellule))
				continue
			var vue := definition.creer_vue()
			if vue == null:
				push_warning("Modèle de monstre indisponible : " + definition.nom)
				continue
			vue.position = grille.cellule_vers_position(cellule)
			add_child(vue)
			vue.regarder(membre["direction"])
			vue.jouer_repos([])
			membres.append(vue)
			volumes.append({"id": id, "vue": vue, "boite": boite_survol(vue)})
		vues[id] = membres


func retirer_groupe(id: int) -> void:
	for vue: EntiteVue in vues.get(id, []):
		vue.hide()
		remove_child(vue)
		vue.queue_free()
	for i in range(volumes.size() - 1, -1, -1):
		if volumes[i]["id"] == id:
			volumes.remove_at(i)
	vues.erase(id)
	groupes.erase(id)
	projection_precedente.clear()


func boite_survol(vue: EntiteVue) -> AABB:
	var mesure := false
	var boite := AABB()
	for noeud in vue.find_children("*", "MeshInstance3D", true, false):
		var maillage := noeud as MeshInstance3D
		if maillage.mesh == null or not maillage.visible:
			continue
		var b := maillage.global_transform * maillage.get_aabb()
		boite = boite.merge(b) if mesure else b
		mesure = true
	if not mesure:
		var h := maxf(vue.hauteur(), 0.5)
		boite = AABB(vue.global_position - Vector3(h * 0.3, 0, h * 0.3),
			Vector3(h * 0.6, h, h * 0.6))
	return boite


# Le rectangle provient du volume réel de chaque modèle, et non de sa
# cellule au sol. On choisit celui le plus proche de la caméra en cas
# de superposition. Un clic sur n'importe quel membre vise le même groupe.
func monstre_survole(souris: Vector2, camera: Camera3D) -> Dictionary:
	# La caméra et les monstres sont fixes entre deux changements de
	# carte. Reprojeter uniquement lors d'un changement de caméra/taille.
	var projection := [
		camera.get_camera_transform(), camera.get_viewport().get_visible_rect(),
		camera.projection, camera.size, camera.fov, camera.keep_aspect,
		camera.frustum_offset, camera.near, camera.far,
	]
	if projection != projection_precedente:
		projection_precedente = projection
		recalculer_projection(camera)
	var meilleur := {}
	var distance := INF
	for volume in volumes:
		var vue: EntiteVue = volume["vue"]
		if not vue.is_visible_in_tree() or not volume["rectangle"].has_point(souris):
			continue
		var rectangle: Rect2 = volume["rectangle"]
		var profondeur: float = volume["distance"]
		if profondeur < distance:
			distance = profondeur
			meilleur = {
				"id": volume["id"],
				"vue": vue,
				"distance": profondeur,
				"tete": Vector2(rectangle.get_center().x, rectangle.position.y),
			}
	return meilleur


# Invalider également cette projection lors des futurs déplacements des
# groupes (phase 3). Pour l'instant leurs volumes 3D sont fixes.
func recalculer_projection(camera: Camera3D) -> void:
	for volume in volumes:
		var boite: AABB = volume["boite"]
		var vue: EntiteVue = volume["vue"]
		volume["distance"] = camera.global_position.distance_squared_to(vue.global_position)
		if camera.is_position_behind(boite.get_center()):
			volume["rectangle"] = Rect2()
			continue
		var p := camera.unproject_position(boite.get_endpoint(0))
		var rectangle := Rect2(p, Vector2.ZERO)
		for i in range(1, 8):
			rectangle = rectangle.expand(camera.unproject_position(boite.get_endpoint(i)))
		volume["rectangle"] = rectangle.grow(5)
