shader_type spatial;
// Teren za miastem (CityEdge): kolor z wierzchołków (łąka, las, skała, plaża, dno) z tą samą trawą co w mieście,
// a przy morzu piasek z rysunkiem fal, mokrym pasem i muszelkami.
#include "grass.gdshaderinc"
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float water = -0.7;
varying vec3 at;

vec3 lin(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float px = max(fwidth(p.x), fwidth(p.y));
	float n = texture(noise_map, p * 0.22 / 128.0).r;
	float mid = texture(noise_map, p * 1.1 / 128.0).r;
	float fine = texture(noise_map, p * 7.0 / 128.0).r;
	vec3 base = lin(COLOR.rgb);
	float green = clamp((COLOR.g - COLOR.r) * 7.0, 0.0, 1.0);
	vec3 meadow = grass_ground(p, px, noise_map) * base.g / 0.234;          // 0.234 = zieleń łąki w CityEdge
	vec3 c = mix(base * (0.72 + 0.4 * n + 0.16 * fine), meadow, green);
	float sandy = clamp((COLOR.r - 0.45) * 5.0, 0.0, 1.0) * clamp((COLOR.r - COLOR.b) * 5.0, 0.0, 1.0);
	float h = at.y - water + (n - 0.5) * 0.35 + (mid - 0.5) * 0.12;
	float near_sea = max(sandy, 1.0 - smoothstep(0.0, 0.5, h)) * step(0.01, COLOR.a);
	if (near_sea > 0.0 && h < 3.0) {
		float ripple = sin((p.x * 0.8 + p.y * 1.3) * 3.2 + n * 14.0) * 0.5 + 0.5;
		vec3 sand = vec3(0.60, 0.46, 0.265) * (0.86 + 0.20 * mid + 0.10 * ripple * (1.0 - smoothstep(0.01, 0.12, px)));
		sand = mix(sand, vec3(0.75, 0.66, 0.52), smoothstep(0.80, 0.84, fine) * 0.6);        // muszelki
		vec3 wet = sand * vec3(0.52, 0.50, 0.50);
		vec3 bed = mix(vec3(0.16, 0.22, 0.17), vec3(0.42, 0.38, 0.25), smoothstep(-1.6, -0.1, h));
		vec3 shore = mix(bed, wet, smoothstep(-0.12, 0.02, h));
		shore = mix(shore, sand, smoothstep(0.20, 0.30, h));
		// Darń wchodzi na wydmę językami.
		float turf = smoothstep(0.50, 0.56, mid * 0.5 + n * 0.5 + (h - 1.0) * 0.28);
		c = mix(c, mix(shore, grass_ground(p, px, noise_map) * vec3(1.35, 1.12, 0.9), turf * step(0.35, h)), near_sea);
	}
	ALBEDO = c;
	ROUGHNESS = 0.97;
	SPECULAR = 0.2;
}
