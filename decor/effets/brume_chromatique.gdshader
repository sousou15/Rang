shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 couleur : source_color = vec4(0.19, 0.50, 0.82, 1.0);
uniform vec4 couleur_secondaire : source_color = vec4(0.45, 0.81, 0.98, 1.0);
uniform float intensite = 0.35;
uniform float vitesse = 0.12;
uniform float echelle = 0.8;
uniform float couche = 0.0;
uniform float phase = 0.0;
uniform bool grisaille = false;
varying vec2 position_monde;

void vertex() {
	position_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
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
	float t = TIME * vitesse + phase;
	vec2 p = position_monde * echelle * vec2(0.7, 1.35);
	p += vec2(11.9, 7.3) * couche - vec2(0.9, 0.22) * t;
	p += (vec2(noise2(p * 0.5 + t * 0.12), noise2(p * 0.58 - t * 0.09 + 7.0)) - 0.5) * 2.1;
	float nuage = 0.58 * noise2(p) + 0.28 * noise2(p * 2.03 + 4.1) +
		0.14 * noise2(p * 4.13 - 3.2);
	float radial = length(UV * 2.0 - 1.0);
	float bord = 1.0 - smoothstep(0.25, 1.0, radial);
	float densite = smoothstep(0.19, 0.83, nuage);
	vec3 teinte = mix(couleur.rgb, couleur_secondaire.rgb, smoothstep(0.40, 0.78, nuage));
	if (grisaille) {
		teinte *= 0.72 + noise2(p * 0.8) * 0.28;
	}
	ALBEDO = teinte;
	ALPHA = clamp(bord * densite * intensite * couleur.a, 0.0, 0.8);
}
