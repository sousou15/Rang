shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 couleur : source_color = vec4(0.38, 0.73, 0.46, 1.0);
uniform float intensite = 0.48;
uniform float phase = 0.0;
uniform float age = 0.0;
uniform float vitesse = 0.35;

void vertex() {
	// Billboard : taille héritée du nœud, même dans une carte tournée.
	vec3 echelle = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz));
	mat4 billboard = mat4(vec4(INV_VIEW_MATRIX[0].xyz * echelle.x, 0.0),
		vec4(INV_VIEW_MATRIX[1].xyz * echelle.y, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * echelle.z, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
}
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float t = TIME * vitesse + phase;
	vec2 p = q * 2.8 + vec2(t * 0.17, -t * 0.43);
	p += (vec2(noise2(p * 0.64 + t * 0.2), noise2(p * 0.7 + 7.4)) - 0.5) * 1.7;
	float n = noise2(p) * 0.65 + noise2(p * 2.0 + 1.3) * 0.35;
	float bord = 1.0 - smoothstep(0.05, 1.0, length(q));
	float enveloppe = smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.35, 1.0, age));
	ALBEDO = couleur.rgb * mix(0.67, 1.2, n);
	ALPHA = intensite * couleur.a * bord * smoothstep(0.18, 0.85, n) * enveloppe;
}
