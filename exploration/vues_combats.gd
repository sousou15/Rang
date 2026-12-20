extends Node3D
const MARQUEUR := preload("res://exploration/marqueur_combat.gd")
var combats := {}
var vues := {}


func vider() -> void:
	for paire in vues.values():
		for n in paire:
			n.hide()
			n.queue_free()
	vues.clear()
	combats.clear()


func afficher(grille: Grille, donnees: Array) -> void:
	combats.clear()
	for d in donnees:
		var id: int = d["id"]
		combats[id] = d
		if not vues.has(id):
			var paire := []
			for allie in [true, false]:
				var n := MARQUEUR.new()
				add_child(n)
				n.construire(allie)
				n.position = grille.cellule_vers_position(d["fanal"] if allie else d["griffe"])
				paire.append(n)
			vues[id] = paire
	for id in vues.keys():
		if not combats.has(id):
			for n in vues[id]:
				n.hide()
				n.queue_free()
			vues.erase(id)


func survoler(souris: Vector2, camera: Camera3D) -> Dictionary:
	var resultat := {}
	var distance := INF
	for id in vues:
		for i in range(2):
			var n: Node3D = vues[id][i]
			var pieds := camera.unproject_position(n.global_position)
			var tete := camera.unproject_position(n.global_position + Vector3.UP * 2.05)
			var centre := (pieds + tete) * 0.5
			var h := maxf(absf(pieds.y - tete.y), 20.0)
			var taille := Vector2(maxf(h * 0.95, 24.0), h + 28.0)
			var rect := Rect2(centre - taille * 0.5, taille)
			var prof := camera.global_position.distance_squared_to(n.global_position)
			if rect.has_point(souris) and prof < distance:
				distance = prof
				resultat = {"id": id, "allie": i == 0, "tete": tete}
	return resultat
