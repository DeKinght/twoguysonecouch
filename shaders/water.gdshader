shader_type spatial;
// Morze przy porcie i plaży: fale z dwóch map normalnych, odbicie nieba zależne od kąta, a przy brzegu (z głębi obrazu)
// jaśniejsza płycizna i piana, która podchodzi na piasek i się cofa.
render_mode diffuse_lambert, specular_schlick_ggx, depth_draw_opaque;

uniform vec4 deep_color : source_color = vec4(0.09, 0.26, 0.33, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.30, 0.53, 0.50, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 0.98, 1.0);
uniform sampler2D waves_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D waves_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_depth : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_pos;

float noise(vec2 p) {
	return texture(noise_map, p / 128.0).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz;
	vec3 na = texture(waves_a, uv * 0.025 + TIME * vec2(0.012, 0.007)).rgb;
	vec3 nb = texture(waves_b, uv * 0.06 - TIME * vec2(0.009, 0.015)).rgb;
	NORMAL_MAP = mix(na, nb, 0.5);
	NORMAL_MAP_DEPTH = 0.6;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// Głębokość pod taflą w pionie [m].
	float raw = texture(screen_depth, SCREEN_UV).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 floor_at = (INV_VIEW_MATRIX * vec4(back.xyz / back.w, 1.0)).xyz;
	float deep = max(world_pos.y - floor_at.y, 0.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.1, 3.0, deep) * mix(0.75, 1.0, facing));
	float a = noise(uv * 1.5 + vec2(TIME * 0.22, 0.0));
	float b = noise(uv * 1.35 + vec2(-TIME * 0.2, 9.0));
	float close = 1.0 - smoothstep(30.0, 110.0, -VERTEX.z);
	col += vec3(0.07, 0.10, 0.09) * (1.0 - smoothstep(0.0, 0.07, abs(a - b))) * close * (1.0 - smoothstep(0.5, 4.0, deep) * 0.7);
	float swell = 0.5 + 0.5 * sin(TIME * 0.55 + noise(uv * 0.10) * 9.0);
	float ragged = (noise(uv * 1.4) - 0.5) * 0.28;
	float edge = 1.0 - smoothstep(0.10, 0.15, deep + ragged * 0.6 - swell * 0.10);
	float ring = smoothstep(0.055, 0.02, abs(deep + ragged - mix(0.95, 0.22, fract(TIME * 0.09 + noise(uv * 0.05) * 1.4)))) * smoothstep(0.42, 0.58, noise(uv * 0.7 + 5.0));
	float white = clamp(max(edge, ring * 0.8), 0.0, 1.0);
	ALBEDO = mix(col, foam_color.rgb, white);
	ROUGHNESS = mix(0.08, 0.8, white);
	SPECULAR = 0.6;
	ALPHA = mix(0.86, 1.0, max(smoothstep(0.0, 1.2, deep), white));
}
