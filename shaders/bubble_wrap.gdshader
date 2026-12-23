shader_type spatial;
// Folia bąbelkowa na owiniętej rzeczy: przezroczysta skorupa z bąblami, przy zużyciu robią się w niej dziury.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform float left : hint_range(0.0, 1.0) = 1.0;
uniform float grow = 0.012;

varying vec3 local_pos;
varying vec3 local_normal;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	VERTEX += NORMAL * grow;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv = n.x > n.y && n.x > n.z ? local_pos.zy : (n.y > n.z ? local_pos.xz : local_pos.xy);
	uv *= 24.0;
	uv.x += 0.5 * mod(floor(uv.y), 2.0);
	vec2 cell = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float r = length(f);
	float popped = step(left, hash(cell));
	float dome = smoothstep(0.42, 0.10, r) * (1.0 - popped);
	float torn = step(left * 1.4 + 0.12, hash(floor(uv / 3.5) + 7.0));
	if (torn > 0.5) {
		discard;
	}
	ALBEDO = mix(vec3(0.72, 0.86, 0.95), vec3(1.0), dome * 0.6);
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	ALPHA = 0.20 + 0.16 * smoothstep(0.46, 0.38, r) * smoothstep(0.30, 0.38, r) + 0.24 * smoothstep(0.24, 0.05, length(f - vec2(-0.12, 0.14))) * (1.0 - popped) + 0.10 * dome;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(f.x, -f.y, 0.0, 0.0)).xyz * dome * 0.7);
}
