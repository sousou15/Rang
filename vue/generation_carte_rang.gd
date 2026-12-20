@tool
extends RefCounted
## Fabrique les données indépendantes du rendu, sans publier dans le monde.

const RACINE_SCENES := "res://cartes/"
const RACINE_GENERATION := "res://donnees/cartes_generees"


static func chemin_ressource(scene: String) -> String:
	if not scene.begins_with(RACINE_SCENES) or not scene.ends_with(".tscn"):
		return ""
	if scene.simplify_path() != scene:
		return ""
	var relatif := scene.trim_prefix(RACINE_SCENES)
	if relatif.begins_with("templates/"):
		return ""
	return RACINE_GENERATION.path_join(relatif.get_basename() + ".tres")


static func construire(edition: Node3D, scene: String, nom: String,
		zone: String, coordonnees: Vector2i) -> Dictionary:
	var erreurs := PackedStringArray()
	var chemin := chemin_ressource(scene)
	if chemin.is_empty():
		erreurs.append("Dupliquer puis enregistrer la scène dans res://cartes/<zone>/, hors du dossier templates.")
	elif not FileAccess.file_exists(scene):
		erreurs.append("Enregistrer d'abord la scène : " + scene)
	if nom.strip_edges().is_empty():
		erreurs.append("Renseigner Nom Carte.")
	if zone.strip_edges().is_empty():
		erreurs.append("Renseigner Zone Carte.")
	var analyse: Dictionary = edition.analyser_marqueurs()
	erreurs.append_array(analyse["erreurs"])
	if not erreurs.is_empty():
		return {"erreurs": erreurs}

	var carte := CarteMonde.new()
	carte.nom = nom.strip_edges()
	carte.zone = zone.strip_edges()
	carte.coordonnees = coordonnees
	carte.plan = edition.construire_plan(analyse)
	carte.scene_decor = scene
	carte.sorties_configurees = true
	carte.sorties = analyse["sorties"]
	carte.case_arrivee = analyse["arrivee"]
	if not carte.est_case_libre(carte.case_arrivee):
		erreurs.append("Le point d'arrivée n'est pas libre.")
	for sortie in carte.sorties:
		if carte.direction_sortie(sortie) == Vector2i.ZERO:
			erreurs.append("Sortie invalide : %s" % str(sortie))

	# Une génération peut mettre à jour ses propres données, jamais celles
	# d'une autre scène. Les anciens atlas, dans donnees/monde, restent intacts.
	if FileAccess.file_exists(chemin):
		var precedente := ResourceLoader.load(chemin, "", ResourceLoader.CACHE_MODE_IGNORE) as CarteMonde
		if precedente == null or precedente.scene_decor != scene:
			erreurs.append("Le fichier existe déjà et appartient à une autre carte : " + chemin)
		else:
			# Cette option MMO appartient à la ressource publiée. La régénération
			# du plan ne doit pas réactiver les monstres d'une carte sécurisée.
			carte.groupes_monstres_actifs = precedente.groupes_monstres_actifs
	_verifier_coordonnees(RACINE_GENERATION, chemin, coordonnees, erreurs)
	return {"erreurs": erreurs, "carte": carte, "chemin": chemin}


static func _verifier_coordonnees(dossier: String, destination: String,
		coordonnees: Vector2i, erreurs: PackedStringArray) -> void:
	if not DirAccess.dir_exists_absolute(dossier):
		return
	for fichier in DirAccess.get_files_at(dossier):
		if not fichier.ends_with(".tres"):
			continue
		var chemin := dossier.path_join(fichier)
		if chemin == destination:
			continue
		var existante := ResourceLoader.load(chemin, "", ResourceLoader.CACHE_MODE_IGNORE) as CarteMonde
		if existante != null and existante.coordonnees == coordonnees:
			erreurs.append("Coordonnées %s déjà utilisées : %s" % [str(coordonnees), chemin])
	for sous_dossier in DirAccess.get_directories_at(dossier):
		_verifier_coordonnees(dossier.path_join(sous_dossier), destination, coordonnees, erreurs)


static func enregistrer(resultat: Dictionary) -> Error:
	if not resultat["erreurs"].is_empty() or not resultat.has("carte"):
		return ERR_INVALID_DATA
	var chemin: String = resultat["chemin"]
	var dossier := chemin.get_base_dir()
	var erreur := DirAccess.make_dir_recursive_absolute(dossier)
	if erreur != OK:
		return erreur
	return ResourceSaver.save(resultat["carte"], chemin)
