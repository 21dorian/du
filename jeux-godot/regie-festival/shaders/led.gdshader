// Écran LED de scène : visuels animés, pixels visibles de près, synchronisés au tempo.
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float bpm = 126.0;
uniform float on = 1.0;
uniform float pixels = 160.0;
uniform float aspect = 2.3;
uniform int mode = 0;
uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.6);

vec3 pal(float t) { return 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + t)); }

void fragment() {
	vec2 res = vec2(pixels * aspect, pixels);
	vec2 cell = floor(UV * res) / res;
	vec2 sub = fract(UV * res);
	float beat = TIME * bpm / 60.0;
	float kick = pow(1.0 - fract(beat), 4.0);
	vec2 p = (cell - 0.5) * vec2(aspect, 1.0);
	vec3 c;
	if (mode == 0) {
		float r = length(p);
		float a = atan(p.y, p.x);
		float rings = sin(r * 18.0 - beat * 3.1416 + sin(a * 6.0 + TIME) * 0.6);
		c = pal(r * 0.4 - TIME * 0.05) * smoothstep(0.2, 1.0, rings) * (0.6 + kick);
		c += tint * smoothstep(0.25, 0.0, r) * kick * 2.0;
	} else if (mode == 1) {
		float bars = step(0.5, fract(p.x * 6.0 + floor(beat) * 0.37));
		float h = 0.5 + 0.45 * sin(floor(p.x * 24.0) * 1.7 + TIME * 4.0) * (0.4 + kick);
		c = tint * step(cell.y, h) * (0.4 + 0.6 * bars) * 1.4;
		c += vec3(1.0) * step(abs(cell.y - h), 0.008);
	} else {
		float t = TIME * 0.4;
		float v = sin(p.x * 5.0 + t) + sin(p.y * 7.0 - t * 1.3) + sin((p.x + p.y) * 4.0 + t * 0.7) + sin(length(p * 6.0) - t * 2.0);
		c = pal(v * 0.15 + t * 0.2) * (0.5 + 0.5 * kick);
	}
	// grille de LED visible
	float led = smoothstep(0.5, 0.35, length(sub - 0.5));
	c *= mix(1.0, led * 1.3, 0.55);
	ALBEDO = c * on;
	EMISSION = c * on * 2.5;
}
