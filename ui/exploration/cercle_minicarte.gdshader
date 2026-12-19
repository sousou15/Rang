shader_type canvas_item;

void fragment() {
	vec4 carte = texture(TEXTURE, UV);
	float distance_centre = length(UV - vec2(0.5));
	float bord = 1.0 - smoothstep(0.484, 0.496, distance_centre);
	COLOR = vec4(carte.rgb, carte.a * bord);
}
