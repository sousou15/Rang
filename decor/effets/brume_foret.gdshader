shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec4 couleur : source_color = vec4(0.34, 0.53, 0.67, 1.0);
uniform float intensite : hint_range(0.0, 0.6) = 0.17;
uniform float vitesse : hint_range(0.0, 0.5) = 0.10;
uniform float echelle = 0.85;
uniform float couche = 0.0;
varying vec2 position_monde;

void vertex() {
    position_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
float hachage(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float bruit(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hachage(i), hachage(i + vec2(1.0, 0.0)), u.x),
        mix(hachage(i + vec2(0.0, 1.0)), hachage(i + vec2(1.0, 1.0)), u.x), u.y);
}
void fragment() {
    float r = length((UV - vec2(0.5)) * 2.0);
    float contour = 1.0 - smoothstep(0.24, 0.99, r);
    float t = TIME * vitesse;
    vec2 p = position_monde * echelle * vec2(0.57, 1.25) + vec2(17.3, 5.7) * couche;
    p -= mix(vec2(0.9, 0.22), vec2(-0.5, 0.3), couche) * t;
    vec2 deformation = vec2(bruit(p * 0.65 + vec2(0.0, t * 0.13)),
        bruit(p * 0.67 + vec2(12.4, -t * 0.12))) - vec2(0.5);
    p += deformation * 1.28;
    float nuage = bruit(p) * 0.60 + bruit(p * 2.04 + 8.7) * 0.29
        + bruit(p * 4.1 + 3.1) * 0.11;
    float volutes = smoothstep(0.29, 0.79, nuage);
    float poids = mix(0.85, 0.54, couche);
    ALBEDO = couleur.rgb;
    ALPHA = contour * volutes * intensite * poids * couleur.a;
}
