extends Node3D
# Fanal de Rang et griffes de pigment. Maillages légers, effets uniquement clients.
const TURQUOISE := Color("#4ce9d5")
const ROUGE := Color("#ff412e")
const LAITON := Color("#b98844")
const SOL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform vec4 teinte : source_color;
void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	float a = atan(p.y, p.x);
	float s = abs(fract(a * 1.2732395 + 0.5) - 0.5);
	float secteur = 1.0 - smoothstep(0.40, 0.465, s);
	float corps = (1.0 - smoothstep(0.043, 0.048, abs(r - 0.365))) * secteur;
	float bord = (1.0 - smoothstep(0.048, 0.058, abs(r - 0.365))) * (1.0 - smoothstep(0.44, 0.49, s));
	float liseret = (1.0 - smoothstep(0.002, 0.007, abs(r - 0.271)));
	float pointe = (1.0 - smoothstep(0.04, 0.105, s)) * smoothstep(0.403, 0.417, r)
		* (1.0 - smoothstep(0.46 - 0.35*s, 0.475 - 0.35*s, r));
	float halo = exp(-abs(r - 0.365) * 29.0) * 0.16;
	float pulse = 0.92 + 0.08 * sin(TIME * 2.4);
	ALBEDO = mix(teinte.rgb * 0.20, mix(teinte.rgb, vec3(1.0), 0.12), max(max(corps, liseret), pointe));
	ALPHA = clamp(max(bord * 0.95, max(corps, max(liseret, pointe))) * pulse + halo, 0.0, 1.0);
}
"""
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform vec4 teinte : source_color;
void fragment() {
	float r = length((UV - vec2(0.5)) * vec2(2.0));
	ALBEDO = teinte.rgb;
	ALPHA = 0.10 * pow(max(0.0, 1.0-r), 2.0);
}
"""
var flottant: Node3D
var phase := 0.0
var est_fanal := false


func construire(allie: bool) -> void:
	est_fanal = allie
	var teinte := TURQUOISE if allie else ROUGE
	var sol := PlaneMesh.new()
	sol.size = Vector2(2.65, 2.65)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SOL_SHADER
	mat.set_shader_parameter("teinte", teinte)
	poser(sol, mat, Vector3(0, 0.045, 0), self)
	flottant = Node3D.new()
	add_child(flottant)
	flottant.rotation.y = PI / 4.0
	flottant.scale = Vector3.ONE * 1.12
	var halo := QuadMesh.new()
	halo.size = Vector2(1.95, 2.0)
	var halo_mat := ShaderMaterial.new()
	halo_mat.shader = Shader.new()
	halo_mat.shader.code = HALO_SHADER
	halo_mat.set_shader_parameter("teinte", teinte)
	poser(halo, halo_mat, Vector3(0, 1.08, -0.15), flottant)
	if allie:
		construire_fanal()
	else:
		construire_griffes()
	phase = randf() * TAU


