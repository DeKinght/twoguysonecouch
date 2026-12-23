shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;
// Chmury na kopule wokół kamery (RenderTuning.add_clouds): jedna próbka panoramy z tools/textures/clouds.py.
// Leżą za wszystkim (głębia nieskończoności), powoli płyną, a oświetla je kierunek słońca.
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.0, 0.4, 1.0);          // skąd świeci
uniform vec3 lit : source_color = vec3(1.0, 0.80, 0.62);
uniform vec3 shade : source_color = vec3(0.50, 0.42, 0.52);
uniform vec3 horizon : source_color = vec3(0.86, 0.64, 0.5);
uniform float drift = 0.00012;                       // obrotów na sekundę
varying vec3 v_dir;

void vertex() {
	v_dir = VERTEX;
	vec4 clip = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION = vec4(clip.xy, clip.w * 1e-7, clip.w);   // odwrócona głębia: 0 = nieskończoność
}

void fragment() {
	vec3 d = normalize(v_dir);
	float el = asin(clamp(d.y, -1.0, 1.0)) / radians(70.0);
	if (el <= 0.0 || el >= 1.0) {
		discard;
	}
	float az = atan(d.x, d.z) / TAU;
	vec2 uv = vec2(az + TIME * drift, 1.0 - el);
	// Pochodne liczone z kierunku, a nie z uv: bez szwu tam, gdzie kąt przeskakuje z -180 na 180.
	float px = length(fwidth(d)) / TAU;
	vec4 c = textureGrad(panorama, uv, vec2(px, 0.0), vec2(0.0, px * 5.1));
	vec2 n2 = c.rg * 2.0 - 1.0;
	vec3 right = normalize(vec3(d.z, 0.0, -d.x));
	vec3 up = cross(d, right);
	vec3 n = right * n2.x + up * n2.y - d * sqrt(max(1.0 - dot(n2, n2), 0.0));
	float sun = dot(n, sun_dir) * 0.5 + 0.5;
	float facing = max(dot(d, sun_dir), 0.0);
	float light = smoothstep(0.25, 0.85, sun + 0.18 * n2.y);
	// Pod słońce świecą się brzegi (cienka chmura przepuszcza światło).
	float rim = (1.0 - c.b) * pow(facing, 3.0);
	vec3 col = mix(shade, lit, light) + lit * rim * 0.7;
	// Nisko nad horyzontem giną w ciepłej mgiełce.
	float haze = 1.0 - smoothstep(0.0, 0.32, el);
	ALBEDO = mix(col, horizon, haze * 0.65);
	ALPHA = c.a * mix(0.92, 0.55, haze) * smoothstep(0.0, 0.06, el);
}
