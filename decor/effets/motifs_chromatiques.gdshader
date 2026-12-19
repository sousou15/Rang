shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform int type_motif = 0;
uniform vec4 couleur : source_color = vec4(0.35, 0.8, 1.0, 1.0);
uniform vec4 couleur_secondaire : source_color = vec4(0.92, 0.45, 0.89, 1.0);
uniform float intensite = 0.35;
uniform float vitesse = 0.18;
uniform float echelle = 1.0;
uniform float densite = 1.0;
uniform float phase = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
vec2 hash22(vec2 p) {
	return vec2(hash21(p), hash21(p + vec2(8.7, 31.4)));
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}
float fissures(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 10.0;
	float d2 = 10.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 cell = vec2(float(x), float(y));
			vec2 point = cell + 0.12 + hash22(i + cell) * 0.76;
			float d = length(point - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float bord = 1.0 - smoothstep(0.45, 1.0, length(q));
	float t = TIME * vitesse + phase;
	vec2 p = q * echelle;
	float n = noise2(p * 2.0 + vec2(t * 0.14, -t * 0.08));
	vec3 teinte = mix(couleur.rgb, couleur_secondaire.rgb, n);
	float brillant = 0.0;
	if (type_motif == 0) {
		// Irisation par deux ondes déformées : reflets sans contour de decal.
		p *= 3.0 * densite;
		p += (vec2(noise2(p * 0.49 + t * 0.23),
			noise2(p * 0.60 - t * 0.12 + 5.0)) - 0.5) * 2.0;
		float a = sin(p.x * 2.4 + sin(p.y * 1.4 - t) * 1.9 + t * 0.5);
		float b = sin(p.y * 1.8 + sin(p.x * 1.3 + t * 0.65) * 1.7);
		float reflet = pow(1.0 - abs(a), 5.0) * (0.32 + 0.68 * smoothstep(-0.4, 0.84, b));
		float dispersion = 0.5 + 0.5 * sin(a * 2.5 + p.y * 0.64 - t * 0.4);
		teinte = mix(couleur.rgb, couleur_secondaire.rgb, dispersion);
		brillant = reflet * (0.25 + 0.75 * n);
	} else if (type_motif == 1) {
		// Réseau de fissures irrégulier, interrompu par des poches sombres.
		p *= 3.0 * densite;
		p += (vec2(noise2(p * 1.6), noise2(p * 1.7 + 4.6)) - 0.5) * 0.54;
		float dist = fissures(p);
		float noyau = 1.0 - smoothstep(0.008, 0.053, dist);
		float halo = 1.0 - smoothstep(0.015, 0.16, dist);
		float rupture = smoothstep(0.27, 0.62, noise2(p * 0.55 + 1.7));
		float respiration = 0.78 + 0.22 * sin(t * 1.5 + noise2(p) * 5.0);
		brillant = (noyau * 0.76 + halo * 0.24) * rupture * respiration;
	} else {
		// Filaments mobiles suivant des courbes différentes, avec des interruptions.
		vec2 f = p * vec2(1.5, 1.2) * densite;
		float ligne = f.y + sin(f.x * 1.6 + 0.6) * 0.52 +
			(noise2(f * 2.1) - 0.5) * 0.25;
		float distance = abs(fract(ligne * 2.2 + 0.5) - 0.5);
		float fin = 1.0 - smoothstep(0.02, 0.055, distance);
		float halo = 1.0 - smoothstep(0.02, 0.16, distance);
		float courant = pow(0.5 + 0.5 * sin(f.x * 8.0 - t * 4.0 + floor(ligne * 2.2) * 2.3), 4.0);
		float lacunes = smoothstep(0.24, 0.66, noise2(f * 1.25 + 0.7));
		brillant = (fin * (0.22 + 0.78 * courant) + halo * 0.2) * lacunes;
		teinte = mix(couleur.rgb, couleur_secondaire.rgb, courant);
	}
	ALBEDO = teinte;
	ALPHA = clamp(brillant * bord * intensite * couleur.a, 0.0, 1.0);
}
