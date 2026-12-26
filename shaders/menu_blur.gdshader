shader_type canvas_item;
// Menu pod Esc: gra w tle lekko rozmyta, ciemniejsza z lewej, gdzie stoją przyciski.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 1.3 * amount).rgb;
	float dark = mix(0.80, 0.42, smoothstep(0.0, 0.62, SCREEN_UV.x));
	c = mix(c, vec3(0.085, 0.066, 0.075), dark * amount);
	COLOR = vec4(c, 1.0);
}
