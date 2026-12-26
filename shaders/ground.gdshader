shader_type spatial;
// Ziemia miasta (CityTerrain): trawa, a przy rzece piasek, żwir i mokry brzeg z wysokości nad taflą.
// COLOR.r = 1: utwardzone (pod łukami i podjazdami), COLOR.g = 1: moduł z rzeką, COLOR.b = 1: stroma skarpa.
#include "grass.gdshaderinc"
uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float water = -0.64;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float px = max(fwidth(p.x), fwidth(p.y));
	float n = texture(noise_map, p * 0.8 / 128.0).r;
	float fine = texture(noise_map, p * 5.0 / 128.0).r;
	vec3 c = grass_ground(p, px, noise_map);
	float steep = 1.0 - normalize(cross(dFdy(at), dFdx(at))).y;
	// Skarpa: spod trawy wychodzi ziemia i kamień.
	float bare = smoothstep(0.62, 0.80, n + steep * 1.6 - 0.12) * smoothstep(0.02, 0.06, steep);
	vec3 soil = vec3(0.150, 0.092, 0.050) * (0.7 + 0.6 * fine);
	c = mix(c, soil, bare * 0.8 * (1.0 - COLOR.g));
	if (COLOR.g > 0.01) {
		float h = at.y - water + (n - 0.5) * 0.42 + (fine - 0.5) * 0.10;   // wysokość nad wodą, poszarpana
		float pebble = texture(noise_map, p * 11.0 / 128.0).r;
		vec3 sand = vec3(0.50, 0.385, 0.215) * (0.86 + 0.28 * fine);
		sand = mix(sand, vec3(0.36, 0.345, 0.32) * (0.6 + 0.8 * pebble), smoothstep(0.60, 0.68, pebble) * 0.9);
		vec3 wet = sand * vec3(0.50, 0.50, 0.52);
		vec3 mud = vec3(0.085, 0.115, 0.075) * (0.7 + 0.6 * pebble);
		vec3 shore = mix(mud, wet, smoothstep(-0.75, -0.05, h));
		shore = mix(shore, sand, smoothstep(0.08, 0.16, h));
		c = mix(shore, c, smoothstep(0.34, 0.39, h));
		c *= 1.0 - 0.35 * smoothstep(0.39, 0.34, h) * smoothstep(0.29, 0.34, h);   // ciemny rant darni
	}
	vec3 stone = vec3(0.355, 0.355, 0.330) * (0.45 + 1.1 * texture(surfaces, vec3(p / 3.7, 4.0)).r) * (0.86 + 0.28 * texture(noise_map, p * 0.45 / 128.0).r);   // jak chodnik
	ALBEDO = mix(c, stone, COLOR.r);
	ROUGHNESS = 0.95;
	SPECULAR = 0.25;
}
