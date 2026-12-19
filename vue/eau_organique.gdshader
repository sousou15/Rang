shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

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

// Champ de distance signé construit à partir du maillage original.
uniform sampler2D champ_berges : filter_linear, repeat_disable;
uniform vec2 origine_champ = vec2(0.0);
uniform vec2 taille_champ = vec2(1.0);
uniform float distance_max = 2.0;
uniform float largeur_berge : hint_range(0.1, 1.2, 0.01) = 0.60;
uniform float largeur_fondu : hint_range(0.03, 0.25, 0.01) = 0.12;
uniform float largeur_sol_humide : hint_range(0.0, 0.45, 0.01) = 0.27;
uniform float irregularite : hint_range(0.0, 0.16, 0.01) = 0.09;
uniform vec4 couleur_sol_humide : source_color = vec4(0.035, 0.09, 0.13, 1.0);
uniform float influence_berge : hint_range(0.0, 1.0, 0.01) = 0.85;
uniform bool mode_tactique = false;
uniform vec2 origine_grille = vec2(0.0);
uniform vec4 couleur_lignes : source_color = vec4(0.075, 0.12, 0.19, 1.0);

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

    vec2 uv_champ = (position_locale - origine_champ) / taille_champ;
    float distance_berge = (texture(champ_berges, uv_champ).r * 2.0 - 1.0) * distance_max;
    // Irrégularités fixes à grande échelle : la charca ne tremble pas.
    float contour = sin(position_locale.x * 4.1 + sin(position_locale.y * 3.0)) * 0.60
        + sin(position_locale.y * 6.7 - position_locale.x * 2.4) * 0.40;
    distance_berge += contour * irregularite;
    float berge = 1.0 - smoothstep(0.0, largeur_berge, distance_berge);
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

    // La surface étendue est découpée par le champ de distance.
    // Le sol humide est une fine couche transparente, et non une bordure solide.
    float anti_alias = min(max(fwidth(distance_berge) * 0.75, largeur_fondu), 0.25);
    float poids_eau = smoothstep(-anti_alias, anti_alias, distance_berge);
    float poids_sol = (1.0 - poids_eau) * 0.58
        * (1.0 - smoothstep(anti_alias, anti_alias + max(largeur_sol_humide, 0.001), -distance_berge));
    if (largeur_sol_humide < 0.001) {
        poids_sol = 0.0;
    }

    // En mode tactique le script réutilise le maillage exact des cases.
    // Les lignes sont dessinées au-dessus du liquide, pas sur les coins arrondis.
    vec2 cellule = fract(position_locale - origine_grille);
    vec2 bord_case = min(cellule, vec2(1.0) - cellule);
    float distance_ligne = min(bord_case.x, bord_case.y);
    float ligne = 1.0 - smoothstep(0.014, 0.014 + max(fwidth(distance_ligne), 0.001), distance_ligne);
    vec3 emission_eau = couleur * lueur_eau + couleur_irisation.rgb * irisation * 0.18;
    if (mode_tactique) {
        poids_eau = 1.0;
        poids_sol = 0.0;
        couleur = mix(couleur, couleur_lignes.rgb, ligne * 0.75);
        reflet *= 1.0 - ligne * 0.75;
        emission_eau *= 1.0 - ligne * 0.75;
    }

    float opacite = poids_eau + poids_sol;
    if (opacite < 0.004) {
        discard;
    }
    float part_eau = poids_eau / max(opacite, 0.004);
    ALBEDO = mix(couleur_sol_humide.rgb, couleur + reflet, part_eau);
    EMISSION = emission_eau * part_eau;
    ROUGHNESS = mix(0.84, 0.18, part_eau);
    METALLIC = 0.05 * part_eau;
    SPECULAR = 0.7 * part_eau;
    ALPHA = opacite;
}
