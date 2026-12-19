shader_type canvas_item;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gris = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	COLOR = vec4(vec3(gris * 0.62), c.a * 0.83);
}
