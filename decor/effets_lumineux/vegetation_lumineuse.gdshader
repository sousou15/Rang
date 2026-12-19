shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D motif : source_color, filter_linear_mipmap, repeat_disable;
uniform float intensite : hint_range(0.0, 6.0, 0.1) = 2.5;
uniform float seuil_lumiere : hint_range(0.0, 0.95, 0.01) = 0.28;
uniform float opacite : hint_range(0.0, 1.0, 0.01) = 1.0;

void fragment() {
    vec4 texel = texture(motif, UV);
    float couverture = texel.a * opacite;
    if (couverture < 0.015) {
        discard;
    }

    // Les feuilles restent sombres ; seules les parties vives émettent.
    float maximum = max(texel.r, max(texel.g, texel.b));
    float lumiere = smoothstep(seuil_lumiere, 1.0, maximum);
    ALBEDO = texel.rgb;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = texel.rgb * lumiere * intensite;
    ALPHA = couverture;
}
