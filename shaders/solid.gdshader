shader_type spatial;
// Zbiorcze siatki brył miasta (WorldGenerator._merge_box, estakada w CityEdge): kolor z wierzchołków razy faktura
// betonu z pozycji w świecie. COLOR.a: 1 = beton / kostka, 0.5 = asfalt, 0.25 = gładkie (ekrany, metal).
uniform sampler2DArray surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;   // R szum (tools/decor/roads.py)
varying vec3 v_at;
varying vec3 v_nn;
#include "grass.gdshaderinc"

float noise(vec2 p) {
	return texture(noise_map, p / 128.0).r;
}

void vertex() {
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 a = abs(normalize(v_nn));
	vec2 p = a.y > 0.6 ? v_at.xz : (a.x > a.z ? v_at.zy : v_at.xy) * vec2(1.0, -1.0);
	vec3 c = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	float px = max(fwidth(p.x), fwidth(p.y));
	if (COLOR.a > 0.86 && COLOR.a < 0.94) {         // kamień układany: bloki na ścianach, płyty na ziemi
		vec2 size = a.y > 0.6 ? vec2(0.92, 0.92) : vec2(0.72, 0.34);
		vec2 q = p / size;
		float row = floor(q.y);
		q.x += fract(row * 0.5) + 0.13 * sin(row * 5.1);
		vec2 id = vec2(floor(q.x), row);
		vec2 f = abs(fract(q) - 0.5);
		float tone = noise(id * 7.3 + 3.0);
		vec2 gap = (0.5 - f) * size;                       // do fugi [m]
		float joint = min(gap.x, gap.y) + (noise(p * 9.0) - 0.5) * 0.012;
		float soft = max(px, 0.004);
		c *= 0.74 + 0.52 * tone;
		c = mix(c, c * vec3(1.06, 0.98, 0.88), noise(id * 3.1 + 40.0));
		c *= (0.62 + 0.76 * texture(surfaces, vec3(p / 2.6, 3.0)).r);
		c *= 1.0 + 0.16 * smoothstep(0.045, 0.018, joint) * step(q.y - row, 0.5);
		c = mix(c * 0.34, c, smoothstep(0.012 - soft, 0.012 + soft, joint));
		ROUGHNESS = 0.92;
	} else if (COLOR.a > 0.75 && a.y > 0.6 && COLOR.g > COLOR.r * 1.12 && COLOR.g > COLOR.b * 1.18 && COLOR.g < 0.7) {   // trawnik (CityGrass.is_grass)
		c = grass_ground(v_at.xz, px, noise_map);
		ROUGHNESS = 0.95;
	} else if (COLOR.a > 0.75) {
		c *= (0.45 + 1.1 * texture(surfaces, vec3(p / 3.7, 4.0)).r) * (0.86 + 0.28 * noise(p * 0.45));
		if (a.y < 0.6) {                    // zacieki na pionowych ścianach
			c *= 1.0 - 0.22 * smoothstep(0.55, 0.85, noise(vec2(p.x * 2.2, p.y * 0.18 + 3.0)));
		}
		ROUGHNESS = 0.9;
	} else if (COLOR.a > 0.4) {
		c *= 0.80 + 0.36 * noise(p * 0.2);
		c *= mix(1.0, 0.74 + 0.52 * noise(p * 110.0), 1.0 - smoothstep(0.004, 0.025, px));
		ROUGHNESS = 0.92;
	} else {
		c *= 0.9 + 0.2 * noise(p * vec2(1.5, 0.4));
		ROUGHNESS = 0.55;
	}
	ALBEDO = c;
	SPECULAR = 0.4;
}
