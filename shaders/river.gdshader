shader_type spatial;
// Rzeka (CityRiver). UV = [w poprzek, wzdłuż nurtu] w metrach, UV2.x = głębokość [m], COLOR.g = siła nurtu (0 na morzu).
// Płytko widać dno, głębiej woda gęstnieje; piana trzyma się brzegu falami, a po wierzchu płyną jasne smugi i załamania.
// fall = 1: wodospad.
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_lambert, specular_schlick_ggx;
uniform vec4 deep_color : source_color = vec4(0.10, 0.27, 0.30, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.33, 0.50, 0.42, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.99, 0.98, 1.0);
uniform sampler2D waves_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D waves_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float fall = 0.0;

float noise(vec2 p) {
	return texture(noise_map, p / 128.0).r;
}

void fragment() {
	float speed = mix(1.35, 6.5, fall) * COLOR.g;
	float t = TIME;
	vec2 uv = vec2(UV.x, UV.y - t * speed);
	// Załamania światła: dwie warstwy szumu odejmują się w cienkie, jasne żyłki.
	float a = noise(uv * vec2(2.7, 1.9) + vec2(t * 0.25, 0.0));
	float b = noise(uv * vec2(2.45, 1.7) + vec2(-t * 0.22, 7.0 + t * 0.1));
	float web = 1.0 - smoothstep(0.0, 0.075, abs(a - b));
	vec3 na = texture(waves_a, uv * vec2(0.06, 0.035)).rgb;
	vec3 nb = texture(waves_b, uv * vec2(0.13, 0.07) + t * 0.01).rgb;
	NORMAL_MAP = mix(na, nb, 0.5);
	NORMAL_MAP_DEPTH = 0.45;
	float deep = smoothstep(0.05, 1.15, UV2.x + (noise(uv * 0.35) - 0.5) * 0.35);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, deep);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col = mix(col * 1.18, col, facing);
	col += vec3(0.16, 0.22, 0.20) * web * (1.0 - deep * 0.80) * 0.55;
	// Smugi nurtu: długie, cienkie, rwane.
	float lane = noise(uv * vec2(3.0, 0.55));
	float streak = smoothstep(0.80, 0.84, lane) * smoothstep(0.55, 0.75, noise(uv * vec2(0.9, 0.35) + 31.0)) * (1.0 - smoothstep(0.02, 0.09, fwidth(UV.x)));
	// Piana: pas przy samym brzegu i druga fala, która do niego dochodzi.
	float wobble = (noise(uv * vec2(1.6, 0.9)) - 0.5) * 0.30;
	float edge = 1.0 - smoothstep(0.030, 0.055, UV2.x + wobble * 0.40);
	edge *= smoothstep(0.30, 0.46, noise(uv * vec2(2.2, 1.3) + 50.0));   // rwana, żeby na płyciznach nie leżała taflą
	float wave = fract(t * 0.16 + noise(vec2(UV.y * 0.12, 3.0)));
	float ring = smoothstep(0.030, 0.012, abs(UV2.x + wobble * 0.5 - mix(0.30, 0.05, wave))) * smoothstep(0.0, 0.3, wave) * smoothstep(0.46, 0.60, noise(uv * vec2(0.8, 0.55) + 17.0));
	float white = max(max(edge, ring * 0.85), streak * 0.45 * COLOR.g);
	white *= mix(1.0, 0.0, 1.0 - COLOR.g) + 0.0;
	if (fall > 0.5) {
		float sheet = noise(vec2(UV.x * 2.6, uv.y * 0.55)) * 0.65 + noise(vec2(UV.x * 7.0, uv.y * 1.1)) * 0.35;
		white = smoothstep(0.42, 0.60, sheet + 0.12 * UV2.x);
		col = shallow_color.rgb * 1.25;
	}
	ALBEDO = mix(col, foam_color.rgb, clamp(white, 0.0, 1.0));
	ROUGHNESS = mix(0.10, 0.8, white);
	SPECULAR = 0.55;
	ALPHA = max(mix(mix(0.25, 0.95, smoothstep(0.0, 0.95, UV2.x)), 1.0, white), fall * 0.93);
}
