// Brilho redondo que some nas beiras, somado à cena: brasa dos meteoros, luz
// dos lasers e a marca embaixo da Paçoca na fase secreta.
// Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.4, 0.2, 1.0);
uniform float ring = 0.0; // 0 = disco cheio, 1 = só o anel de fora

void fragment() {
	float r = length((UV - 0.5) * 2.0);
	float disc = pow(max(1.0 - r, 0.0), 1.6);
	float circle = smoothstep(0.55, 0.8, r) * smoothstep(1.0, 0.85, r);
	ALBEDO = color.rgb;
	ALPHA = mix(disc, circle, ring) * color.a;
}
