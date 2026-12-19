extends Node
## Images cartographiques partagées par les deux vues, une par carte.
## La caméra dédiée photographie le rectangle de jeu à la verticale
## (X vers l'est, Z vers le sud). Aucun joueur ni HUD dans son World3D.

signal images_modifiees

const RESOLUTION := 480
const LARGEUR_RACCORD := 24
const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var cartes: Dictionary = {}
var images := {}
var captures := {}
var limites := Rect2i()
var file: Array[Vector2i] = []
var capture_en_cours := false


func initialiser(p_cartes: Dictionary, priorite: Vector2i) -> void:
	cartes = p_cartes
	images.clear()
	captures.clear()
	limites = Rect2i()
	file.clear()
	for coord: Vector2i in cartes:
		var carte: CarteMonde = cartes[coord]
		var rect := Rect2i(coord, Vector2i.ONE)
		limites = rect if images.is_empty() else limites.merge(rect)
		# Aperçu immédiat en attendant la photographie, notamment pour
		# les tests headless ou les anciennes cartes sans scène 3D.
		images[coord] = image_du_plan(carte)
		if not carte.scene_decor.is_empty():
			file.append(coord)
	if priorite in file:
		file.erase(priorite)
		file.push_front(priorite)
	images_modifiees.emit()
	if DisplayServer.get_name() != "headless":
		generer.call_deferred()


func image_du_plan(carte: CarteMonde) -> Texture2D:
	var ls := carte.lignes()
	var image := Image.create_empty(
		maxi(1, carte.largeur()), maxi(1, carte.hauteur()),
		false, Image.FORMAT_RGBA8
	)
	image.fill(Color("#263438"))
	for y in ls.size():
		for x in ls[y].length():
			var couleur := Color("#6a8566")
			match ls[y][x]:
				"#": couleur = Color("#405e48")
				"o": couleur = Color("#396e79")
				"x": couleur = Color("#263438")
			image.set_pixel(x, y, couleur)
	image.resize(RESOLUTION, RESOLUTION, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)


func position_monde(coord: Vector2i, position_locale: Vector3) -> Vector2:
	var carte := cartes.get(coord) as CarteMonde
	if carte == null:
		return Vector2(coord) + Vector2(0.5, 0.5)
	var dimensions := Vector2(maxi(1, carte.largeur()), maxi(1, carte.hauteur()))
	var position := Vector2(position_locale.x, position_locale.z)
	return Vector2(coord) + (position + dimensions * 0.5) / dimensions


func generer() -> void:
	if capture_en_cours:
		return
	capture_en_cours = true
	while not file.is_empty() and is_inside_tree():
		var coord: Vector2i = file.pop_front()
		var carte: CarteMonde = cartes[coord]
		var viewport := creer_capture(carte)
		if viewport == null:
			continue
		# Laisse les ressources de bruit, l'éclairage et les matériaux
		# du décor s'initialiser avant la lecture de la texture.
		for i in 3:
			await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		if image != null and not image.is_empty():
			enregistrer_capture(coord, image)
		viewport.queue_free()
		await get_tree().process_frame
	capture_en_cours = false


# Les photos des scènes restent intactes. Seule leur représentation dans
# l'atlas reçoit un léger fondu à proximité des cartes adjacentes.
func enregistrer_capture(coord: Vector2i, image: Image) -> void:
	image.convert(Image.FORMAT_RGBA8)
	if image.get_size() != Vector2i(RESOLUTION, RESOLUTION):
		image.resize(RESOLUTION, RESOLUTION, Image.INTERPOLATE_BILINEAR)
	captures[coord] = image
	actualiser_raccords(coord)
	for direction in DIRECTIONS:
		if captures.has(coord + direction):
			actualiser_raccords(coord + direction)
	images_modifiees.emit()


func actualiser_raccords(coord: Vector2i) -> void:
	var source: Image = captures[coord]
	var image := source.duplicate() as Image
	for direction in DIRECTIONS:
		var voisine := captures.get(coord + direction) as Image
		if voisine == null:
			continue
		for profondeur in LARGEUR_RACCORD:
			var poids := 0.5 * smoothstep(
				0.0, 1.0, 1.0 - float(profondeur) / (LARGEUR_RACCORD - 1))
			for lateral in RESOLUTION:
				var p := Vector2i(lateral, profondeur)
				var q := Vector2i(lateral, RESOLUTION - 1 - profondeur)
				match direction:
					Vector2i.DOWN:
						p = Vector2i(lateral, RESOLUTION - 1 - profondeur)
						q = Vector2i(lateral, profondeur)
					Vector2i.LEFT:
						p = Vector2i(profondeur, lateral)
						q = Vector2i(RESOLUTION - 1 - profondeur, lateral)
					Vector2i.RIGHT:
						p = Vector2i(RESOLUTION - 1 - profondeur, lateral)
						q = Vector2i(profondeur, lateral)
				# L'autre image est reflétée sur cette courte bande. Le
				# mélange atteint exactement 50 % sur la jointure.
				image.set_pixelv(p, image.get_pixelv(p).lerp(
					voisine.get_pixelv(q), poids))
	images[coord] = ImageTexture.create_from_image(image)


func creer_capture(carte: CarteMonde) -> SubViewport:
	if not ResourceLoader.exists(carte.scene_decor, "PackedScene"):
		return null
	var scene := load(carte.scene_decor) as PackedScene
	if scene == null:
		return null
	var instance := scene.instantiate()
	if not instance is DecorCarteRang:
		instance.free()
		return null
	var decor := instance as DecorCarteRang
	var largeur := maxi(carte.largeur(), 1)
	var hauteur := maxi(carte.hauteur(), 1)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(
		maxi(1, roundi(float(RESOLUTION) * largeur / hauteur)), RESOLUTION
	)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	decor.carte = carte
	viewport.add_child(decor)
	decor.changer_mode(false)
	if is_instance_valid(decor.sorties_visuelles):
		decor.sorties_visuelles.hide()
	var camera := Camera3D.new()
	viewport.add_child(camera)
	# On réutilise uniquement l'environnement de la caméra habituelle,
	# puis on remplace complètement son cadrage par celui de l'atlas.
	decor.cadrer_camera(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = float(hauteur)
	camera.position = Vector3(0, 60, 0)
	camera.rotation_degrees = Vector3(-90, 0, 0)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.far = 150.0
	camera.make_current()
	var lumiere := DirectionalLight3D.new()
	viewport.add_child(lumiere)
	decor.regler_lumiere(lumiere)
	return viewport
