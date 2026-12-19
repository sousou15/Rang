shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

// Le même champ que l'eau, sans modifier son matériau.
uniform sampler2D champ_berges : filter_linear, repeat_disable;
uniform vec2 origine_champ = vec2(0.0);
uniform vec2 taille_champ = vec2(1.0);
uniform float distance_max = 2.0;
uniform float irregularite = 0.09;

uniform vec4 couleur_brume : source_color = vec4(0.72, 0.66, 0.88, 1.0);
uniform float intensite : hint_range(0.0, 0.35, 0.01) = 0.16;
uniform float vitesse : hint_range(0.0, 0.5, 0.01) = 0.10;
uniform float echelle : hint_range(0.25, 2.0, 0.05) = 0.85;
uniform float couche = 0.0;

varying vec2 position_locale;
varying vec2 position_monde;

void vertex() {
    position_locale = VERTEX.xz;
    position_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hachage(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hachage(i), hachage(i + vec2(1.0, 0.0)), u.x),
        mix(hachage(i + vec2(0.0, 1.0)), hachage(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

// Trois échelles de bruit doux ; aucune ligne ni grille périodique.
float nappe(vec2 p) {
    mat2 rotation = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
    return bruit(p) * 0.62
        + bruit(rotation * p * 2.03 + vec2(7.7, 3.1)) * 0.28
        + bruit(rotation * p * 4.12 + vec2(19.2, 8.6)) * 0.10;
}

void fragment() {
    vec2 uv_champ = (position_locale - origine_champ) / taille_champ;
    float distance_berge = (texture(champ_berges, uv_champ).r * 2.0 - 1.0) * distance_max;
    float contour = sin(position_locale.x * 4.1 + sin(position_locale.y * 3.0)) * 0.60
        + sin(position_locale.y * 6.7 - position_locale.x * 2.4) * 0.40;
    distance_berge += contour * irregularite;
    // Le brouillard disparaît progressivement avant la rive.
    float limite = smoothstep(0.06, 0.48, distance_berge);
    if (limite <= 0.001) {
        discard;
    }

    float t = TIME * vitesse;
    // Deux nappes étirées dérivent à des hauteurs légèrement différentes.
    vec2 p = position_monde * echelle * vec2(0.67, 1.55)
        + vec2(couche * 13.7, couche * 5.3);
    vec2 derive = mix(vec2(0.90, 0.24), vec2(-0.55, 0.38), couche);
    p -= derive * t;
    vec2 deformation = vec2(
        bruit(p * 0.64 + vec2(0.0, t * 0.22)),
        bruit(p * 0.67 + vec2(12.4, -t * 0.17))
    ) - vec2(0.5);
    float densite = nappe(p + deformation * 1.12);
    // Garder de grandes zones libres pour voir les reflets sous le voile.
    float volute = smoothstep(0.40, 0.77, densite);
    float respiration = 0.88 + 0.12 * sin(t * 0.65 + couche * 2.4);
    float poids_couche = mix(0.78, 0.48, couche);

    ALBEDO = couleur_brume.rgb;
    ALPHA = limite * volute * intensite * poids_couche * respiration * couleur_brume.a;
}
