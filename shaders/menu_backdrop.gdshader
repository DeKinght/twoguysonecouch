shader_type canvas_item;
// Tło menu głównego: lekkie przesunięcie za myszą, kołysząca się lampa i przyciemnienie z lewej pod napisy.
uniform vec2 look = vec2(0.0);
uniform float sway = 0.0;

const float ZOOM = 0.965;
const vec2 LAMP = vec2(0.681, 0.212);

float cone(vec2 d, float turn) {
	float side = abs(atan(d.x, d.y) - turn);
	return smoothstep(1.35, 0.1, side) * smoothstep(1.0, 0.1, length(d)) * smoothstep(0.03, 0.16, length(d));
}

void fragment() {
	vec2 uv = (UV - 0.5) * ZOOM + 0.5 + look * 0.012;
	vec3 c = texture(TEXTURE, uv).rgb;
	vec2 d = (uv - LAMP) * vec2(1.79, 1.0);
	float moved = cone(d, sway * 0.42) - cone(d, 0.0);
	c *= 1.0 + (moved > 0.0 ? vec3(0.42, 0.37, 0.27) : vec3(0.30)) * moved;
	c *= 1.0 + 0.035 * sin(sway * 3.0);
	float dark = 1.0 - smoothstep(0.02, 0.62, SCREEN_UV.x);
	c = mix(c, vec3(0.085, 0.066, 0.075), dark * 0.62);
	c *= 1.0 - 0.35 * smoothstep(0.78, 1.05, SCREEN_UV.y);
	COLOR = vec4(c, 1.0);
}
