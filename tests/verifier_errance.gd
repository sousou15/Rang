extends SceneTree

const ERRANCE := preload("res://monde/errance.gd")
const VUES := preload("res://exploration/vues_groupes.gd")
var erreurs := 0


func _initialize() -> void:
	executer.call_deferred()


func verifier(ok: bool, message: String) -> void:
	if not ok:
		erreurs += 1
		if erreurs < 10:
			push_error(message)


func executer() -> void:
	# Deux trios distincts, chacun des membres a pourtant un voisin.
	var trios := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2),
		Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2)]
	verifier(not ERRANCE.compact(trios), "Deux trios acceptés")
	var monde := ServeurMonde.new()
	monde.hasard_groupes.seed = 123456
	monde.hasard_errance.seed = 314159
	if not monde.charger_cartes("res://donnees/cartes_generees", Vector2i(2, 0)):
		quit(1)
		return
	var joueur := monde.connecter("Alice", "flambeur")
	var i := monde.instance(joueur.carte)
	var vues := VUES.new()
	root.add_child(vues)
	vues.afficher(i.carte, i.grille, i.instantane_groupes())
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(10, 10, 10)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.0
	vues.monstre_survole(Vector2.ZERO, camera)
	var nombre := 0
	var engagement := false
	for t in range(0, 600000, 100):
		var changements := ERRANCE.actualiser(monde, i, t)
		if changements.is_empty():
			continue
		vues.appliquer(i.grille, changements)
		vues._process(0.15)
		vues.monstre_survole(Vector2.ZERO, camera)
		for m in changements:
			if m.reste == 0:
				continue
			nombre += 1
			var vue: EntiteVue = vues.vues[m.id][m.index]
			verifier(vue.position != i.grille.cellule_vers_position(m.cellule), "Téléportation")
			for volume in vues.volumes:
				if volume.vue == vue:
					verifier(volume.pose == vue.global_transform, "Survol immobile")
			verifier(i.segment_praticable(m.depart, m.cellule), "Obstacle traversé")
			verifier(i.carte.direction_sortie(m.cellule) == Vector2i.ZERO, "Sortie occupée")
		vues._process(1.0)
		var occupees := {}
		for g: GroupeMonstres in i.groupes.values():
			var fins := []
			var debuts := []
			for m in g.membres:
				fins.append(m.cellule)
				debuts.append(m.get("depart", m.cellule))
				verifier(i.grille.distance(m.cellule, g.ancre) <= 3, "Hors rayon")
				for c in [m.cellule] + m.get("trajet", []):
					verifier(not occupees.has(c), "Chevauchement")
					occupees[c] = true
			verifier(ERRANCE.compact(fins, debuts), "Rupture du groupe")
		if not engagement and changements[0].reste > 0:
			var id: int = changements[0].id
			verifier(monde.engager(joueur.id, id) == "", "Engagement en marche")
			verifier(not i.groupes.has(id), "Groupe encore visible")
			vues.afficher(i.carte, i.grille, i.instantane_groupes())
			verifier(not vues.vues.has(id), "Vue fantôme")
			monde.quitter_combat(joueur.id, monde.combat_par_joueur[joueur.id])
			verifier(i.groupes.has(id), "Groupe non restauré")
			vues.afficher(i.carte, i.grille, i.instantane_groupes())
			engagement = true
	verifier(engagement and nombre > 20, "Marche insuffisante")
	monde.deconnecter(joueur.id)
	var avant := i.instantane_groupes()
	verifier(ERRANCE.actualiser(monde, i, 900000).is_empty(), "Carte vide active")
	verifier(avant == i.instantane_groupes(), "Carte vide modifiée")
	print("Errance : ", nombre, " déplacements, ", erreurs, " erreurs")
	quit(1 if erreurs else 0)
