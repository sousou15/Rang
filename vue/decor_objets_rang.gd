class_name DecorObjetsRang
extends RefCounted
# Modèles normalisés après rotation et substituts naturels pour les GLB absents.

static func boite_maillages(support: Node3D) -> AABB:
	var inverse := support.global_transform.affine_inverse()
	var boite := AABB()
	var trouve := false
	for enfant in support.find_children("*", "MeshInstance3D", true, false):
		var m := enfant as MeshInstance3D
		if m.mesh == null:
			continue
		var limites := (inverse * m.global_transform) * m.get_aabb()
		boite = boite.merge(limites) if trouve else limites
		trouve = true
	return boite


static func materiau(couleur: Color, lueur := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = couleur
	mat.roughness = 0.87
	if lueur > 0.0:
		mat.emission_enabled = true
		mat.emission = couleur
		mat.emission_energy_multiplier = lueur
	return mat


static func ajouter_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3,
		p_scale := Vector3.ONE, rotation_objet := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.scale = p_scale
	m.rotation = rotation_objet
	parent.add_child(m)
	return m


static func creer_substitut(type: String, couleur_rocher: Color, couleur_plante: Color,
		couleur_accent: Color) -> Node3D:
	var racine := Node3D.new()
	var pierre := materiau(couleur_rocher)
	var plante := materiau(couleur_plante)
	var accent := materiau(couleur_accent, 0.10)
	if type == "cristal":
		for i in 3:
			var h := 1.4 - i * 0.28
			var prisme := CylinderMesh.new()
			prisme.radial_segments = 6
			prisme.top_radius = 0.20
			prisme.bottom_radius = 0.27
			prisme.height = h
			var x := (i - 1) * 0.38
			ajouter_mesh(racine, prisme, accent, Vector3(x, h * 0.5, 0.05 * i))
			var pointe := CylinderMesh.new()
			pointe.radial_segments = 6
			pointe.top_radius = 0
			pointe.bottom_radius = 0.20
			pointe.height = 0.32
			ajouter_mesh(racine, pointe, accent, Vector3(x, h + 0.16, 0.05 * i))
	elif type == "arbre" or type == "champi":
		var tronc := CylinderMesh.new()
		tronc.top_radius = 0.15
		tronc.bottom_radius = 0.25
		tronc.height = 1.55
		ajouter_mesh(racine, tronc, pierre, Vector3(0, 0.77, 0))
		var couronne := SphereMesh.new()
		couronne.radial_segments = 12
		couronne.rings = 6
		ajouter_mesh(racine, couronne, accent, Vector3(0, 1.70, 0), Vector3(1.8, 0.72, 1.65))
		if type == "arbre":
			ajouter_mesh(racine, couronne, plante, Vector3(0.43, 1.53, 0.16), Vector3(1.22, 0.52, 1.2))
	elif type == "plante" or type == "roseau":
		var feuille := SphereMesh.new()
		feuille.radial_segments = 8
		feuille.rings = 4
		for i in 5:
			var angle := TAU * float(i) / 5.0
			var dir := Vector3(cos(angle), 0, sin(angle))
			var m := ajouter_mesh(racine, feuille, plante if i % 2 == 0 else accent,
				dir * 0.17 + Vector3(0, 0.40, 0), Vector3(0.20, 0.92, 0.14))
			m.rotation.y = -angle
			m.rotation.z = -0.50 if type == "plante" else -0.15
	else:
		var bloc := SphereMesh.new()
		bloc.radial_segments = 7
		bloc.rings = 4
		ajouter_mesh(racine, bloc, pierre, Vector3(0, 0.38, 0), Vector3(1.0, 0.78, 0.95),
			Vector3(0.04, 0.25, 0.10))
		ajouter_mesh(racine, bloc, plante, Vector3(0.18, 0.60, 0.04), Vector3(0.48, 0.26, 0.50))
	return racine
