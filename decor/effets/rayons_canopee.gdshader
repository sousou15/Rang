shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 couleur : source_color = vec4(1.0, 0.81, 0.48, 1.0);
uniform float intensite = 0.25;
uniform float vitesse = 0.2;
uniform float phase = 0.0;

float hash1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}
void fragment() {
	float t = TIME * vitesse + phase;
	float bord = pow(max(0.0, sin(UV.x * PI)), 1.8);
	float bouts = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y));
	float stries = 0.58 + 0.26 * noise1(UV.x * 17.0 + t * 0.33) +
		0.16 * noise1(UV.x * 39.0 - t * 0.18);
	ALBEDO = couleur.rgb;
	ALPHA = clamp(bord * bouts * stries * intensite * couleur.a *
		(0.83 + 0.17 * sin(t + UV.x * 2.0)), 0.0, 1.0);
}
