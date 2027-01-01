shader_type spatial;
// Świeży pas na jezdni (RoadSite, malowanie): widać tylko tyle, ile młody już przejechał malowarką (UV.y = metry od początku).
render_mode cull_disabled, shadows_disabled;

uniform float done = 0.0;
uniform vec3 paint : source_color = vec3(0.93, 0.93, 0.9);

void fragment() {
	float edge = sin(UV.y * 31.0) * 0.06 + sin(UV.y * 83.0) * 0.04;
	if (UV.y > done || abs(UV.x * 2.0 - 1.0) > 0.9 + edge) {
		discard;
	}
	ALBEDO = paint;
	ROUGHNESS = mix(0.25, 0.7, clamp((done - UV.y) * 0.4, 0.0, 1.0));
}
