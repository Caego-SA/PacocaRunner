shader_type canvas_item;
// Riscos de velocidade do turbo da cenoura: traços que correm do centro
// para as bordas da tela. Funciona no Mobile e no Compatibility.

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float aspect = 0.5625; // largura / altura da tela
uniform float line_count = 110.0; // fatias em volta do centro
uniform float speed = 2.4; // voltas por segundo de cada traço
uniform float inner_radius = 0.26; // miolo limpo, onde corre a Paçoca
uniform vec4 line_color : source_color = vec4(1.0, 0.98, 0.92, 0.9);

float hash(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.5453);
}

void fragment() {
	vec2 p = UV - vec2(0.5, 0.46);
	p.x *= aspect;
	float r = length(p) / 0.5;
	float a = atan(p.y, p.x) / 6.28318 + 0.5;
	float cell = floor(a * line_count);
	float local = fract(a * line_count);
	float h = hash(cell);
	float active = step(0.4, hash(cell + 3.1));
	float width = mix(0.15, 0.42, hash(cell + 7.3));
	float thin = 1.0 - smoothstep(0.0, width, abs(local - 0.5));
	float phase = fract(TIME * speed * (0.7 + h) + h * 7.0);
	float len = mix(0.25, 0.6, hash(cell + 1.9));
	float start = mix(inner_radius - len, 1.3, phase);
	float streak = smoothstep(start, start + len * 0.6, r) * (1.0 - smoothstep(start + len * 0.8, start + len, r));
	float edge = smoothstep(inner_radius, inner_radius + 0.35, r);
	COLOR = vec4(line_color.rgb, line_color.a * intensity * thin * streak * edge * active);
}
