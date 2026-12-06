// Feuillage : couleur variée, translucidité, ondulation au vent.
shader_type spatial;
render_mode cull_disabled;
uniform vec3 c1 : source_color = vec3(0.06, 0.14, 0.03);
uniform vec3 c2 : source_color = vec3(0.17, 0.28, 0.06);
varying vec3 wp;
float h(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(TIME * 1.3 + wp.x * 0.3 + wp.z * 0.2) * 0.06 + sin(TIME * 3.1 + wp.y * 2.0) * 0.02;
	VERTEX.x += w * clamp(VERTEX.y * 0.15, 0.0, 1.0);
}
void fragment() {
	float n = h(floor(wp * 3.0));
	vec3 c = mix(c1, c2, n * 0.7 + COLOR.r * 0.3);
	c *= mix(0.6, 1.1, clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.8;
	BACKLIGHT = c * 0.25;
}
