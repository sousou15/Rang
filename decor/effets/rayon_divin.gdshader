shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 couleur : source_color = vec4(1.0, 0.81, 0.46, 1.0);
uniform float intensite : hint_range(0.0, 1.0) = 0.32;
uniform float vitesse : hint_range(0.0, 1.0) = 0.12;

float hachage(float p) {
    return fract(sin(p * 127.1) * 43758.5453);
}
float bruit(float p) {
    float x = floor(p);
    float f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(hachage(x), hachage(x + 1.0), f);
}

void fragment() {
    // Axe UV : y = 0 au sol et 1 à la source. Aucun bord net du maillage.
    float u = UV.x;
    float t = UV.y;
    float bord = pow(max(0.0, sin(u * PI)), 1.65);
    float extremites = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.75, 1.0, t));
    float temps = TIME * vitesse;
    float stries = bruit(u * 15.0 + temps * 0.45) * 0.27
        + bruit(u * 36.0 - temps * 0.3) * 0.15 + 0.58;
    float respiration = 0.94 + 0.06 * sin(temps * 1.3);
    ALBEDO = couleur.rgb;
    ALPHA = clamp(bord * extremites * stries * respiration * intensite * couleur.a, 0.0, 1.0);
}
