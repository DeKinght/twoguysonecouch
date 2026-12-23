shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, cull_disabled, specular_disabled;
// Ślad opony (VanFx): krótkie kawałki w MultiMesh. COLOR = kolor gumy albo ziemi i siła śladu, INSTANCE_CUSTOM.x = kiedy powstał.
uniform float now = 0.0;             // zegar VanFx [s]
uniform float life = 45.0;
varying float v_age;

void vertex() {
	v_age = now - INSTANCE_CUSTOM.x;
	// Odrobinę bliżej kamery, żeby ślad nie migotał z jezdnią.
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	clip.z += 0.0004 * clip.w;
	POSITION = clip;
}

void fragment() {
	float side = abs(UV.x * 2.0 - 1.0);
	// Trzy rowki bieżnika i postrzępione brzegi.
	float tread = 0.72 + 0.28 * smoothstep(0.10, 0.22, abs(fract(UV.x * 3.0) - 0.5));
	float edge = 1.0 - smoothstep(0.78, 1.0, side);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	ALPHA = COLOR.a * tread * edge * (1.0 - smoothstep(life * 0.55, life, v_age));
}
