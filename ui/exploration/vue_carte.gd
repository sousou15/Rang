extends Control
## Surface commune : coordonnées de cartes continues, pas d'espacement
## entre les tuiles. Le zoom s'exprime en pixels par carte.

const FOND := Color("#172327")

var cartographie: Node
var position_joueur := Vector2.ZERO
var coord_joueur := Vector2i.ZERO
var centre := Vector2.ZERO
var zoom := 200.0
var miniature := false
var glisse := false
var ajustement_auto := true


func initialiser(source: Node, p_miniature: bool) -> void:
	cartographie = source
	miniature = p_miniature
	mouse_filter = Control.MOUSE_FILTER_IGNORE if miniature else Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cartographie.images_modifiees.connect(queue_redraw)
	resized.connect(_redimensionner)
	if not miniature:
		ajuster()


func _redimensionner() -> void:
	if miniature:
		zoom = minf(size.x, size.y) * 0.9
	elif ajustement_auto:
		ajuster()
	queue_redraw()


func situer(coord: Vector2i, locale: Vector3) -> void:
	var position: Vector2 = cartographie.position_monde(coord, locale)
	if coord == coord_joueur and position.is_equal_approx(position_joueur):
		return
	position_joueur = position
	coord_joueur = coord
	if miniature:
		centre = position_joueur
	queue_redraw()


func ajuster() -> void:
	var limites: Rect2i = cartographie.limites
	if limites.size.x == 0 or limites.size.y == 0:
		return
	centre = Vector2(limites.position) + Vector2(limites.size) * 0.5
	var disponible := (size - Vector2(80, 80)).max(Vector2(80, 80))
	zoom = minf(disponible.x / limites.size.x, disponible.y / limites.size.y)
	zoom = maxf(zoom, 24.0)
	ajustement_auto = true
	queue_redraw()


func recentrer() -> void:
	centre = position_joueur
	ajustement_auto = false
	queue_redraw()


func modifier_zoom(facteur: float, point := Vector2(-1, -1)) -> void:
	if point.x < 0:
		point = size * 0.5
	var avant := centre + (point - size * 0.5) / zoom
	zoom = clampf(zoom * facteur, 24.0, 1800.0)
	centre = avant - (point - size * 0.5) / zoom
	ajustement_auto = false
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if miniature:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			glisse = event.pressed
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			modifier_zoom(1.2, event.position)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			modifier_zoom(1.0 / 1.2, event.position)
			accept_event()
	elif event is InputEventMouseMotion and glisse:
		centre -= event.relative / zoom
		ajustement_auto = false
		queue_redraw()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		glisse = false


func projeter(monde: Vector2) -> Vector2:
	return (monde - centre) * zoom + size * 0.5


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FOND)
	if cartographie == null:
		return
	for coord: Vector2i in cartographie.images:
		var rectangle := Rect2(projeter(Vector2(coord)), Vector2.ONE * zoom)
		if not rectangle.intersects(Rect2(Vector2.ZERO, size)):
			continue
		draw_texture_rect(cartographie.images[coord], rectangle, false)
	var point := projeter(position_joueur)
	var rayon := 5.0 if miniature else 7.0
	draw_circle(point, rayon + 4.0, Color("#1b1120e6"), true, -1.0, true)
	draw_circle(point, rayon + 1.0, Color("#f7d197"), true, -1.0, true)
	draw_circle(point, rayon - 1.0, Color("#d453a6"), true, -1.0, true)
