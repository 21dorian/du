// Faisceau de projecteur dans la fumée : cône additif, bords doux, s'estompe avec la distance.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0);
uniform float intensity = 0.0;
varying float along;
void vertex() { along = UV.y; }
void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = pow(edge, 2.5);
	float fade = (1.0 - along) * (1.0 - along) * smoothstep(0.0, 0.02, along);
	vec3 c = color * intensity * soft * fade;
	// légère texture de fumée
	c *= 0.75 + 0.25 * sin(along * 40.0 - TIME * 1.5 + FRAGCOORD.x * 0.01);
	ALBEDO = c;
}
