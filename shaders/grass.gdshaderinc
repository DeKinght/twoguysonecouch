// Kolor trawnika w miejscu p (metry świata): ten sam dla ziemi (ground, solid) i źdźbeł (grass_blades), więc się zlewają.
// Plamy jaśniejsze i ciemniejsze w dwóch skalach, wyschnięte łaty i koniczyna.
vec3 grass_color(vec2 p, sampler2D tex) {
	float big = texture(tex, p * 0.055 / 128.0 * 1.0 + 0.13).r;
	float mid = texture(tex, p * 0.31 / 128.0 + 0.57).r;
	float fine = texture(tex, p * 1.7 / 128.0).r;
	vec3 deep = vec3(0.052, 0.135, 0.030);
	vec3 fresh = vec3(0.135, 0.270, 0.045);
	vec3 dry = vec3(0.265, 0.290, 0.075);
	vec3 c = mix(deep, fresh, smoothstep(0.18, 0.82, big * 0.55 + mid * 0.45));
	c = mix(c, dry, smoothstep(0.66, 0.92, mid * 0.6 + fine * 0.4) * 0.45);
	return c * (0.88 + 0.24 * fine);
}

// Kreski źdźbeł na płaskiej ziemi z bliska.
vec3 grass_ground(vec2 p, float px, sampler2D tex) {
	vec3 c = grass_color(p, tex);
	float near = 1.0 - smoothstep(0.006, 0.05, px);
	float a = texture(tex, p * vec2(26.0, 7.0) / 128.0).r;
	float b = texture(tex, vec2(p.y, p.x) * vec2(31.0, 8.0) / 128.0 + 0.4).r;
	float strokes = smoothstep(0.55, 0.75, a) - smoothstep(0.55, 0.78, b);
	return c * (1.0 + 0.30 * strokes * near);
}
