shader_type canvas_item;
// Próbka tkaniny w garderobie: zaokrąglony prostokąt z wzorem.
#include "fabric.gdshaderinc"

uniform int kind = 0;
uniform vec3 color_a = vec3(1.0);
uniform vec3 color_b = vec3(1.0);
uniform vec3 color_c = vec3(1.0);
uniform vec2 size = vec2(120.0, 80.0);
uniform float scale = 30.0;  // piksele na jednostkę wzoru
uniform float radius = 12.0;

void fragment() {
	vec2 at = UV * size;
	vec2 q = abs(at - size * 0.5) - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	COLOR = vec4(fabric(kind, at / scale + vec2(1.0, 0.6), color_a, color_b, color_c), (1.0 - smoothstep(-1.0, 0.5, d)) * COLOR.a);
}
