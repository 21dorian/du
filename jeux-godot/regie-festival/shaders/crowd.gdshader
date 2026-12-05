// Foule instanciée : couleur des vêtements par instance, balancement / sauts / bras levés au rythme.
shader_type spatial;
render_mode cull_back;
uniform float bpm = 126.0;
uniform float energy = 1.0;
varying float part;
varying vec3 lp;
varying float hair_t;
varying vec3 shirt;
varying vec3 pants;
varying vec3 skin;

vec3 rot_x(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
vec3 rot_z(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }

void vertex() {
	vec4 cu = INSTANCE_CUSTOM; // x = phase, y = type de danse (0 calme, 1 saute, 2 bras), z = teinte peau, w = couleur pantalon
	// partie du corps déduite de la position du sommet (le maillage est construit pieds en 0, face vers -Z)
	vec3 v0 = VERTEX;
	lp = v0;
	hair_t = fract(cu.x * 7.13);
	part = (abs(v0.x) > 0.2 && v0.y > 0.8 && v0.y < 1.45) ? 0.75 : (v0.y < 0.99 ? 0.0 : (v0.y > 1.45 ? 1.0 : 0.5));
	float side = sign(v0.x);
	shirt = COLOR.rgb;
	skin = mix(vec3(0.98, 0.78, 0.62), vec3(0.35, 0.22, 0.15), cu.z);
	pants = cu.w < 0.35 ? vec3(0.06, 0.065, 0.08) : (cu.w < 0.65 ? mix(vec3(0.12, 0.17, 0.3), vec3(0.3, 0.4, 0.55), cu.w) : (cu.w < 0.8 ? vec3(0.45, 0.4, 0.3) : (cu.w < 0.9 ? vec3(0.25, 0.28, 0.2) : vec3(0.55, 0.55, 0.55))));
	float beat = TIME * bpm / 60.0 + cu.x;
	float b = fract(beat);
	float e = energy;
	vec3 v = VERTEX;
	if (part > 0.7 && part < 0.8) {
		// bras : levés si type 2, sinon légère oscillation
		vec3 sh = vec3(side * 0.235, 1.41, 0.0);
		float up = (cu.y > 1.5 ? (2.6 + 0.3 * sin(beat * 6.2831)) : 0.15 + 0.25 * sin(beat * 6.2831) * e) ;
		v = sh + rot_z(v - sh, side * up * (cu.y > 1.5 ? e : 1.0));
	}
	// balancement du corps au-dessus des jambes
	if (part > 0.3) {
		float sway = sin(beat * 3.1416) * 0.07 * e;
		v = rot_z(v - vec3(0.0, 0.9, 0.0), sway) + vec3(0.0, 0.9, 0.0);
		v.z += sin(beat * 6.2831) * 0.03 * e;
	}
	// saut / rebond sur le temps
	float hop = (cu.y > 0.5 && cu.y < 1.5) ? pow(sin(b * 3.1416), 2.0) * 0.22 : pow(sin(b * 3.1416), 2.0) * 0.04;
	v.y += hop * e;
	VERTEX = v;
}

void fragment() {
	vec3 c = part < 0.25 ? pants : (part < 0.7 ? shirt : (part < 0.8 ? (lp.y < 1.2 ? skin : shirt * 0.92) : skin));
	if (lp.y < 0.1) c = vec3(0.05) + shirt * 0.15; // chaussures
	vec3 hair = mix(vec3(0.03, 0.02, 0.015), vec3(0.45, 0.3, 0.15), hair_t * hair_t);
	if (hair_t > 0.92) hair = vec3(0.75, 0.65, 0.4);
	if (part > 0.9 && (lp.y > 1.69 || (lp.y > 1.57 && lp.z > 0.02))) c = hair;
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
}
