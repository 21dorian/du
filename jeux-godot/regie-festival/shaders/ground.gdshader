// Sol : herbe PBR mélangée à de la terre piétinée (devant les scènes, allées) selon un masque.
shader_type spatial;
uniform sampler2D grass_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass2_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_mask : filter_linear, repeat_disable;  // r = usure (0..1), généré en script
uniform vec2 mask_origin = vec2(-200.0, -200.0);
uniform vec2 mask_size = vec2(400.0, 400.0);
uniform float tile = 0.25;
varying vec3 wpos;

float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5); float b = fract(sin(dot(i + vec2(1, 0), vec2(127.1, 311.7))) * 43758.5);
	float c = fract(sin(dot(i + vec2(0, 1), vec2(127.1, 311.7))) * 43758.5); float d = fract(sin(dot(i + vec2(1, 1), vec2(127.1, 311.7))) * 43758.5);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y); }

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 uv = wpos.xz * tile;
	vec2 uv2 = wpos.xz * tile * 0.37 + vec2(0.31, 0.77);
	float big = n2(wpos.xz * 0.03) * 0.6 + n2(wpos.xz * 0.11) * 0.4;
	vec3 g1 = texture(grass_alb, uv).rgb;
	vec3 g2 = texture(grass2_alb, uv2).rgb;
	vec3 grass = mix(g1, g2, smoothstep(0.35, 0.75, big) * 0.45);
	grass *= mix(0.8, 1.05, n2(wpos.xz * 0.5)) * vec3(0.72, 0.92, 0.5);
	vec2 muv = wpos.xz * tile * 0.8;
	vec3 mud = texture(mud_alb, muv).rgb;
	float wear = texture(wear_mask, (wpos.xz - mask_origin) / mask_size).r;
	float w = smoothstep(0.2, 0.8, wear + (n2(wpos.xz * 0.7) - 0.5) * 0.35 * step(0.02, wear) + (n2(wpos.xz * 3.1) - 0.5) * 0.2 * step(0.02, wear));
	vec3 ga = texture(grass_arm, uv).rgb;
	vec3 ma = texture(mud_arm, muv).rgb;
	vec3 alb = mix(grass, mud * 0.9, w);
	// campagne autour du site : parcelles (blé, prairie, labour, colza) avec rangs de culture
	vec2 q = wpos.xz - vec2(5.0, -5.0);
	float far = smoothstep(230.0, 300.0, max(abs(q.x), abs(q.y)) + (n2(wpos.xz * 0.02) - 0.5) * 40.0);
	vec2 fsz = vec2(110.0, 75.0);
	vec2 cell = floor((wpos.xz + vec2(n2(wpos.xz * 0.01) * 20.0)) / fsz);
	float hs = fract(sin(dot(cell, vec2(41.3, 289.1))) * 9173.7);
	vec3 field = hs < 0.3 ? vec3(0.62, 0.5, 0.24) : (hs < 0.6 ? vec3(0.2, 0.32, 0.1) : (hs < 0.82 ? vec3(0.3, 0.22, 0.15) : vec3(0.6, 0.6, 0.12)));
	float ang = hs * 6.28;
	float rows = 0.85 + 0.15 * sin(dot(wpos.xz, vec2(cos(ang), sin(ang))) * 2.5);
	vec3 tex = texture(grass2_alb, uv2).rgb;
	field *= rows * (0.75 + 0.5 * dot(tex, vec3(0.33))) * mix(0.85, 1.1, n2(wpos.xz * 0.05));
	vec2 fe = abs(fract((wpos.xz + vec2(n2(wpos.xz * 0.01) * 20.0)) / fsz) - 0.5);
	float hedge = smoothstep(0.485, 0.495, max(fe.x * (fsz.x / fsz.y) / (fsz.x / fsz.y), fe.y));
	field = mix(field, vec3(0.08, 0.14, 0.05), hedge * 0.8);
	ALBEDO = mix(alb, field, far);
	vec3 arm = mix(ga, ma, w);
	AO = arm.r; ROUGHNESS = mix(0.95, arm.g, 0.5); METALLIC = 0.0; AO_LIGHT_AFFECT = 0.6;
	NORMAL_MAP = mix(texture(grass_nor, uv).rgb, texture(mud_nor, muv).rgb, w);
	NORMAL_MAP_DEPTH = 1.0;
}
