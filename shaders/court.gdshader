shader_type spatial;
// Nawierzchnia boiska (SportsPitch): tartan i linie liczone z pozycji w metrach - jedna płyta, więc linie nie mrugają
// i z daleka się nie rwą. x wzdłuż boiska.
uniform vec2 field = vec2(24.0, 14.0);        // pole gry [m]
uniform float goal_z = 1.5;                   // pół światła bramki
uniform vec2 hoop = vec2(11.0, 6.0);          // x środka obręczy, promień rzutu za trzy
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 inner : source_color = vec3(0.24, 0.45, 0.5);
uniform vec3 area : source_color = vec3(0.20, 0.38, 0.45);
uniform vec3 outer : source_color = vec3(0.70, 0.35, 0.25);
uniform vec3 paint : source_color = vec3(0.93, 0.93, 0.89);
uniform vec3 paint_b : source_color = vec3(0.90, 0.66, 0.22);

varying vec3 v_at;
varying vec3 v_nn;

void vertex() {
	v_at = VERTEX;
	v_nn = NORMAL;
}

float noise(vec2 p) {
	return texture(noise_map, p / 128.0).r;
}

// Linia o połowie szerokości `w` w odległości `d` od osi; `px` = piksel w metrach. Z daleka blednie, a nie rwie się.
float line(float d, float w, float px) {
	float s = max(w, px * 0.5);
	return (1.0 - smoothstep(s - px * 0.5, s + px * 0.5, abs(d))) * (w / s);
}

void fragment() {
	vec2 p = v_at.xz;
	float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), length(vec2(dFdx(p.y), dFdy(p.y))));
	px = max(px, 1e-4);
	vec2 h = field * 0.5;
	vec2 q = abs(p);
	float edge = max(q.x - h.x, q.y - h.y);                       // < 0 w polu gry
	float in_field = 1.0 - smoothstep(-px, px, edge);
	float to_goal = length(vec2(h.x - q.x, max(q.y - goal_z, 0.0)));
	vec3 c = mix(outer, inner, in_field);
	c = mix(c, area, in_field * (1.0 - smoothstep(4.0 - px, 4.0 + px, to_goal)));

	// kosz: pole trzech sekund, półkole rzutów wolnych, linia za trzy
	float key_x = h.x - 4.2;
	float far = length(vec2(q.x - hoop.x, p.y));
	float b = line(q.y - 1.8, 0.025, px) * step(key_x, q.x);
	b = max(b, line(q.x - key_x, 0.025, px) * step(q.y, 1.82));
	b = max(b, line(length(vec2(q.x - key_x, p.y)) - 1.3, 0.025, px) * step(q.x, key_x));
	b = max(b, line(far - hoop.y, 0.025, px));
	c = mix(c, paint_b, b * in_field * 0.85);

	// piłka nożna: brzeg, środek, pola karne
	float a = line(edge + 0.05, 0.05, px);
	a = max(a, line(p.x, 0.05, px) * in_field);
	a = max(a, line(length(p) - 1.8, 0.05, px));
	a = max(a, 1.0 - smoothstep(0.11 - px, 0.11 + px, length(p)));
	a = max(a, line(to_goal - 4.0, 0.05, px) * in_field);
	a = max(a, 1.0 - smoothstep(0.09 - px, 0.09 + px, length(vec2(q.x - h.x + 5.2, p.y))));

	float grain = mix(0.5, noise(p * 90.0), 1.0 - smoothstep(0.006, 0.03, px));
	float worn = noise(p * 0.55 + 3.0);
	float scuff = noise(p * vec2(7.0, 5.0) + 11.0);
	c = mix(c, paint, a * (0.93 - 0.30 * smoothstep(0.62, 0.85, scuff)));     // farba miejscami starta
	c *= (0.80 + 0.36 * worn) * (0.80 + 0.40 * grain);
	c *= 1.0 - 0.18 * smoothstep(0.55, 0.80, noise(p * 1.7 + 40.0)) * smoothstep(3.0, 1.0, abs(length(p) - 1.0) * 0.6);   // wydeptany środek
	if (abs(v_nn.y) < 0.5) { c = vec3(0.30, 0.29, 0.28); }                    // brzeg płyty
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.3;
}