func matiere(c: Color, emissif := false, force := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.45
	if emissif:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = force
	else:
		m.metallic = 0.65
	return m


func poser(mesh: Mesh, mat: Material, p: Vector3, parent: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = p
	parent.add_child(n)
	return n


func anneau(y: float, rayon: float, epaisseur: float, mat: Material) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = rayon - epaisseur
	mesh.outer_radius = rayon + epaisseur
	mesh.rings = 24
	mesh.ring_segments = 8
	poser(mesh, mat, Vector3(0, y, 0), flottant)


func sphere(p: Vector3, taille: Vector3, mat: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 8
	poser(mesh, mat, p, flottant).scale = taille


func barre(a: Vector3, b: Vector3, rayon: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = rayon
	mesh.bottom_radius = rayon
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 8
	var n := poser(mesh, mat, (a + b) * 0.5, flottant)
	n.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


func construire_fanal() -> void:
	var bronze := matiere(LAITON)
	var cuivre := matiere(Color("#765039"))
	var lumiere := matiere(Color("#23bead"), true, 0.25)
	var coeur := matiere(Color("#caffeb"), true, 0.15)
	anneau(0.43, 0.34, 0.055, cuivre)
	anneau(0.49, 0.29, 0.045, bronze)
	anneau(0.92, 0.40, 0.043, bronze)
	anneau(1.40, 0.28, 0.055, bronze)
	anneau(1.48, 0.21, 0.045, cuivre)
	sphere(Vector3(0, 0.94, 0), Vector3(0.59, 0.86, 0.59), lumiere)
	sphere(Vector3(0, 0.97, 0.23), Vector3(0.22, 0.51, 0.20), coeur)
	# Le grand croissant de laiton est la silhouette reconnaissable du fanal.
	var precedent_arc := Vector3(0.16, 0.31, 0.04)
	for i in range(1, 21):
		var t := float(i) / 20.0
		var u := 1.0 - t
		var p := u*u*u*Vector3(0.16, 0.31, 0.04) + 3.0*u*u*t*Vector3(-1.22, 0.60, 0.04) \
			+ 3.0*u*t*t*Vector3(-0.74, 2.22, 0.04) + t*t*t*Vector3(0.36, 1.65, 0.04)
		var rayon := 0.040 + 0.048 * sin(t * PI)
		barre(precedent_arc, p, rayon, bronze)
		precedent_arc = p
	barre(precedent_arc, Vector3(0.0, 1.65, 0.04), 0.035, bronze)
	# Quatre nervures arrondies en laiton et une poignée cintrée.
	for i in range(4):
		var a := float(i) * TAU / 4.0 + PI / 4.0
		var v := Vector3(cos(a), 0, sin(a))
		barre(v * 0.28 + Vector3.UP * 0.49, v * 0.40 + Vector3.UP * 0.92, 0.035, bronze)
		barre(v * 0.40 + Vector3.UP * 0.92, v * 0.27 + Vector3.UP * 1.40, 0.035, bronze)
	var precedent := Vector3(-0.19, 1.46, 0)
	for i in range(1, 13):
		var a := PI - PI * float(i) / 12.0
		var p := Vector3(cos(a) * 0.19, 1.46 + sin(a) * 0.24, 0)
		barre(precedent, p, 0.035, bronze)
		precedent = p
	anneau(0.36, 0.18, 0.026, lumiere)
	for i in range(4):
		var a := float(i) * TAU / 4.0
		sphere(Vector3(cos(a) * 0.35, 0.46, sin(a) * 0.35), Vector3.ONE * 0.10, bronze)


func construire_griffes() -> void:
	var bord := matiere(Color("#571d31"), true, 0.0)
	var feu := matiere(Color("#df3029"), true, 0.08)
	var centre := matiere(Color("#ff9252"), true, 0.12)
	for i in range(3):
		var decalage := float(i - 1) * 0.43
		var hauteur := float([1.0, 0.90, 0.78][i])
		var y := 0.20 - float(i) * 0.09
		griffe(decalage, hauteur, y, 0.21, bord, 0.0)
		griffe(decalage, hauteur, y, 0.175, feu, 0.020)
		griffe(decalage - 0.071, hauteur, y, 0.032, centre, 0.038)
	for i in range(5):
		var p := Vector3(-0.65 + float(i) * 0.32, 0.24 + float(i % 3) * 0.15, 0.08)
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.055, 0.12, 0.065)
		poser(mesh, centre, p, flottant).rotation.z = -0.55


# Ruban effilé et courbé, bord irrégulier évoquant une griffure de peinture.
func griffe(x: float, h: float, y: float, largeur: float, mat: Material, z: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(16):
		var t0 := float(i) / 16.0
		var t1 := float(i + 1) / 16.0
		var a := point_griffe(x, h, y, largeur, t0, -1.0, z)
		var b := point_griffe(x, h, y, largeur, t0, 1.0, z)
		var c := point_griffe(x, h, y, largeur, t1, -1.0, z)
		var d := point_griffe(x, h, y, largeur, t1, 1.0, z)
		for p in [a, b, c, b, d, c, c, b, a, c, d, b]:
			st.add_vertex(p)
	st.generate_normals()
	poser(st.commit(), mat, Vector3.ZERO, flottant)


func point_griffe(x: float, h: float, y: float, largeur: float, t: float, cote: float, z: float) -> Vector3:
	var epaisseur := pow(sin(t * PI), 0.8) * (0.90 - t * 0.40)
	var courbe := 0.67 * t * t - 0.23 * sin(t * PI)
	if cote > 0.0:
		epaisseur *= 1.0 + 0.18 * sin(t * 11.0 * PI)
	return Vector3(x + courbe + cote * epaisseur * largeur, y + 0.28 + t * 1.40 * h, z)


func _process(delta: float) -> void:
	phase += delta * 2.0
	flottant.position.y = sin(phase) * 0.055 + 0.055
