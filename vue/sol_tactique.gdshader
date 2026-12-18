shader_type spatial;

// Le même sol est utilisé en exploration et en combat.
uniform sampler2D sol_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 taille_sol = vec2(44.0, 44.0);
uniform vec2 dimensions_carte = vec2(15.0, 15.0);
uniform bool mode_tactique = false;
uniform vec2 dimensions_texture = vec2(15.0, 15.0);

// Masque exact des cases et distance au contour réel.
uniform bool utiliser_masque = false;
uniform sampler2D masque_carte : filter_nearest, repeat_disable;
uniform sampler2D distance_bordure : filter_linear, repeat_disable;
uniform float distance_bordure_max = 8.0;

// Les coordonnées locales XZ sont identiques à celles de Grille.
varying vec2 position_sol;
void vertex() {
    position_sol = VERTEX.xz;
}

// Paramètres artistiques réutilisables pour chaque biome.
uniform vec4 couleur_terre : source_color = vec4(0.24, 0.42, 0.47, 1.0);
uniform vec4 couleur_mousse : source_color = vec4(0.29, 0.48, 0.44, 1.0);
uniform vec4 couleur_lignes : source_color = vec4(0.055, 0.13, 0.19, 1.0);
uniform float largeur_degrade : hint_range(0.25, 5.0, 0.25) = 2.5;
// Profondeur maximale des petites avancées végétales, en cases.
uniform float intrusion_vegetation : hint_range(1.0, 6.0, 0.25) = 4.0;
uniform float epaisseur_lignes : hint_range(0.005, 0.08, 0.005) = 0.028;

// Bruit continu, sans répétition par case ni texture supplémentaire.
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

void fragment() {
    // Une unité du monde correspond à une case du moteur de combat.
    vec2 pos = position_sol;
    vec2 uv_texture = (UV - vec2(0.5)) * taille_sol / dimensions_texture + vec2(0.5);
    vec2 uv_miroir = vec2(1.0) - abs(mod(uv_texture, vec2(2.0)) - vec2(1.0));
    vec3 foret = texture(sol_texture, uv_miroir).rgb;
    vec3 resultat = foret;

    vec2 cellule = pos + dimensions_carte * 0.5;
    vec2 distances = min(cellule, dimensions_carte - cellule);
    float bord = min(distances.x, distances.y);
    bool dans_rectangle = cellule.x >= 0.0 && cellule.y >= 0.0
                       && cellule.x < dimensions_carte.x && cellule.y < dimensions_carte.y;
    bool case_existante = dans_rectangle;
    vec2 uv_masque = cellule / dimensions_carte;
    if (mode_tactique && utiliser_masque && dans_rectangle) {
        case_existante = texture(masque_carte, uv_masque).r > 0.5;
        bord = texture(distance_bordure, uv_masque).r * distance_bordure_max;
    }

    // Dérivées calculées avant la branche du masque pour les bords fins.
    vec2 d = abs(fract(cellule + vec2(0.5)) - vec2(0.5));
    float dist_ligne = min(d.x, d.y);
    float aa = max(fwidth(dist_ligne) * 0.65, 0.001);

    if (mode_tactique && case_existante) {
        // Des touffes irrégulières de la vraie texture de forêt entrent
        // dans les premières rangées. Pas de contour rectiligne artificiel.
        float contour = 0.65 * bruit(pos * 0.62 + vec2(37.0, 9.0))
                      + 0.35 * bruit(pos * 2.45 + vec2(8.0, 21.0));
        float largeur_locale = largeur_degrade * mix(0.65, 1.65, contour);
        float fondu = smoothstep(0.0, largeur_locale, bord);

        float amas = 0.60 * bruit(pos * 1.3 + vec2(71.0, 12.0))
                   + 0.40 * bruit(pos * 4.8 + vec2(6.0, 48.0));
        float touffes = smoothstep(0.48, 0.73, amas);
        float marge = 1.0 - smoothstep(0.75, intrusion_vegetation, bord);
        // Quelques poches de feuillage restent bien détaillées dans la grille.
        fondu *= 1.0 - touffes * marge * 0.88;

        // Sol humide bleu-gris, variations larges de mousse et de terre.
        float mousse = smoothstep(0.32, 0.72,
            0.70 * bruit(pos * 0.50) + 0.30 * bruit(pos * 1.4 + 17.0));
        float nuances = 0.55 * bruit(pos * 1.15 + 31.0)
                      + 0.30 * bruit(pos * 3.2)
                      + 0.15 * bruit(pos * 9.0 + 7.0);
        vec3 terre = mix(couleur_terre.rgb, couleur_mousse.rgb, mousse);
        terre *= 0.80 + 0.40 * nuances;

        // Grain réel du sol source, sans faire réapparaître les grands chemins.
        vec2 delta = vec2(0.0035, 0.0);
        vec3 moyenne = (
            texture(sol_texture, uv_miroir + delta.xy).rgb
          + texture(sol_texture, uv_miroir - delta.xy).rgb
          + texture(sol_texture, uv_miroir + delta.yx).rgb
          + texture(sol_texture, uv_miroir - delta.yx).rgb
        ) * 0.25;
        float grain = dot(foret - moyenne, vec3(0.2126, 0.7152, 0.0722));
        float relief = clamp(grain * 2.6, -0.14, 0.14);
        terre *= 1.0 + relief;

        resultat = mix(foret, terre, fondu);

        // Lignes fines, continues, antialiasées, exactement sur les cases.
        // Limitées au plateau : elles n'apparaissent jamais dans le décor.
        float ligne = 1.0 - smoothstep(
            epaisseur_lignes * 0.5 - aa,
            epaisseur_lignes * 0.5 + aa,
            dist_ligne
        );
        float interieur = smoothstep(0.0, 0.12, bord);
        resultat = mix(resultat, couleur_lignes.rgb, ligne * interieur * 0.90);
    }

    ALBEDO = resultat;
    ROUGHNESS = 1.0;
}
