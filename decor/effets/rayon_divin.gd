@tool
extends "res://decor/effets/effet_ambiance.gd"

const SHADER := preload("res://decor/effets/rayon_divin.gdshader")

@export_group("Rayon")
@export var couleur := Color(1.0, 0.81, 0.46, 1.0)
@export_range(0.0, 1.0, 0.01) var intensite := 0.32
@export_range(2.0, 30.0, 0.1) var hauteur := 9.0
@export_range(0.4, 10.0, 0.1) var largeur := 3.8
@export var decalage_source := Vector2(-3.0, -2.0)
@export_range(0.0, 0.6, 0.01) var vitesse := 0.12
@export_group("Éclairage du décor")
@export var eclairer_sol := true
@export_range(0.0, 8.0, 0.05) var energie_lumiere := 1.8
@export var ombres := false

func _reglages() -> Array:
	return [couleur, intensite, hauteur, largeur, decalage_source, vitesse,
		eclairer_sol, energie_lumiere, ombres, visible_en_combat]

func _actualiser() -> void:
	if not has_node("Faisceau") or not has_node("Lumiere"):
		return
	var faisceau := $Faisceau as MeshInstance3D
	var lumiere := $Lumiere as SpotLight3D
	var bas := Vector3(0, 0.12, 0)
	var haut := Vector3(decalage_source.x, maxf(hauteur, 2.0), decalage_source.y)
	var axe := (haut - bas).normalized()
	var perpendiculaire := axe.cross(Vector3.FORWARD).normalized()
	# Trois plans souples croisés : visibles sous tous les angles, sans
	# nécessiter d'activer le brouillard volumétrique global.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var lateral := perpendiculaire.rotated(axe, float(i) * PI / 3.0)
		var large := lateral * maxf(largeur, 0.4) * 0.5
		var etroit := large * 0.32
		var points := [
			bas - large, bas + large, haut + etroit,
			bas - large, haut + etroit, haut - etroit
		]
		var uvs := [
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
			Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)
		]
		for j in range(points.size()):
			surface.set_uv(uvs[j])
			surface.add_vertex(points[j])
	faisceau.mesh = surface.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = 3
	mat.set_shader_parameter("couleur", couleur)
	# La superposition des plans doit rester légère.
	mat.set_shader_parameter("intensite", intensite * 0.56)
	mat.set_shader_parameter("vitesse", vitesse)
	faisceau.material_override = mat
	var direction := (bas - haut).normalized()
	var up := Vector3.UP
	if absf(direction.dot(up)) > 0.99:
		up = Vector3.FORWARD
	lumiere.transform = Transform3D(Basis.looking_at(direction, up), haut)
	lumiere.light_color = couleur
	lumiere.light_energy = energie_lumiere
	lumiere.spot_range = (haut - bas).length() + 5.0
	lumiere.spot_angle = clampf(rad_to_deg(atan2(largeur * 0.62, (haut - bas).length())), 5.0, 50.0)
	lumiere.spot_attenuation = 0.8
	lumiere.spot_angle_attenuation = 1.4
	lumiere.shadow_enabled = ombres

func _appliquer_visibilite(montrer: bool) -> void:
	if has_node("Faisceau"):
		$Faisceau.visible = montrer and intensite > 0.0
	if has_node("Lumiere"):
		$Lumiere.visible = montrer and eclairer_sol and energie_lumiere > 0.0
