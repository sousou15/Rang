@tool
extends "res://decor/effets/effet_chromatique_base.gd"

const SHADER := preload("res://decor/effets/rayons_canopee.gdshader")
@export_group("Rayons de canopée")
@export var couleur := Color(1.0, 0.84, 0.49, 1.0)
@export_range(2, 8, 1) var nombre_rayons := 5
@export_range(0.0, 0.8, 0.01) var intensite := 0.24
@export_range(2.0, 20.0, 0.1) var hauteur := 7.0
@export_range(0.2, 3.0, 0.05) var largeur := 1.05
@export var etendue_sol := Vector2(4.5, 3.5)
@export var decalage_source := Vector2(-2.8, -2.0)
@export_range(0.0, 1.0, 0.01) var vitesse := 0.16
@export_group("Éclairage facultatif")
@export var eclairer_sol := true
@export_range(0.0, 6.0, 0.05) var energie_lumiere := 0.8

func _reglages() -> Array:
	return [couleur, nombre_rayons, intensite, hauteur, largeur,
		etendue_sol, decalage_source, vitesse, eclairer_sol, energie_lumiere]

func _construire() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := clampi(nombre_rayons, 2, 8)
	for i in range(n):
		var angle := float(i) * 2.399963 + _phase
		var rayon := sqrt((float(i) + 0.25) / float(n)) * 0.5
		var bas := Vector3(cos(angle) * rayon * etendue_sol.x, 0.08, sin(angle) * rayon * etendue_sol.y)
		var haut := bas + Vector3(decalage_source.x, hauteur * (0.84 + 0.045 * (i % 4)),
			decalage_source.y)
		var axe := (haut - bas).normalized()
		var lateral := axe.cross(Vector3.FORWARD).normalized()
		if lateral.length_squared() < 0.01:
			lateral = axe.cross(Vector3.RIGHT).normalized()
		var largeur_rayon := largeur * (0.65 + float(i % 3) * 0.19)
		for j in range(2):
			var dir := lateral.rotated(axe, float(j) * PI * 0.5) * largeur_rayon * 0.5
			var h := dir * 0.46
			var points := [bas - dir, bas + dir, haut + h,
				bas - dir, haut + h, haut - h]
			var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in range(points.size()):
				surface.set_uv(uvs[k])
				surface.add_vertex(points[k])
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("couleur", couleur)
	mat.set_shader_parameter("intensite", intensite * 0.65)
	mat.set_shader_parameter("vitesse", vitesse)
	mat.set_shader_parameter("phase", _phase)
	_ajouter_mesh("Faisceaux", surface.commit(), mat)
	if eclairer_sol and energie_lumiere > 0.0:
		# Une seule lumière pour tous les rayons, sans ombres coûteuses.
		var spot := SpotLight3D.new()
		spot.name = "Lumiere"
		var pos := Vector3(decalage_source.x, hauteur, decalage_source.y)
		var direction := (-pos).normalized()
		var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
		spot.transform = Transform3D(Basis.looking_at(direction, up), pos)
		spot.light_color = couleur
		spot.light_energy = energie_lumiere
		spot.spot_range = pos.length() + 4.0
		spot.spot_angle = clampf(rad_to_deg(atan2(maxf(etendue_sol.x, etendue_sol.y) * 0.63,
			maxf(pos.length(), 0.1))), 8.0, 45.0)
		spot.spot_attenuation = 0.9
		spot.shadow_enabled = false
		_visuel.add_child(spot)
