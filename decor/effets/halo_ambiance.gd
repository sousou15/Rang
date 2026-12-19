@tool
extends RefCounted
## Texture radiale intégralement générée par Godot, pas de fichier image externe.

static func texture_halo() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.10, 0.25, 0.52, 1.0])
	gradient.colors = PackedColorArray([
		Color(2.2, 2.2, 2.2, 1.0), Color(1.7, 1.7, 1.7, 0.8),
		Color(1.0, 1.0, 1.0, 0.40), Color(0.65, 0.65, 0.65, 0.12),
		Color(0.25, 0.25, 0.25, 0.0)
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.use_hdr = true
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

static func materiau_halo(particules: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES if particules else BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = particules
	mat.albedo_texture = texture_halo()
	return mat
