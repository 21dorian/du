// Grillage Heras : maille soudée découpée (alpha scissor), vue des deux côtés.
shader_type spatial;
render_mode cull_disabled;
uniform vec2 cells = vec2(35.0, 20.0);
uniform vec3 col : source_color = vec3(0.62, 0.64, 0.66);
uniform float banner = 0.0;
uniform vec3 banner_col : source_color = vec3(0.1, 0.12, 0.2);
void fragment() {
	vec2 g = fract(UV * cells);
	float wire = step(g.x, 0.08) + step(g.y, 0.08);
	if (UV.y > 0.12 && UV.y < 0.62 && banner > 0.5) {
		ALBEDO = banner_col; ROUGHNESS = 0.9;
	} else {
		if (wire < 0.5) discard;
		ALBEDO = col; METALLIC = 0.8; ROUGHNESS = 0.45;
	}
}
