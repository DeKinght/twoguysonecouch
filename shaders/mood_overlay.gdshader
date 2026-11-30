shader_type canvas_item;
// Nastrój obrazu na wierzchu sceny 3D (pod HUD-em): winieta, ciepły odcień w cieniach
// i delikatne ziarno. Rysowany przez RenderTuning.add_mood_overlay.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float vignette_softness : hint_range(0.1, 1.5) = 0.75;
uniform vec4 vignette_color : source_color = vec4(0.07, 0.04, 0.03, 1.0);
uniform float grain : hint_range(0.0, 0.2) = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;  // okrągła winieta niezależnie od proporcji
	float d = length(uv);
	float v = smoothstep(0.35, 0.35 + vignette_softness, d) * vignette_strength;
	float n = (hash(floor(FRAGCOORD.xy) + fract(TIME) * 61.0) - 0.5) * grain;
	// Przyciemnienie krawędzi w ciepłym, brązowym tonie + szum (przezroczysty w środku).
	COLOR = vec4(vignette_color.rgb + n, clamp(v + abs(n) * 0.5, 0.0, 1.0));
}
