shader_type canvas_item;
// Ikona ubrania w garderobie: szary render (fałdy, guziki, cień) pomalowany materiałem, który gracz ma na sobie.
#include "fabric.gdshaderinc"

uniform int kind = 0;
uniform vec3 color_a = vec3(1.0);
uniform vec3 color_b = vec3(1.0);
uniform vec3 color_c = vec3(1.0);
uniform vec2 repeat = vec2(3.4);

void fragment() {
	vec4 cloth = texture(TEXTURE, UV);
	COLOR = vec4(min(cloth.rgb * 1.12, 1.0) * fabric(kind, UV * repeat, color_a, color_b, color_c), cloth.a * COLOR.a);
}
