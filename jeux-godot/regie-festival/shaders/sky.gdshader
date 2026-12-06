// Ciel : panorama HDRI le jour, dégradé + étoiles la nuit, coucher de soleil orangé.
shader_type sky;
uniform sampler2D pano : source_color, filter_linear, hint_default_black;
uniform float day : hint_range(0.0, 1.0) = 1.0;
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float exposure = 1.0;
uniform vec3 night_top : source_color = vec3(0.004, 0.008, 0.025);
uniform vec3 night_hor : source_color = vec3(0.025, 0.035, 0.07);
uniform vec3 dusk_col : source_color = vec3(1.0, 0.45, 0.18);

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }

void sky() {
	vec3 d = EYEDIR;
	vec3 hdr = texture(pano, SKY_COORDS).rgb * exposure;
	float h = clamp(d.y, -0.2, 1.0);
	vec3 night = mix(night_hor, night_top, pow(max(h, 0.0), 0.6));
	// étoiles
	vec3 g = floor(d * 260.0);
	float s = hash(g);
	float star = step(0.9965, s) * smoothstep(0.0, 0.25, d.y) * (0.5 + 0.5 * sin(TIME * (1.0 + s * 3.0) + s * 40.0));
	night += vec3(star) * 1.6;
	// lune
	vec3 moon_dir = normalize(vec3(-0.5, 0.45, 0.6));
	float m = smoothstep(0.9993, 0.9996, dot(d, moon_dir));
	night += vec3(0.9, 0.92, 1.0) * m * 3.0 + vec3(0.05, 0.07, 0.12) * pow(max(dot(d, moon_dir), 0.0), 60.0);
	// pollution lumineuse du festival vers l'horizon
	night += vec3(0.10, 0.05, 0.12) * pow(1.0 - max(h, 0.0), 8.0);
	vec3 col = mix(night, hdr, day);
	// teinte de coucher de soleil
	float sun_side = pow(max(dot(d, LIGHT0_DIRECTION), 0.0), 3.0);
	float horizon = pow(1.0 - abs(h), 4.0);
	col = mix(col, col * dusk_col * 2.2 + dusk_col * 0.25 * horizon, dusk * (0.35 + 0.65 * sun_side) * horizon);
	// disque solaire
	if (LIGHT0_ENABLED) {
		float sd = dot(d, LIGHT0_DIRECTION);
		col += LIGHT0_COLOR * smoothstep(0.9997, 0.99985, sd) * 30.0 * day;
		col += LIGHT0_COLOR * pow(max(sd, 0.0), 200.0) * 0.6 * day;
	}
	COLOR = col;
}
