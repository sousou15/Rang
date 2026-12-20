extends Node3D
## Les modèles de monstres de la carte courante, exclusivement côté client.
## Le serveur fournit les positions, identifiants et compositions. Aucune
## Entite de combat ni IA n'est instanciée pendant l'exploration.

var marches := {}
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
	marches.clear()
	groupes.clear()
	vues.clear()
	volumes.clear()
	instantane.clear()
	projection_precedente.clear()


func afficher(carte: CarteMonde, grille: Grille, donnees: Array, recu := -1) -> void:
	# Un engagement ou une réapparition ne reconstruit pas les 10 autres
	# modèles. Les groupes inchangés conservent leurs vues et animations.
	var nouveaux := {}
	for fiche: Dictionary in donnees:
		nouveaux[fiche["id"]] = fiche
	for id in groupes.keys():
		if not nouveaux.has(id):
			retirer_groupe(id)
	instantane = groupes.values()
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
		groupes[id] = fiche.duplicate(true)
		groupes[id].erase("marches")
		var membres: Array[EntiteVue] = []
		membres.resize(fiche["membres"].size())
		var index := -1
		for membre: Dictionary in fiche["membres"]:
			index += 1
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
			membres[index] = vue
			var locale := boite_survol(vue)
			var boite := vue.global_transform * locale
			volumes.append({"id": id, "vue": vue, "boite": boite,
				"locale": locale,
				"pose": vue.global_transform})
		vues[id] = membres
		appliquer(grille, fiche.get("marches", []), recu)
	# Les groupes déjà présents conservent leurs interpolations locales.
	instantane = groupes.values()


func appliquer(grille: Grille, changements: Array, recu := -1) -> void:
	# La transition de carte peut durer plus longtemps que la marche reçue.
	var attente := 0 if recu < 0 else Time.get_ticks_msec() - recu
	for m: Dictionary in changements:
		var id: int = m.id
		if not vues.has(id):
			continue
		var vue: EntiteVue = vues[id][m.index]
		if vue == null:
			continue
		var membre: Dictionary = groupes[id].membres[m.index]
		membre.cellule = m.cellule
		membre.direction = m.direction
		vue.regarder(m.direction)
		var cible := grille.cellule_vers_position(m.cellule)
		var reste: int = m.reste - attente
		if reste <= 0:
			marches.erase(vue)
			vue.position = cible
			vue.jouer_repos([])
			continue
		var origine := grille.cellule_vers_position(m.depart)
		vue.position = origine.lerp(cible, 1.0 - float(reste) / m.duree)
		marches[vue] = {"origine": vue.position, "cible": cible,
			"temps": 0.0, "duree": reste / 1000.0}
		vue.jouer_marche()


func _process(delta: float) -> void:
	if marches.is_empty():
		return
	for vue: EntiteVue in marches.keys():
		var m: Dictionary = marches[vue]
		m.temps += delta
		var t := minf(1.0, m.temps / m.duree)
		vue.position = m.origine.lerp(m.cible, t)
		if t >= 1.0:
			marches.erase(vue)
			vue.jouer_repos([])


func retirer_groupe(id: int) -> void:
	for vue: EntiteVue in vues.get(id, []):
		if vue == null:
			continue
		marches.erase(vue)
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
	var inverse := vue.global_transform.affine_inverse()
	var mesure := false
	var boite := AABB()
	for noeud in vue.find_children("*", "MeshInstance3D", true, false):
		var maillage := noeud as MeshInstance3D
		if maillage.mesh == null or not maillage.visible:
			continue
		var b := inverse * maillage.global_transform * maillage.get_aabb()
		boite = boite.merge(b) if mesure else b
		mesure = true
	if not mesure:
		var h := maxf(vue.hauteur(), 0.5)
		boite = inverse * AABB(vue.global_position - Vector3(h * 0.3, 0, h * 0.3),
			Vector3(h * 0.6, h, h * 0.6))
	return boite


# Le rectangle provient du volume réel de chaque modèle, et non de sa
# cellule au sol. On choisit celui le plus proche de la caméra en cas
# de superposition. Un clic sur n'importe quel membre vise le même groupe.
func monstre_survole(souris: Vector2, camera: Camera3D) -> Dictionary:

	var projection := [
		camera.get_camera_transform(), camera.get_viewport().get_visible_rect(),
		camera.projection, camera.size, camera.fov, camera.keep_aspect,
		camera.frustum_offset, camera.near, camera.far,
	]
	recalculer_projection(camera, projection != projection_precedente)
	projection_precedente = projection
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


# Les maillages ne sont mesurés qu'à la création. Une vue mobile
# actualise son volume sans invalider les autres projections.
func recalculer_projection(camera: Camera3D, tout := true) -> void:
	for volume in volumes:
		var vue: EntiteVue = volume["vue"]
		if volume.pose != vue.global_transform:
			volume.pose = vue.global_transform
			volume.boite = vue.global_transform * volume.locale
		elif not tout:
			continue
		var boite: AABB = volume.boite
		volume["distance"] = camera.global_position.distance_squared_to(vue.global_position)
		if camera.is_position_behind(boite.get_center()):
			volume["rectangle"] = Rect2()
			continue
		var p := camera.unproject_position(boite.get_endpoint(0))
		var rectangle := Rect2(p, Vector2.ZERO)
		for i in range(1, 8):
			rectangle = rectangle.expand(camera.unproject_position(boite.get_endpoint(i)))
		volume["rectangle"] = rectangle.grow(5)
