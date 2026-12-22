shader_type spatial;
render_mode cull_disabled;
// Daleki las: jedno zdjęcie drzewa (tools/preview/tree_impostors.gd) zawsze przodem do kamery - 2 trójkąty na drzewo.
// INSTANCE_CUSTOM: x = pole atlasu 4 x 2, y = odcień, z = odbicie lustrzane.
uniform sampler2D trees : source_color, filter_linear_mipmap, repeat_disable;
varying flat float v_tint;
varying vec2 v_p;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	to = normalize(vec3(to.x, 0.0, to.z) + vec3(1e-4));
	vec3 side = vec3(to.z, 0.0, -to.x);
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 w = at + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * s;
	v_p = VERTEX.xy;
	vec3 n = normalize(side * VERTEX.x * 1.3 + to * 0.55 + vec3(0.0, 0.25 + VERTEX.y * 0.7, 0.0));   // jak na bryle, a nie na kartce
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * n);
	float u = INSTANCE_CUSTOM.z > 0.5 ? 1.0 - UV.x : UV.x;
	float i = floor(INSTANCE_CUSTOM.x + 0.5);
	UV = (vec2(mod(i, 4.0), floor(i / 4.0)) + vec2(u, UV.y)) / vec2(4.0, 2.0);
	v_tint = INSTANCE_CUSTOM.y;
}

void fragment() {
	vec4 t = texture(trees, UV);
	vec2 e = fwidth(UV) * 2048.0;
	ALPHA = min(1.0, t.a * (1.0 + 0.25 * max(0.0, log2(max(max(e.x, e.y), 1.0)))));
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = t.rgb * mix(vec3(0.78, 0.86, 0.80), vec3(1.12, 1.08, 0.86), v_tint);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
