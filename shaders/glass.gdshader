// Vidro da bolha do capacete de astronauta: quase invisível no meio, claro nas
// beiras e com um reflexo. Funciona no mobile e no gl_compatibility.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.9, 1.0, 1.0);
uniform vec3 shine_direction = vec3(-0.45, 0.65, 0.6);
uniform float middle_alpha : hint_range(0.0, 1.0) = 0.13;
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float shine = smoothstep(0.955, 0.975, dot(NORMAL, normalize(shine_direction)));
	ALBEDO = mix(tint.rgb, vec3(1.0), shine);
	ALPHA = clamp(mix(middle_alpha, edge_alpha, edge) + shine * 0.65, 0.0, 1.0);
}
