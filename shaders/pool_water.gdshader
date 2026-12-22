shader_type spatial;
// Woda w basenie (scripts/houses/pool.gd): przezroczysty turkus z rysunkowymi refleksami, bez tekstur.
render_mode blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled;

uniform vec4 water : source_color = vec4(0.24, 0.72, 0.80, 0.52);
uniform vec4 glint : source_color = vec4(0.90, 1.0, 0.98, 0.85);
uniform vec2 size = vec2(4.0, 5.0);

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	VERTEX.y += (sin(VERTEX.x * 2.3 + TIME * 1.3) + sin(VERTEX.z * 1.9 - TIME * 1.1)) * 0.008;
}

float web(vec2 p, float t) {
	for (int i = 1; i < 4; i++) {
		float k = float(i);
		p += vec2(sin(p.y * 1.3 + t * 0.6 + k * 1.7), cos(p.x * 1.1 - t * 0.5 + k * 2.3)) * 0.55;
	}
	return abs(sin(p.x * 1.5) * cos(p.y * 1.5));
}

void fragment() {
	float w = 1.0 - smoothstep(0.03, 0.10, web(at * 2.1, TIME));
	vec2 e = size * 0.5 - abs(at);
	float rim = 1.0 - smoothstep(0.03, 0.06, min(e.x, e.y) + sin((at.x + at.y) * 6.0 + TIME * 1.6) * 0.012);
	float k = max(w * 0.55, rim);
	ALBEDO = mix(water.rgb, glint.rgb, k);
	ALPHA = mix(water.a, glint.a, k);
	ROUGHNESS = 0.25;
	SPECULAR = 0.4;
}
