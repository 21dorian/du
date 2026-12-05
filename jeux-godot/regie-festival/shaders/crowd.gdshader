// Foule instanciée : couleur des vêtements par instance, balancement / sauts / bras levés au rythme.
shader_type spatial;
render_mode cull_back;
uniform float bpm = 126.0;
uniform float energy = 1.0;
varying float part;
varying vec3 shirt;
varying vec3 pants;
varying vec3 skin;

vec3 rot_x(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x, v.y * c - v.z * s, v.y * s + v.z * c); }
vec3 rot_z(vec3 v, float a) { float c = cos(a), s = sin(a); return vec3(v.x * c - v.y * s, v.x * s + v.y * c, v.z); }

void vertex() {
	vec4 cu = INSTANCE_CUSTOM; // x = phase, y = type de danse (0 calme, 1 saute, 2 bras), z = teinte peau, w = couleur pantalon
	// partie du corps déduite de la position du sommet (le maillage est construit pieds en 0, face vers -Z)
	vec3 v0 = VERTEX;
	part = v0.y < 0.86 ? 0.0 : (v0.y > 1.5 ? 1.0 : (abs(v0.x) > 0.215 ? 0.75 : 0.5));
	float side = sign(v0.x);
	shirt = COLOR.rgb;
	skin = mix(vec3(0.98, 0.78, 0.62), vec3(0.35, 0.22, 0.15), cu.z);
	pants = mix(vec3(0.08, 0.09, 0.12), vec3(0.22, 0.3, 0.45), cu.w);
	float beat = TIME * bpm / 60.0 + cu.x;
	float b = fract(beat);
	float e = energy;
	vec3 v = VERTEX;
	if (part > 0.7 && part < 0.8) {
		// bras : levés si type 2, sinon légère oscillation
		vec3 sh = vec3(side * 0.2, 1.42, 0.0);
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
	vec3 c = part < 0.25 ? pants : (part < 0.7 ? shirt : (part < 0.8 ? shirt * 0.9 : skin));
	if (part > 0.9) {
		// cheveux sur le haut de la tête
		c = mix(c, vec3(0.06, 0.04, 0.03), step(0.0, NORMAL.y) * 0.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
}
