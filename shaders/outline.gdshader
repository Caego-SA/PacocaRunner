// Contorno por casco invertido: segunda passada que desenha as faces
// de trás, empurradas pela normal. Usar como next_pass do material toon.
shader_type spatial;
render_mode unshaded, cull_front;

uniform vec4 outline_color : source_color = vec4(0.08, 0.05, 0.04, 1.0);
uniform float outline_width : hint_range(0.0, 0.2) = 0.025;

void vertex() {
	VERTEX += NORMAL * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
