shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 couleur : source_color = vec4(0.31, 0.83, 0.94, 1.0);
uniform vec4 couleur_secondaire : source_color = vec4(0.81, 0.44, 1.0, 1.0);
uniform float intensite = 1.0;
uniform float frequence_ailes = 4.5;
uniform float decalage = 0.0;

void vertex() {
	float angle = 0.8 * sin(TIME * frequence_ailes * 6.28318 + decalage);
	VERTEX.y += abs(VERTEX.x) * sin(angle);
	VERTEX.x *= cos(angle);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = vec2(abs(p.x), p.y);
	float aile1 = length((q - vec2(0.47, -0.29)) / vec2(0.51, 0.59));
	float aile2 = length((q - vec2(0.36, 0.34)) / vec2(0.37, 0.42));
	float masque = 1.0 - smoothstep(0.93, 1.02, min(aile1, aile2));
	float corps = (1.0 - smoothstep(0.035, 0.085, q.x)) *
		(1.0 - smoothstep(0.46, 0.61, abs(q.y)));
	float nervures = pow(abs(sin(atan(q.y + 0.05, max(q.x, 0.01)) * 9.0)), 9.0);
	float bord = smoothstep(0.76, 0.97, min(aile1, aile2));
	vec3 col = mix(couleur.rgb, couleur_secondaire.rgb, smoothstep(0.1, 0.8, q.x));
	col *= 0.80 + 0.32 * nervures;
	col = mix(col, col * 1.55, bord * 0.6);
	ALBEDO = mix(col, vec3(0.12, 0.17, 0.2), corps);
	EMISSION = col * masque * intensite * 0.30;
	ALPHA = max(masque, corps) * couleur.a * clamp(intensite, 0.0, 1.0);
}
