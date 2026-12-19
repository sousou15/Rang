shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Couleurs éditables pour chaque biome.
uniform vec4 couleur_centre : source_color = vec4(0.29, 0.13, 0.52, 1.0);
uniform vec4 couleur_berge : source_color = vec4(0.07, 0.52, 0.63, 1.0);
uniform vec4 couleur_irisation : source_color = vec4(0.70, 0.39, 0.83, 1.0);
uniform vec4 couleur_reflet : source_color = vec4(0.62, 0.86, 0.96, 1.0);
uniform float vitesse_courant : hint_range(0.0, 0.5, 0.01) = 0.09;
uniform float echelle_courant : hint_range(0.1, 2.0, 0.01) = 0.65;
uniform float intensite_irisation : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform float intensite_reflets : hint_range(0.0, 1.0, 0.01) = 0.32;
uniform float lueur_eau : hint_range(0.0, 2.0, 0.01) = 0.22;
uniform float relief_vagues : hint_range(0.0, 0.15, 0.001) = 0.022;

// Aperçu de profondeur elliptique, en coordonnées locales du maillage.
// La prochaine étape remplacera ce fondu par la vraie distance aux berges.
uniform vec2 centre_bassin = vec2(0.0);
uniform vec2 demi_taille_bassin = vec2(3.0, 3.0);
uniform float influence_berge : hint_range(0.0, 1.0, 0.01) = 0.85;

varying vec2 position_locale;
varying vec2 position_monde;

void vertex() {
    position_locale = VERTEX.xz;
    position_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
    vec2 p = position_monde * echelle_courant;
    float t = TIME * vitesse_courant;

    // Deux nappes de courant déformées : pas de texture de bruit à répéter.
    vec2 flux = p + 0.55 * vec2(
        sin(p.y * 1.32 + t * 0.64),
        sin(p.x * 0.93 - t * 0.48)
    );
    float a = sin(dot(flux, vec2(1.62, 0.58))
        + sin(flux.y * 1.12 + t * 0.32) * 0.95 - t);
    float b = sin(dot(flux, vec2(-0.74, 1.42))
        + sin(flux.x * 1.07 - t * 0.43) * 1.20 + t * 0.51);
    float nappe = 0.5 + 0.5 * (a * 0.65 + b * 0.35);

    vec2 relatif = (position_locale - centre_bassin)
        / max(demi_taille_bassin, vec2(0.05));
    float berge = smoothstep(0.42, 1.0, length(relatif));
    float melange = clamp(berge * influence_berge
        + smoothstep(0.35, 0.85, nappe) * 0.30 * (1.0 - berge), 0.0, 1.0);
    vec3 couleur = mix(couleur_centre.rgb, couleur_berge.rgb, melange);

    // Rubans iridescents larges et filaments fins, fondus et non quadrillés.
    float ecart_ruban = (nappe - 0.54) * 5.2;
    float ruban = exp(-ecart_ruban * ecart_ruban);
    float distance_fil = abs(a - 0.18);
    float fil = 1.0 - smoothstep(0.035, 0.14 + fwidth(a), distance_fil);
    fil *= smoothstep(-0.65, 0.60, b);
    float irisation = (ruban * 0.24 + fil * 0.34) * intensite_irisation;
    couleur = mix(couleur, couleur_irisation.rgb, irisation);

    // Petites ondes croisées, calculées sur la surface et non sur les cases.
    vec2 k1 = vec2(4.0, 1.55);
    vec2 k2 = vec2(-1.65, 3.75);
    float phase1 = dot(p, k1) + t * 1.45;
    float phase2 = dot(p, k2) - t * 1.08;
    vec2 pente = relief_vagues * echelle_courant
        * (k1 * cos(phase1) * 0.7 + k2 * cos(phase2) * 0.5);
    NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-pente.x, 1.0, -pente.y));

    float crete = pow(0.5 + 0.5 * sin(phase1 + sin(phase2) * 0.85), 12.0);
    crete *= 0.25 + 0.75 * smoothstep(-0.5, 0.8, sin(phase2 * 0.5 + t * 0.3));
    float fresnel = pow(1.0 - clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0), 3.0);
    vec3 reflet = couleur_reflet.rgb * (crete * 0.32 + fresnel * 0.55)
        * intensite_reflets;

    ALBEDO = couleur + reflet;
    EMISSION = couleur * lueur_eau + couleur_irisation.rgb * irisation * 0.18;
    ROUGHNESS = 0.18;
    METALLIC = 0.05;
    SPECULAR = 0.7;
}
