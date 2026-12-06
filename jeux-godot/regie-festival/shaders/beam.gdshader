// Faisceau de projecteur dans la fumée : cône additif, bords doux, s'estompe avec la distance.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0);
uniform float intensity = 0.0;
varying float along;
void vertex() { along = clamp(UV.y, 0.0, 1.0); }
void fragment() {
	float edge = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float soft = pow(edge, 4.0);
	float fade = pow(1.0 - along, 2.5) * smoothstep(0.0, 0.02, along);
	vec3 c = max(color * intensity * soft * fade, vec3(0.0));
	// légère texture de fumée
	c *= 0.75 + 0.25 * sin(along * 40.0 - TIME * 1.5 + FRAGCOORD.x * 0.01);
	ALBEDO = c;
}
