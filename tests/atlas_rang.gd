extends Node3D
# Aperçu local : choisir une carte, T = bascule tactique, combat = moteur existant.
var cartes: Array[CarteMonde] = []
var decor: DecorCarteRang
var camera: Camera3D
var lumiere: DirectionalLight3D
var choix: OptionButton
var bouton_tactique: Button
var info: Label
var indice := 0

func _ready() -> void:
	for carte: CarteMonde in CarteMonde.charger_dossier("res://donnees/cartes_generees").values():
		if not carte.scene_decor.is_empty():
			cartes.append(carte)
	cartes.sort_custom(func(a: CarteMonde, b: CarteMonde): return a.scene_decor < b.scene_decor)
	camera = Camera3D.new()
	add_child(camera)
	camera.make_current()
	lumiere = DirectionalLight3D.new()
	add_child(lumiere)
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panneau := PanelContainer.new()
	panneau.position = Vector2(18, 18)
	canvas.add_child(panneau)
	var marge := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 10)
	panneau.add_child(marge)
	var colonne := VBoxContainer.new()
	marge.add_child(colonne)
	var ligne := HBoxContainer.new()
	colonne.add_child(ligne)
	choix = OptionButton.new()
	choix.custom_minimum_size.x = 390
	ligne.add_child(choix)
	for carte in cartes:
		choix.add_item("%s — %s %s" % [carte.zone, carte.nom, carte.coordonnees])
	choix.item_selected.connect(afficher)
	bouton_tactique = Button.new()
	bouton_tactique.text = "Mode tactique (T)"
	bouton_tactique.toggle_mode = true
	ligne.add_child(bouton_tactique)
	bouton_tactique.toggled.connect(basculer)
	var combat := Button.new()
	combat.text = "Tester le combat"
	ligne.add_child(combat)
	combat.pressed.connect(tester_combat)
	info = Label.new()
	colonne.add_child(info)
	if not cartes.is_empty():
		# Commence par les Bois de Picolor.
		for i in cartes.size():
			if cartes[i].scene_decor.ends_with("picolor_01.tscn"):
				indice = i
				break
		choix.select(indice)
		afficher(indice)

func afficher(i: int) -> void:
	indice = i
	if is_instance_valid(decor):
		decor.hide()
		decor.queue_free()
	var scene := load(cartes[i].scene_decor) as PackedScene
	decor = scene.instantiate() as DecorCarteRang
	add_child(decor)
	decor.cadrer_camera(camera)
	decor.regler_lumiere(lumiere)
	decor.changer_mode(bouton_tactique.button_pressed)
	info.text = "%d obstacles • %d cases d'eau • %d sorties | %d/%d" % [
		decor.grille.obstacles.size(), decor.grille.trous.size(), cartes[i].sorties.size(), i + 1, cartes.size()]

func basculer(actif: bool) -> void:
	if is_instance_valid(decor):
		decor.changer_mode(actif)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		bouton_tactique.button_pressed = not bouton_tactique.button_pressed

func tester_combat() -> void:
	if cartes.is_empty():
		return
	var composition := load("res://donnees/combats/combat_test.tres").duplicate() as CompositionCombat
	composition.carte = cartes[indice]
	var scene := load("res://main.tscn") as PackedScene
	var combat := scene.instantiate() as SceneCombat
	combat.composition = composition
	var arbre := get_tree()
	arbre.root.add_child(combat)
	arbre.current_scene = combat
	queue_free()
