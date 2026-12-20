extends Node

const EXPLORATION := preload("res://exploration/exploration.tscn")
var exploration: SceneExploration
var role := ""
var echecs := 0
var signatures := {}
var pas_recus := 0

func _ready() -> void:
	role = "Alice" if "--nom=Alice" in OS.get_cmdline_user_args() else "Bob"
	exploration = EXPLORATION.instantiate() as SceneExploration
	add_child(exploration)
	Reseau.mouvements_recus.connect(observer_pas)
	await executer()


func observer_pas(carte: Vector2i, changements: Array) -> void:
	for m in changements:
		if m.reste > 0:
			pas_recus += 1
			print("PAS ", carte, " ", m.id, "/", m.index, " ", m.depart, " -> ", m.cellule)


func verifier(condition: bool, message: String) -> bool:
	if not condition:
		push_error("%s : %s" % [role, message])
		echecs += 1
		get_tree().quit(1)
	return condition

func attendre(predicat: Callable, message: String, timeout := 12.0) -> bool:
	var fin := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < fin:
		if predicat.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return verifier(false, message)

func map_attendue(x: int) -> bool:
	return exploration.personnage != null and exploration.personnage.carte == Vector2i(x, 0) \
		and not exploration.en_transition and not exploration.en_marche.get(exploration.personnage.id, false)

func groupes_prets() -> bool:
	return exploration.vues_groupes != null and exploration.vues_groupes.groupes.size() == 3 \
		and exploration.vues_groupes.volumes.size() == 12


func verifier_groupes(x: int) -> bool:
	var g := exploration.vues_groupes
	var tailles := []
	var signature := []
	for donnees: Dictionary in g.instantane:
		tailles.append(donnees["taille"])
		var membres := []
		for m: Dictionary in donnees["membres"]:
			membres.append([m["monstre"], m["niveau"]])
		signature.append([donnees["id"], donnees["taille"], donnees["ancre"], membres])
	tailles.sort()
	if not verifier(tailles == [2, 4, 6], "composition des groupes"): return false
	if not verifier(g.get_child_count() == 12, "douze modèles seulement"): return false
	# Seules les données fixes doivent être identiques. Comparer les retours dans la même carte et les journaux Alice/Bob.
	var empreinte := str(signature).sha256_text()
	if signatures.has(x):
		if not verifier(signatures[x] == empreinte, "instantané changé au retour"): return false
	signatures[x] = empreinte
	print("GROUPES ", x, " ", empreinte)
	var volume: Dictionary = g.volumes[0]
	var point := exploration.camera.unproject_position(volume["boite"].get_center())
	var survol: Dictionary = g.monstre_survole(point, exploration.camera)
	if not verifier(not survol.is_empty(), "survol projeté d'un monstre"): return false
	var fiche: Dictionary = g.groupes[survol["id"]]
	exploration.hud_exploration.afficher_survol_groupe(fiche, survol["tete"])
	if not verifier(exploration.hud_exploration.fiche_groupe.visible,
		"infobulle de groupe"): return false
	exploration.hud_exploration.masquer_survol()
	return true


func verifier_decor(x: int) -> bool:
	if not verifier(map_attendue(x), "carte attendue %d" % x): return false
	if not verifier(exploration.grille.largeur == 19 and exploration.grille.hauteur == 19, "grille 19x19"): return false
	if not verifier(exploration.decor_naturel != null and exploration.decor_naturel.carte == exploration.carte, "même CarteMonde pour le décor"): return false
	var nb_fleches := 0
	for n in exploration.decor_naturel.sorties_visuelles.get_children():
		if n is MeshInstance3D:
			nb_fleches += 1
	if not verifier(nb_fleches == exploration.carte.directions_accessibles(exploration.cartes).size(), "nombre de sorties visibles %d" % nb_fleches): return false
	var vue: Node3D = exploration.vues[exploration.personnage.id]
	if not verifier(vue.position.is_equal_approx(exploration.grille.cellule_vers_position(exploration.personnage.cellule)), "personnage au centre de la case"): return false
	return true

func executer() -> void:
	if not await attendre(func(): return map_attendue(2) and exploration.vues.size() == 2, "deux joueurs sur Picolor 01"): return
	if not await attendre(groupes_prets, "groupes de la première carte"): return
	if not verifier_decor(2) or not verifier_groupes(2): return
	var positions := []
	for vue: Node3D in exploration.vues.values():
		positions.append(vue.position)
	if not verifier(positions[0] != positions[1], "les joueurs apparaissent sur des cases distinctes"): return
	print("TEST ", role, ": apparition distincte et présence OK")
	if not await attendre(func(): return pas_recus > 0, "Aucune marche reçue", 30.0): return
	var etapes := [[2,3,Vector2i(18,9)], [3,4,Vector2i(18,9)], [4,3,Vector2i(0,7)], [3,2,Vector2i(0,9)]]
	for etape in etapes:
		var origine: int = etape[0]
		var cible: int = etape[1]
		var sortie: Vector2i = etape[2]
		if role == "Alice":
			# Laisse Bob finir l'animation de sa transition avant de repartir.
			await get_tree().create_timer(3.8).timeout
		else:
			if not await attendre(func(): return map_attendue(origine) and exploration.vues.size() == 1, "Alice a quitté la carte", 14): return
		Reseau.envoyer_deplacement(sortie)
		if not await attendre(func(): return map_attendue(cible), "transition %d -> %d" % [origine,cible]): return
		if not await attendre(groupes_prets, "groupes de la carte %d" % cible): return
		if not verifier_decor(cible) or not verifier_groupes(cible): return
		if not await attendre(func(): return exploration.vues.size() == 2, "réunion sur la carte %d" % cible, 14): return
		print("TEST ", role, ": carte ", cible, " : transition et présence OK")
	# Alice reste connectée le temps que Bob confirme ses dernières assertions.
	await get_tree().create_timer(6.0 if role == "Alice" else 0.1).timeout
	print("TEST ", role, " SUCCES")
	get_tree().quit(echecs)
