shader_type spatial;
// Rzeka: ta sama woda co w porcie (water.gdshader), tylko płynie. UV = [w poprzek, wzdłuż nurtu] w metrach,
// COLOR.r = brzeg (piana), COLOR.g = siła nurtu (0 na morzu). fall = 1: wodospad.
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;

uniform vec4 deep_color : source_color = vec4(0.11, 0.27, 0.34, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.2, 0.42, 0.47, 1.0);
uniform vec4 foam_color : source_color = vec4(0.86, 0.95, 0.96, 1.0);
uniform sampler2D waves_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D waves_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float fall = 0.0;

void fragment() {
	float speed = mix(1.5, 7.0, fall);
	vec2 uv = vec2(UV.x, UV.y - TIME * speed * COLOR.g);
	vec3 na = texture(waves_a, uv * vec2(0.05, 0.022)).rgb;
	vec3 nb = texture(waves_b, uv * vec2(0.11, 0.05) + TIME * 0.01).rgb;
	NORMAL_MAP = mix(na, nb, 0.5);
	NORMAL_MAP_DEPTH = 0.6;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, facing);
	// Smugi nurtu i piana przy brzegu: ostre, komiksowe plamy.
	float streak = texture(waves_b, uv * vec2(0.16, 0.018)).r + texture(waves_a, uv * vec2(0.3, 0.03)).g * 0.5;
	float line = smoothstep(0.96, 0.98, streak) * COLOR.g * 0.55;
	float shore = smoothstep(0.62, 0.66, COLOR.r + (texture(waves_a, uv * 0.12).r - 0.5) * 0.7);
	float white = max(max(line, shore * 0.8), fall * smoothstep(0.62, 0.68, streak));
	ALBEDO = mix(mix(col, shallow_color.rgb * 1.5, fall * 0.6), foam_color.rgb, white);
	ROUGHNESS = mix(0.06, 0.7, white);
	SPECULAR = 0.6;
}
