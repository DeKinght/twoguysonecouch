shader_type spatial;
// Kępki trawy i kwiaty wokół kamery (CityGrass). COLOR.r = wysokość na źdźble, COLOR.g = 1: płatek (kolor z INSTANCE_CUSTOM).
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "grass.gdshaderinc"
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float far = 34.0;
varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float d = distance(root, CAMERA_POSITION_WORLD);
	VERTEX *= 1.0 - smoothstep(far * 0.68, far, d);         // przy granicy kępki wsiąkają w ziemię
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = texture(noise_map, (at.xz * 0.35 + TIME * vec2(1.3, 0.8)) / 128.0).r - 0.5;
	float bend = COLOR.r * COLOR.r * (0.10 * sin(TIME * 2.1 + at.x * 1.7 + at.z) + 0.55 * gust);
	at.xz += vec2(0.8, 0.45) * bend * 0.30;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
	vec3 g = grass_color(root.xz, noise_map) * mix(0.72, 1.75, COLOR.r) * mix(vec3(1.0), vec3(1.10, 1.04, 0.8), COLOR.r);
	tint = mix(g, pow(INSTANCE_CUSTOM.rgb, vec3(2.2)), COLOR.g);
}

void fragment() {
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
