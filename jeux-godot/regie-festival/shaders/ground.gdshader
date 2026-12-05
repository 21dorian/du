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
	vec3 grass = mix(g1, g2, smoothstep(0.35, 0.75, big));
	grass *= mix(0.8, 1.05, n2(wpos.xz * 0.5)) * vec3(0.72, 0.92, 0.5);
	vec2 muv = wpos.xz * tile * 0.8;
	vec3 mud = texture(mud_alb, muv).rgb;
	float wear = texture(wear_mask, (wpos.xz - mask_origin) / mask_size).r;
	float w = smoothstep(0.2, 0.8, wear + (n2(wpos.xz * 0.7) - 0.5) * 0.35 * step(0.02, wear) + (n2(wpos.xz * 3.1) - 0.5) * 0.2 * step(0.02, wear));
	vec3 ga = texture(grass_arm, uv).rgb;
	vec3 ma = texture(mud_arm, muv).rgb;
	ALBEDO = mix(grass, mud * 0.9, w);
	vec3 arm = mix(ga, ma, w);
	AO = arm.r; ROUGHNESS = mix(0.95, arm.g, 0.5); METALLIC = 0.0; AO_LIGHT_AFFECT = 0.6;
	NORMAL_MAP = mix(texture(grass_nor, uv).rgb, texture(mud_nor, muv).rgb, w);
	NORMAL_MAP_DEPTH = 1.0;
}
