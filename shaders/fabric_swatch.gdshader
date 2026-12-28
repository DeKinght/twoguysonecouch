shader_type canvas_item;
// Próbka tkaniny w garderobie: ścinek z ząbkowanym brzegiem, z cieniem i splotem; picked = pomarańczowa poświata wybranego.
#include "fabric.gdshaderinc"

uniform int kind = 0;
uniform vec3 color_a = vec3(1.0);
uniform vec3 color_b = vec3(1.0);
uniform vec3 color_c = vec3(1.0);
uniform vec2 size = vec2(120.0, 80.0);
uniform float scale = 30.0;  // piksele na jednostkę wzoru
uniform float picked = 0.0;

const float PAD = 9.0;       // miejsce na cień wokół ścinka
const float TOOTH = 7.5;     // szerokość ząbka

// Odległość od brzegu ścinka [px], ujemna w środku.
float trim_edge(vec2 at) {
	vec2 q = abs(at - size * 0.5) - size * 0.5 + PAD;
	float wave = abs(fract((q.x > q.y ? at.y : at.x) / TOOTH) - 0.5) * 2.0;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) + wave * 3.2;
}

void fragment() {
	vec2 at = UV * size;
	float d = trim_edge(at);
	float weave = 0.97 + 0.03 * sin(at.x * 3.1) * sin(at.y * 3.1);
	float edge = smoothstep(-3.5, 0.0, d);
	vec3 cloth = fabric(kind, at / scale + vec2(1.0, 0.6), color_a, color_b, color_c) * weave * (1.0 - 0.18 * edge);
	float inside = 1.0 - smoothstep(-0.6, 0.6, d);
	float drop = (1.0 - smoothstep(-3.0, 6.0, trim_edge(at - vec2(1.0, 3.5)))) * 0.42;
	vec2 q = abs(at - size * 0.5) - size * 0.5 + PAD;
	float far = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
	float glow = picked * (1.0 - smoothstep(3.0, 8.0, far));
	vec4 under = mix(vec4(0.13, 0.07, 0.04, drop), vec4(1.0, 0.68, 0.2, 1.0), glow);
	COLOR = vec4(mix(under.rgb, cloth, inside), mix(under.a, 1.0, inside) * COLOR.a);
}
