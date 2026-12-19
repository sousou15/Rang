extends Control
## Outil de production, à lancer avec F6 après l'import des GLB.
## Ne modifie jamais les scènes déjà présentes, ni les cartes.

const DOSSIER_DECOR := "res://decor"
const EPSILON := 0.00001

var rapport: RichTextLabel
var bilan: Label
var crees := 0
var ignores := 0
var echecs := 0


func _ready() -> void:
	var marge := MarginContainer.new()
	add_child(marge)
	marge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 32)
	var colonne := VBoxContainer.new()
	marge.add_child(colonne)
	colonne.add_theme_constant_override("separation", 16)

	var titre := Label.new()
	titre.text = "Rang — Bibliothèque de décors"
	titre.add_theme_font_size_override("font_size", 32)
	colonne.add_child(titre)

	bilan = Label.new()
	bilan.text = "Recherche des modèles dans decor/…"
	bilan.add_theme_font_size_override("font_size", 22)
	colonne.add_child(bilan)

	rapport = RichTextLabel.new()
	rapport.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rapport.selection_enabled = true
	rapport.add_theme_font_size_override("normal_font_size", 18)
	colonne.add_child(rapport)

	var aide := Label.new()
	aide.text = "Arrêter avec F8, puis glisser les nouvelles scènes .tscn dans une carte. Relancer F6 après chaque nouvel import."
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	colonne.add_child(aide)

	# Laisse l'interface s'afficher avant le traitement.
	_generer.call_deferred()


func _generer() -> void:
	if not OS.has_feature("editor"):
		bilan.text = "Cet outil doit être exécuté depuis l'éditeur Godot."
		return
	_parcourir(DOSSIER_DECOR)
	bilan.text = "%d créée(s)  |  %d déjà présente(s)  |  %d erreur(s)" % [
		crees, ignores, echecs
	]
	_journal(bilan.text)


func _parcourir(chemin: String) -> void:
	var dossier := DirAccess.open(chemin)
	if dossier == null:
		echecs += 1
		_journal("ERREUR — Dossier inaccessible : " + chemin)
		return

	for nom in dossier.get_files():
		if nom.begins_with(".") or nom.get_extension().to_lower() != "glb":
			continue
		_generer_scene(chemin.path_join(nom))

	for nom in dossier.get_directories():
		if nom.begins_with(".") or dossier.is_link(nom):
			continue
		_parcourir(chemin.path_join(nom))


func _generer_scene(source: String) -> void:
	var destination := source.get_basename() + ".tscn"
	if FileAccess.file_exists(destination):
		ignores += 1
		_journal("CONSERVÉE — " + destination)
		return

	if not ResourceLoader.exists(source, "PackedScene"):
		_echec(source, "modèle pas encore importé dans Godot")
		return
	var asset := ResourceLoader.load(source, "PackedScene") as PackedScene
	if asset == null:
		_echec(source, "impossible de charger le modèle")
		return

	var instance := asset.instantiate()
	if not instance is Node3D:
		if instance != null:
			instance.free()
		_echec(source, "la racine du modèle n'est pas un Node3D")
		return

	var modele := instance as Node3D
	var racine := Node3D.new()
	racine.name = source.get_file().get_basename().validate_node_name()
	var support := Node3D.new()
	support.name = "Support"
	racine.add_child(support)
	support.owner = racine
	modele.name = "Modele"
	support.add_child(modele)
	# Conserve le GLB comme instance liée, sans recopier ses maillages.
	modele.owner = racine

	var limites: Array[AABB] = []
	_collecter_limites(modele, Transform3D.IDENTITY, limites)
	if limites.is_empty():
		racine.free()
		_echec(source, "aucun maillage visible trouvé")
		return

	var boite := limites[0]
	for i in range(1, limites.size()):
		boite = boite.merge(limites[i])
	var largeur := maxf(boite.size.x, boite.size.z)
	if not boite.position.is_finite() or not boite.size.is_finite() or largeur <= EPSILON or boite.size.y <= EPSILON:
		racine.free()
		_echec(source, "dimensions du modèle invalides")
		return

	var taille := _taille_cible(source.get_file().get_basename())
	var facteur := minf(taille.x / largeur, taille.y / boite.size.y)
	var centre := boite.get_center()
	support.scale = Vector3.ONE * facteur
	support.position = -Vector3(centre.x, boite.position.y, centre.z) * facteur

	var scene := PackedScene.new()
	var erreur := scene.pack(racine)
	if erreur == OK:
		# Vérification supplémentaire pour ne pas écraser un fichier existant.
		if FileAccess.file_exists(destination):
			racine.free()
			ignores += 1
			_journal("CONSERVÉE — " + destination)
			return
		erreur = ResourceSaver.save(scene, destination)
	racine.free()

	if erreur != OK:
		_echec(source, "échec de sauvegarde : " + error_string(erreur))
		return

	crees += 1
	_journal("CRÉÉE — %s (%.2f × %.2f × %.2f m)" % [
		destination, boite.size.x * facteur, boite.size.y * facteur,
		boite.size.z * facteur
	])


# Calcul dans le repère du support, sans ajouter les modèles à l'arbre actif.
# Tient compte des transformations imbriquées de l'import GLB.
func _collecter_limites(noeud: Node, cumul: Transform3D, limites: Array[AABB]) -> void:
	var pose := cumul
	if noeud is Node3D:
		var spatial := noeud as Node3D
		if not spatial.visible:
			return
		pose = cumul * spatial.transform
	if noeud is MeshInstance3D:
		var mesh := noeud as MeshInstance3D
		if mesh.mesh != null:
			limites.append(pose * mesh.get_aabb())
	for enfant in noeud.get_children():
		_collecter_limites(enfant, pose, limites)


# (largeur horizontale maximale, hauteur maximale) en unités de la grille.
# Échelle uniforme : aucune déformation.
# Valeurs de départ uniquement : chaque scène et chaque instance reste éditable.
func _taille_cible(nom: String) -> Vector2:
	nom = nom.to_lower()
	match nom:
		"champi_picolor":
			return Vector2(3.2, 3.0)
		"champi_picolor_mauve":
			return Vector2(1.6, 1.7)
		"champi_picolor_rouge":
			return Vector2(1.0, 0.9)
	if "rocher" in nom or "pierre" in nom or "rock" in nom:
		return Vector2(0.98, 1.0)
	if "arbre" in nom or "champi" in nom or "tree" in nom:
		return Vector2(3.0, 3.0)
	if "pont" in nom or "bridge" in nom:
		return Vector2(4.0, 1.0)
	if "plante" in nom or "buisson" in nom or "roseau" in nom or "plant" in nom:
		return Vector2(1.5, 1.3)
	return Vector2(1.5, 1.5)


func _echec(source: String, raison: String) -> void:
	echecs += 1
	_journal("ERREUR — %s : %s" % [source, raison])


func _journal(message: String) -> void:
	print(message)
	rapport.add_text(message + "\n")
