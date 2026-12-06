// Drapeau / oriflamme qui ondule.
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color = vec3(0.9, 0.2, 0.4);
uniform vec3 col2 : source_color = vec3(1.0, 0.85, 0.2);
void vertex() {
	float w = UV.x;
	VERTEX.z += sin(TIME * 4.0 - UV.x * 7.0 + NODE_POSITION_WORLD.x) * 0.18 * w;
	VERTEX.y += sin(TIME * 2.6 - UV.x * 4.0) * 0.05 * w;
}
void fragment() {
	ALBEDO = mix(col, col2, step(0.75, UV.y));
	ROUGHNESS = 0.8;
	BACKLIGHT = ALBEDO * 0.5;
}
