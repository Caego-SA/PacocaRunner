// Espuma e esteira da prancha na água do canal. A malha (Surfboard) traz no
// UV.x o quanto o ponto está longe da prancha (0 a 1) e no UV.y os metros
// percorridos ao longo da borda, do bico até o fim da esteira.
// Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

uniform vec4 foam_color : source_color = vec4(0.95, 0.985, 1.0, 1.0);
uniform float foam_glow : hint_range(0.0, 1.0) = 0.65;
uniform float trail_length = 4.0; // metros do bico ao fim da esteira
uniform float fade_start = 1.8; // metros a partir dos quais a esteira some aos poucos
uniform float phase = 0.0; // metros navegados: a espuma fica para trás

global uniform float night_amount;

varying float v_edge;
varying float v_along;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	v_edge = UV.x;
	v_along = UV.y;
}

void fragment() {
	float flow = v_along - phase;
	float puffs = value_noise(vec2(flow * 3.2, v_edge * 1.5)) * 0.65 + value_noise(vec2(flow * 7.5, v_edge * 3.0 + 9.0)) * 0.35;
	float tail = smoothstep(fade_start, trail_length, v_along);
	// perto da prancha a espuma é cheia; para fora e para trás ela se abre
	float reach = mix(0.2, 1.2, smoothstep(0.25, 0.75, puffs)) * (1.0 - tail);
	// atrás dela a faixa solta do casco e se desfaz pelos dois lados
	float loose = smoothstep(fade_start, fade_start + 0.5, v_along);
	float spread = mix(v_edge, abs(v_edge - 0.5) * 2.0, loose);
	float foam = 1.0 - smoothstep(reach - 0.1, reach + 0.1, spread);
	ALBEDO = foam_color.rgb * (1.0 - foam_glow);
	EMISSION = foam_color.rgb * foam_glow * (1.0 - night_amount * 0.7);
	ALPHA = foam * mix(0.92, 0.45, tail);
	ROUGHNESS = 1.0;
}
