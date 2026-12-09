class_name MarqueursPrets
extends Node2D

var positions: Array[Vector2] = []
var animation := 0.0


func _ready() -> void:
	z_index = 30


func actualiser(
	etat: EtatCombat,
	camera: Camera3D,
	noeuds: Dictionary,
	delta: float
) -> void:
	positions.clear()

	animation += delta * 3.0

	if etat.phase != EtatCombat.Phase.PLACEMENT:
		queue_redraw()
		return

	for entite in etat.entites:
		if not etat.est_pret(entite):
			continue

		if not noeuds.has(entite):
			continue

		var vue: EntiteVue = noeuds[entite]

		var tete := (
			vue.global_position
			+ Vector3.UP * vue.hauteur()
		)

		if camera.is_position_behind(tete):
			continue

		var point := camera.unproject_position(tete)

		point.y -= 32.0
		point.y += sin(animation) * 4.0

		positions.append(point)

	queue_redraw()


func _draw() -> void:
	for point in positions:
		draw_set_transform(
			point,
			deg_to_rad(35.0),
			Vector2.ONE
		)

		# Manche en bois.
		draw_rect(
			Rect2(-3, -18, 6, 27),
			Color("#ad8050")
		)

		draw_rect(
			Rect2(-3, -18, 6, 27),
			Color("#69492f"),
			false,
			1.0
		)

		# Bague en laiton.
		draw_rect(
			Rect2(-5, 5, 10, 7),
			Color("#d8b475")
		)

		# Poils recouverts de peinture.
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(-5, 12),
				Vector2(5, 12),
				Vector2(5, 19),
				Vector2(0, 25),
				Vector2(-5, 19)
			]),
			Color("#bc79e5")
		)

		# Petite goutte.
		draw_circle(
			Vector2(0, 30),
			2.0,
			Color("#bc79e5")
		)

	draw_set_transform(
		Vector2.ZERO,
		0.0,
		Vector2.ONE
	)
