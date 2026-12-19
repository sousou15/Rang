extends SceneTree
func _initialize() -> void:
	executer.call_deferred()
func executer() -> void:
	var composition := load("res://donnees/combats/combat_test.tres").duplicate() as CompositionCombat
	composition.carte = load("res://donnees/monde/bois_picolor/picolor_10.tres") as CarteMonde
	var scene := load("res://main.tscn") as PackedScene
	var combat := scene.instantiate() as SceneCombat
	combat.composition = composition
	root.add_child(combat)
	current_scene = combat
	await process_frame
	if combat.etat == null or combat.decor_naturel == null or not combat.decor_naturel.mode_tactique or combat.plateau.dalles.is_empty():
		push_error("Échec du combat sur une carte du monde.")
		quit(1)
		return
	print("OK Combat sur le Pont des Reflets, même plan et décor, ", combat.etat.entites.size(), " combattants.")
	quit()
