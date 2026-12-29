shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Świecąca ramka na polu gry kasyna (CasinoGlow): zaokrąglony prostokąt albo kółko, wymiary w metrach.

uniform vec2 size = vec2(0.2, 0.2);
uniform float margin = 0.03;
uniform float corner = 0.012;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.35, 1.0);
uniform float power = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * (size + 2.0 * margin);
	vec2 q = abs(p) - size * 0.5 + corner;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner;
	float line = 1.0 - smoothstep(0.0015, 0.0045, abs(d));
	float halo = exp(-abs(d) / (margin * 0.28)) * smoothstep(margin, margin * 0.5, d);
	float inside = 0.13 * smoothstep(0.002, -0.002, d);
	ALBEDO = tint.rgb * (line * 0.9 + halo * 0.45 + inside) * power;
}
